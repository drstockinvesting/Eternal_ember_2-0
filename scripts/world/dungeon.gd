class_name Dungeon
extends World
## A playable floor: rooms seal on entry, waves spawn, rewards drop, the stairs up open.

signal floor_cleared

const TIPS: Array[String] = [
	"Hold LIGHT to chain attacks. Tap HEAVY mid-chain to branch into sweeps, launchers and slams.",
	"DODGE just before a blow lands to trigger EMBER TIME and slow every foe.",
	"Raise GUARD at the last instant for a PERFECT GUARD, then LIGHT to riposte. Red flashes cannot be guarded.",
	"Hold HEAVY to launch a foe, keep holding to follow it up, then juggle with LIGHT.",
	"SWAP weapons and mix your moves. A higher style rank means better loot.",
	"When the Ember gauge is full, unleash EMBER for 10 seconds of power."]

var level := 1
var layout := {}
var rooms: Array[Dictionary] = []
var current := 0
var active_room := -1
var visited := {}
var cleared_exit := false
var _waves: Array = []
var _wave_t := 0.0
var _wither_t := 0.0
var _barriers: Array[Node3D] = []
var _spawn_q: Array = []
var _spawned := 0
var _way_on := 0               # 0 sealed, 1 opening, 2 open
var hazards: Array = []        # from Hazards.plan, plus {on, seen, nodes, lit}
var landmarks: Array[Vector3] = []
var _reserved := {}            # wall tiles kept clear for a switch
var _lifted_t := -10.0
var top: TowerTop              # floor 100: the boss waits in the broken room at the top of the great tower
var _top_id := -1


func build(lvl: int, seed_v: int) -> void:
	level = lvl
	layout = DungeonGen.generate(seed_v, lvl)
	rooms = layout.rooms
	tiles = layout.tiles
	rng.seed = seed_v + 99
	dress.seed = hash([seed_v, "look"])
	theme = Looks.theme(lvl)
	if Bosses.at(lvl) == "shatterer": _top_id = layout.exit
	setup_environment()
	_plan_way_back(rooms[0])
	_plan_way_on(rooms[layout.exit])
	build_tiles()
	open_stairs("back")
	seal_stairs()
	if _top_id >= 0: top = TowerTop.raise(self, rooms[_top_id])
	add_interactable(stairs.back * Vector3(0, 0, -4.0), "Descend to the Hearth", func() -> void: Game.main.open_menu("leave"), 5.2)
	hazards = layout.hazards
	for h: Dictionary in hazards:
		if h.end == "switch": h["wall"] = _switch_wall(rooms[h.source])
	for r in rooms:
		r["cleared"] = r.type in ["start", "treasure", "shrine"]
		_decorate(r)
	for i in hazards.size(): _build_hazard(i)
	flush()
	_place_lost()
	Sfx.music("music_hub")
	visited[0] = true


func center(r: Dictionary) -> Vector3:
	return Vector3((r.rect.position.x + r.rect.size.x * 0.5) * T, 0, (r.rect.position.y + r.rect.size.y * 0.5) * T)


## The stairwell the hero has come up by. Opposite a doorway if possible, so the way on lies ahead.
func _plan_way_back(r: Dictionary) -> void:
	var free: Array[Vector2i] = []
	for d: Vector2i in DungeonGen.DIRS:
		if not tiles.has(_edge(r.rect, r.center, d) + d): free.append(d)
	for d in free:
		if -d not in free:
			plan_stairs("back", "down", _edge(r.rect, r.center, d), d)
			return
	var d: Vector2i = Vector2i.DOWN if free.is_empty() else free[0]
	plan_stairs("back", "down", _edge(r.rect, r.center + (Vector2i.RIGHT * 2 if free.is_empty() else Vector2i.ZERO), d), d)


## The stairs on go up behind the wall; from the top of the tower they can only go down. They stand in the middle of a wall without a doorway, the far side first. A room with four doorways gets them beside one.
func _plan_way_on(r: Dictionary) -> void:
	var kind := "down" if _top_id >= 0 else "up"
	var rect: Rect2i = r.rect
	var c: Vector2i = r.center
	for d: Vector2i in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
		var t := _edge(rect, c, d)
		if not tiles.has(t + d):
			plan_stairs("on", kind, t, d)
			return
	plan_stairs("on", kind, _edge(rect, c + Vector2i.RIGHT * 2, Vector2i.DOWN), Vector2i.DOWN)


func _edge(rect: Rect2i, c: Vector2i, d: Vector2i) -> Vector2i:
	if d.x == 0: return Vector2i(c.x, rect.position.y if d.y < 0 else rect.end.y - 1)
	return Vector2i(rect.position.x if d.x < 0 else rect.end.x - 1, c.y)


func open_air(t: Vector2i) -> bool: return _top_id >= 0 and tiles.get(t, -1) == _top_id
func wall_at(t: Vector2i) -> String: return "ashlar" if open_air(t) else theme.wall


## The room at the top has eight sides: the outermost corners of its square are not there.
func floor_at(t: Vector2i) -> String:
	if not open_air(t): return theme.floor
	var r: Rect2i = rooms[_top_id].rect
	var e := (t - r.position).min(r.end - Vector2i.ONE - t)
	return "" if e.x + e.y == 0 else "floor_flag"


func walkable(p: Vector3) -> bool:
	return super(p) and (_top_id < 0 or room_at(p) != _top_id or TowerTop.within(p, center(rooms[_top_id])))


## How much of the room's width there is to walk on this far along it (axis 0 = x, 1 = z), as a share.
func span(along: float, axis: int, area: Rect2) -> float:
	if _top_id < 0 or room_at(Vector3(area.get_center().x, 0, area.get_center().y)) != _top_id: return 1.0
	return clampf((TowerTop.HALF * sqrt(2.0) - absf(along - area.get_center()[axis])) / TowerTop.HALF, 0.0, 1.0)


func room_at(p: Vector3) -> int:
	return tiles.get(tile_at(p), -1)


## Broken piers to fight round, each with a shard of the ember still burning at its foot.
func _dress_top(r: Dictionary) -> void:
	for o: Vector2i in [Vector2i(2, 2), Vector2i(7, 2), Vector2i(2, 7), Vector2i(7, 7)]:
		var p := Vector3((r.rect.position.x + o.x) * T, 0, (r.rect.position.y + o.y) * T)
		if on_stairs(p, 1.0): continue
		batch("pier_ashlar_broken", r.center, Transform3D(Basis(Vector3.UP, dress.randf() * TAU), p))
		box(Vector3(1.5, 5, 1.5), Transform3D(Basis.IDENTITY, p + Vector3.UP * 2.5))
		var q := p.move_toward(center(r), 1.5)
		batch("bits_shards", r.center, Transform3D(Basis(Vector3.UP, dress.randf() * TAU) * 1.7, q))
		var l := OmniLight3D.new()
		l.light_color = Color(1.0, 0.52, 0.22)
		l.omni_range = 15.0
		l.omni_attenuation = 1.2
		l.position = q + Vector3.UP * 1.6
		add_child(l)
		_torch_lights.append(l)
	for i in 9:
		var p := center(r) + Vector3(dress.randf_range(-13, 13), 0, dress.randf_range(-13, 13))
		if walkable(p) and not on_stairs(p, 1.0): batch(["bits_shards", "bits_rubble"][i % 2], r.center, Transform3D(Basis(Vector3.UP, dress.randf() * TAU), p))


func _decorate(r: Dictionary) -> void:
	if r.id == _top_id:
		_dress_top(r)
		return
	var rect: Rect2i = r.rect
	var c: Vector2i = r.center
	var lights := 0
	var want := 3 if rect.size.x >= 8 else 2
	var edges := []
	for x in range(rect.position.x, rect.end.x):
		edges.append([Vector2i(x, rect.position.y), Vector2i.UP])
		edges.append([Vector2i(x, rect.end.y - 1), Vector2i.DOWN])
	for y in range(rect.position.y, rect.end.y):
		edges.append([Vector2i(rect.position.x, y), Vector2i.LEFT])
		edges.append([Vector2i(rect.end.x - 1, y), Vector2i.RIGHT])
	for i in range(edges.size() - 1, 0, -1):   # seeded shuffle
		var j := rng.randi_range(0, i)
		var tmp: Array = edges[i]
		edges[i] = edges[j]
		edges[j] = tmp
	var n := 0
	for e: Array in edges:
		var t: Vector2i = e[0]
		var d: Vector2i = e[1]
		if tiles.has(t + d) or t in _stair_tiles: continue
		if _reserved.has(t): continue        # a lever stands here, with no torch or crates to hide it
		var lane: bool = t.x in [c.x, c.x - 1] or t.y in [c.y, c.y - 1]
		n += 1
		if n % 4 == 1:
			torch(t, d, lights < want)
			lights += 1
		elif n % 4 == 2:
			banner(theme.hang, t, d)
		elif not lane and r.type != "start" and rng.randf() < 0.7:
			var p := pos(t) + Vector3(d.x, 0, d.y) * 0.7 + Vector3(rng.randf_range(-0.4, 0.4), 0, rng.randf_range(-0.4, 0.4))
			var id: String = theme.breakables[rng.randi() % theme.breakables.size()]
			var node := MeshInstance3D.new()
			node.mesh = Art.mesh(id)
			node.material_override = Art.material("prop", theme.tint)
			node.position = p
			node.rotation.y = rng.randf() * TAU
			add_child(node)
			breakables.append({"pos": p, "node": node, "shape": box(Vector3(1.6, 2, 1.6), Transform3D(Basis.IDENTITY, p + Vector3.UP))})
	if rect.size.x >= 7 and rect.size.y >= 7 and r.type != "boss":
		for o in [Vector2i(1, 1), Vector2i(rect.size.x - 1, 1), Vector2i(1, rect.size.y - 1), Vector2i(rect.size.x - 1, rect.size.y - 1)]:
			var corner: Vector2i = rect.position + o + Vector2i(1 if o.x == 1 else -1, 1 if o.y == 1 else -1)
			var pillar := rng.randf() < 0.55
			if corner == _landmark_corner(r): _landmark(corner)
			elif pillar: _pillar(corner)
	elif r.type == "boss":
		for o in [Vector2i(2, 2), Vector2i(7, 2), Vector2i(2, 7), Vector2i(7, 7)]: _pillar(rect.position + o)
	match r.type:
		"treasure": _chest(center(r), true)
		"shrine": _shrine(center(r))
	_scatter(r)


func _pillar(corner: Vector2i) -> void:
	var p := Vector3(corner.x * T, 0, corner.y * T)
	if on_stairs(p, 1.0): return
	batch("stump" if dress.randf() < theme.broken else "pier", corner, Transform3D(Basis.IDENTITY, p))
	box(Vector3(1.5, 5, 1.5), Transform3D(Basis.IDENTITY, p + Vector3.UP * 2.5))


## The corner of a big room where its landmark stands, out of the way of doorways, stairs and braziers. NONE if it has none.
## Rooms with a hazard have none: nothing there may hide the marks on the floor.
func _landmark_corner(r: Dictionary) -> Vector2i:
	const NONE := Vector2i(99999, 0)
	if theme.landmark == "" or r.type not in ["combat", "elite", "guardian"]: return NONE
	for h: Dictionary in hazards:
		if r.id in h.rooms: return NONE
	var rect: Rect2i = r.rect
	var all: Array[Vector2i] = [rect.position + Vector2i(2, 2), Vector2i(rect.end.x - 2, rect.position.y + 2), Vector2i(rect.position.x + 2, rect.end.y - 2), rect.end - Vector2i(2, 2)]
	var first := absi(hash([layout.seed, "mark", r.id])) % 4
	for i in 4:
		var c := all[(first + i) % 4]
		if absi(c.x - r.center.x) < 2 or absi(c.y - r.center.y) < 2: continue       # right beside the way from door to door
		if not on_stairs(Vector3(c.x * T, 0, c.y * T), 2.5): return c
	return NONE


func _landmark(corner: Vector2i) -> void:
	var p := Vector3(corner.x * T, 0, corner.y * T)
	var turn := Basis(Vector3.UP, (dress.randi() % 4) * PI / 2)
	if theme.ruined:       # half sunk and leaning
		turn = Basis(Vector3(dress.randf() - 0.5, 0, dress.randf() - 0.5).normalized(), 0.13) * turn
		p.y = -0.25
	landmarks.append(p)
	batch(theme.landmark, corner, Transform3D(turn, p))
	box(Vector3(2.6, 5, 2.6), Transform3D(Basis.IDENTITY, p + Vector3.UP * 2.5))
	if theme.mark_light <= 0.0: return
	var l := OmniLight3D.new()
	l.light_color = theme.torch.lerp(Color(1.0, 0.86, 0.7), 0.2)
	l.light_energy = theme.mark_light * (0.6 if theme.ruined else 1.0)
	l.omni_range = 8.0
	l.position = p + Vector3.UP * 3.2
	add_child(l)
	_mark_lights.append(l)


## What lies about on the ground, and the carpets of the court. None of it gets in anyone's way.
func _scatter(r: Dictionary) -> void:
	var rect: Rect2i = r.rect
	var c: Vector2i = r.center
	var clear := hazards.any(func(h: Dictionary) -> bool: return r.id in h.rooms)      # nothing may cover the marks of a hazard
	for x in range(rect.position.x, rect.end.x):
		for y in range(rect.position.y, rect.end.y):
			var t := Vector2i(x, y)
			for b: Array in theme.bits:
				if dress.randf() < b[1] and t not in _stair_tiles and not clear:
					var o := Vector3(dress.randf_range(-1.0, 1.0), 0, dress.randf_range(-1.0, 1.0))
					batch(b[0], t, Transform3D(Basis(Vector3.UP, dress.randf() * TAU), pos(t) + o))
			if theme.carpet == "" or clear: continue
			if x == c.x and y not in [c.y, c.y - 1]: _carpet(t, Vector3(-T * 0.5, 0, 0), 0.0, r, Vector2i(x, rect.position.y - 1 if y < c.y else rect.end.y))
			if y == c.y and x not in [c.x, c.x - 1]: _carpet(t, Vector3(0, 0, -T * 0.5), PI / 2, r, Vector2i(rect.position.x - 1 if x < c.x else rect.end.x, y))


## One length of carpet on the way from the middle of a room to a doorway, if there is one at `door`.
func _carpet(t: Vector2i, off: Vector3, yaw: float, _r: Dictionary, door: Vector2i) -> void:
	if not tiles.has(door) or on_stairs(pos(t) + off, 1.0): return
	if dress.randf() < (0.3 if theme.ruined else 0.12): return
	var torn: bool = theme.ruined or dress.randf() < 0.45
	for o in [t, t + Vector2i(signi(roundi(off.x)), signi(roundi(off.z)))]: _carpets.get_or_add(o, []).append([pos(t) + off, off.z != 0.0])
	batch("carpet_torn" if torn else "carpet", t, Transform3D(Basis(Vector3.UP, yaw + (PI if dress.randf() < 0.5 else 0.0)), pos(t) + off))


func _chest(p: Vector3, gold: bool, min_rarity := 0) -> void:
	var cid := "chest_gold" if gold else "chest"
	var c := Art.node(cid)
	var lid := Art.node(cid + "_lid")
	lid.transform = lid.mesh.get_meta("origin")
	c.add_child(lid)
	add_child(c)
	c.position = p + Vector3.UP * 0.05
	c.scale = Vector3.ONE * 1.1
	var shape := box(Vector3(1.9, 1.2, 1.4), Transform3D(Basis.IDENTITY, p + Vector3.UP * 0.6))
	var it := add_interactable(p, "Open chest", Callable())
	it.fn = func() -> void:
		interactables.erase(it)
		create_tween().tween_property(lid, "rotation:x", -1.9, 0.35).set_trans(Tween.TRANS_BACK)
		Sfx.play("break", -4.0)
		Game.fx.burst(p + Vector3.UP, Color(1, 0.8, 0.35), 26, 7.0, 1.4, 0.7, Vector3.UP, 45.0)
		for k in (2 if gold else 1): drop(p, _roll(maxi(min_rarity, Loot.MAGIC if gold and k == 0 else 0)))
		_embers(p, int((40 if gold else 22) * pow(1.17, level - 1)))
		Game.profile.shards += rng.randi_range(2, 4) + int(level / 2.0)
		get_tree().create_timer(0.6).timeout.connect(shape.queue_free)


func _shrine(p: Vector3) -> void:
	batch("post", tile_at(p), Transform3D(Basis.IDENTITY, p))
	box(Vector3(1, 2, 1), Transform3D(Basis.IDENTITY, p + Vector3.UP))
	var f := Game.fx.flame(1.7, Color(0.5, 0.75, 1.0))
	add_child(f)
	f.position = p + Vector3.UP * 1.35
	var i := add_interactable(p, "Kindle shrine", Callable(), 3.0)
	i.fn = func() -> void:
		interactables.erase(i)
		f.queue_free()
		var pl := Game.player
		pl.heal(Game.stats.hp)
		pl.flasks = pl.max_flasks()
		pl.gauge = 100.0 if pl.ember_t <= 0.0 else pl.gauge
		Sfx.play("ignite")
		Game.fx.explosion(p, 5.0, Color(0.4, 0.65, 1.0))
		Game.hud.banner("REKINDLED", Color(0.6, 0.8, 1.0), "Health, flasks and Ember restored")


func _roll(min_r := 0) -> Dictionary:
	var mf: float = Game.stats.magic_find + Game.player.rank() * 0.07
	return Loot.generate(Game.rng, level, Loot.roll_rarity(Game.rng, mf, min_r, level), "", 0.0, Game.worn_set())


func drop(p: Vector3, it: Dictionary) -> void:
	var a := Game.rng.randf() * TAU
	for i in 6:
		var q := p + Vector3(sin(a), 0, cos(a)) * Game.rng.randf_range(1.3, 2.2)
		if walkable(q) and walkable(q + Vector3(sin(a), 0, cos(a)) * 0.6):
			LootDrop.spawn(self, q, it)
			return
		a += 1.1
	LootDrop.spawn(self, p, it)


func _embers(p: Vector3, n: int) -> void:
	n = int(n * (1.0 + Game.player.rank() * 0.1))
	Game.gain_embers(n)
	Game.fx.orbs(p, 1 + int(n / 8.0))
	Game.hud.number(p + Vector3.UP * 1.6, "+" + Loot.short(n), Color(1.0, 0.62, 0.25), 0.8)


func on_break(p: Vector3) -> void:
	if randf() < 0.45: _embers(p, int(randf_range(2, 5) * pow(1.17, level - 1)))
	if randf() < 0.015: drop(p, _roll())


# --- death marker ---------------------------------------------------------------------
func _place_lost() -> void:
	var l: Dictionary = Game.profile.lost
	if l.is_empty() or l.floor != level: return
	var p := center(rooms[clampi(l.room, 0, rooms.size() - 1)]) + Vector3(2.5, 0, 2.5)
	var f := Game.fx.flame(1.5, Color(0.35, 1.0, 0.55))
	add_child(f)
	f.position = p
	var i := add_interactable(p, "Reclaim %s lost Embers" % Loot.short(l.amount), Callable(), 2.4)
	i.fn = func() -> void:
		interactables.erase(i)
		f.queue_free()
		Game.gain_embers(l.amount)
		Game.fx.orbs(p, 5, Color(0.35, 1.0, 0.55))
		Game.profile.lost = {}
		Game.save_game()
		Sfx.play("ignite")
		Game.hud.banner("EMBERS RECLAIMED", Color(0.45, 1.0, 0.6), "+" + Loot.short(l.amount))


# --- room hazards -------------------------------------------------------------------------
const NOTICE := 6.0      # metres outside a hazard's room at which its warning shows: always before the doors can seal

## A stretch of wall for a lever, away from doorways and stairs.
func _switch_wall(r: Dictionary) -> Array:
	var rect: Rect2i = r.rect
	var c: Vector2i = r.center
	var fits := []
	for x in range(rect.position.x + 1, rect.end.x - 1):
		for e: Array in [[Vector2i(x, rect.position.y), Vector2i.UP], [Vector2i(x, rect.end.y - 1), Vector2i.DOWN]]: fits.append(e)
	for y in range(rect.position.y + 1, rect.end.y - 1):
		for e: Array in [[Vector2i(rect.position.x, y), Vector2i.LEFT], [Vector2i(rect.end.x - 1, y), Vector2i.RIGHT]]: fits.append(e)
	var free := fits.filter(func(e: Array) -> bool:
		return not tiles.has(e[0] + e[1]) and e[0] not in _stair_tiles and not _reserved.has(e[0]) \
			and e[0].x not in [c.x, c.x - 1] and e[0].y not in [c.y, c.y - 1])
	if free.is_empty(): free = fits.filter(func(e: Array) -> bool: return not tiles.has(e[0] + e[1]))
	var pick: Array = free[hash([layout.seed, r.id]) % free.size()]
	_reserved[pick[0]] = true
	return pick


func _build_hazard(i: int) -> void:
	var h: Dictionary = hazards[i]
	h["on"] = true
	h["seen"] = false
	h["nodes"] = []
	h["lit"] = 0
	var dice := RandomNumberGenerator.new()
	dice.seed = hash([layout.seed, "hazard", i])
	for id: int in h.rooms:
		var r := rooms[id]
		var room := Rect2(Vector2(r.rect.position) * T, Vector2(r.rect.size) * T)
		for k: String in h.effects:
			var safe: Array[Vector3] = []
			if k == "shadow":
				for t in torches:
					if room.has_point(Vector2(t.x, t.z)): safe.append(t)
			elif k == "poison":              # one pocket to each side of the room, never on top of each other
				var turn := dice.randf() * TAU
				for n in 3:
					var a := turn + n * TAU / 3.0
					safe.append(center(r) + Vector3(sin(a) * room.size.x, 0, cos(a) * room.size.y) * 0.29)
			var z := RoomHazard.create(k, room, safe, dice)
			add_child(z)
			h.nodes.append(z)
	var e: Dictionary = Hazards.EFFECTS[h.effects[0]]
	match h.end:
		"switch": _lever(h, e.color)
		"braziers":
			var r := rooms[h.rooms[0]]
			for n in 3:
				var a := n * TAU / 3.0 + PI / 6.0
				_brazier(h, center(r) + Vector3(sin(a), 0, cos(a)) * mini(r.rect.size.x, r.rect.size.y) * T * 0.27)


func _lever(h: Dictionary, c: Color) -> void:
	var d := Vector3(h.wall[1].x, 0, h.wall[1].y)
	var p := pos(h.wall[0]) + d * 1.0
	h["lever"] = p
	_stair_part(self, "post_" + theme.wall, p)
	box(Vector3(1, 1.4, 1), Transform3D(Basis.IDENTITY, p + Vector3.UP * 0.7))
	var iron := StandardMaterial3D.new()
	iron.albedo_color = Color(0.32, 0.3, 0.3)
	iron.metallic = 0.8
	iron.roughness = 0.45
	var arm := Node3D.new()
	add_child(arm)
	arm.position = p + Vector3.UP * 1.3
	arm.rotation = Vector3(0, atan2(d.x, d.z), 0)
	var rod := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.07
	cyl.bottom_radius = 0.1
	cyl.height = 1.4
	rod.mesh = cyl
	rod.material_override = iron
	rod.position.y = 0.65
	arm.add_child(rod)
	var knob := MeshInstance3D.new()
	var ball := SphereMesh.new()
	ball.radius = 0.26
	ball.height = 0.52
	knob.mesh = ball
	var glow := StandardMaterial3D.new()
	glow.albedo_color = c
	glow.emission_enabled = true
	glow.emission = c
	glow.emission_energy_multiplier = 2.0
	knob.material_override = glow
	knob.position.y = 1.4
	arm.add_child(knob)
	arm.rotation.x = -0.7      # leaning out into the room
	var l := OmniLight3D.new()
	l.light_color = c
	l.light_energy = 4.0
	l.omni_range = 7.0
	l.position = p + Vector3.UP * 2.2 - d * 0.6
	add_child(l)
	var it := add_interactable(p, "Throw the switch", Callable(), 2.8)
	it.fn = func() -> void:
		interactables.erase(it)
		create_tween().tween_property(arm, "rotation:x", 0.1, 0.25).set_trans(Tween.TRANS_BACK)
		glow.emission_energy_multiplier = 0.0
		glow.albedo_color = Color(0.2, 0.18, 0.17)
		l.queue_free()
		Sfx.play("chain", 0.0, 0.05, 0.7)
		end_hazard(h)


func _brazier(h: Dictionary, p: Vector3) -> void:
	_stair_part(self, "post_" + theme.wall, p)
	box(Vector3(1, 1.4, 1), Transform3D(Basis.IDENTITY, p + Vector3.UP * 0.7))
	var it := add_interactable(p, "Light the brazier", Callable(), 2.7)
	it["brazier"] = h
	it.fn = func() -> void:
		interactables.erase(it)
		var f := _fire(1.4)
		add_child(f)
		f.position = p + Vector3.UP * 1.3
		Game.fx.burst(p + Vector3.UP * 1.5, theme.torch, 18, 5.0, 1.4, 0.5)
		Sfx.play("ignite", -4.0)
		h.lit += 1
		if h.lit >= 3: end_hazard(h)
		else: Game.toast.emit("%d of 3 braziers lit" % h.lit, theme.torch.lightened(0.2))


func end_hazard(h: Dictionary) -> void:
	if not h.on: return
	h.on = false
	for z: RoomHazard in h.nodes: z.stop()
	h.nodes.clear()
	for i: Dictionary in interactables.duplicate():
		if i.has("brazier") and is_same(i.brazier, h): interactables.erase(i)
	_lifted_t = Time.get_ticks_msec() * 0.001
	var e: Dictionary = Hazards.EFFECTS[h.effects[0]]
	Game.hud.banner("%s ENDED" % hazard_name(h).to_upper(), e.color.lightened(0.25), "%d rooms are safe again" % h.rooms.size() if h.rooms.size() > 1 else "The room is safe again", 2.2)
	Sfx.play("levelup", -5.0, 0.0, 0.8)


func hazard_name(h: Dictionary) -> String:
	return " and ".join(h.effects.map(func(k: String) -> String: return Hazards.EFFECTS[k].name))


## The hazard that fills this room, {} once it has ended.
func hazard_in(id: int) -> Dictionary:
	for h: Dictionary in hazards:
		if h.on and id in h.rooms: return h
	return {}


func _hazards_at(p: Vector3) -> Array:
	return hazard_in(room_at(p)).get("nodes", []).filter(func(z: RoomHazard) -> bool: return z.holds(p))


func _tick_hazards(dt: float, p: Player) -> void:
	p.drag = 1.0
	p.regen = 1.0
	p.in_hazard = not _hazards_at(p.global_position).is_empty()
	if p.in_hazard and Game.set_active("glass"): _wither(dt)
	var dark := false
	for h: Dictionary in hazards:
		if not h.on: continue
		for z: RoomHazard in h.nodes:
			var near := z.rect.grow(NOTICE).has_point(Vector2(p.global_position.x, p.global_position.z))
			if near and not h.seen:
				h.seen = true
				Game.hud.banner(hazard_name(h).to_upper(), Hazards.EFFECTS[h.effects[0]].color, Hazards.ENDS[h.end], 3.2)
				Sfx.play("telegraph", -2.0, 0.0, 0.6)
			z.visible = z.rect.grow(40.0).has_point(Vector2(p.global_position.x, p.global_position.z))
			if near or z.meter > 0.0: z.tick(dt, p)
			if p.state == Player.S.DEAD: return
			dark = dark or (z.kind == "shadow" and z.holds(p.global_position) and not z.in_safe_spot(p.global_position))
	gloom = move_toward(gloom, 1.0 if dark or blackout else 0.0, dt * 2.5)


## Stormglass: a hazard room wears its own foes down.
func _wither(dt: float) -> void:
	_wither_t += dt
	if _wither_t < 1.0: return
	_wither_t = 0.0
	for f: Foe in Game.foes.duplicate():
		if not hazard_in(room_at(f.global_position)).is_empty(): f.shock(0.02, false)


# --- encounters --------------------------------------------------------------------------
func _physics_process(dt: float) -> void:
	var p := Game.player
	if not is_instance_valid(p) or p.state == Player.S.DEAD: return
	var id := room_at(p.global_position)
	if id >= 0:
		current = id
		visited[id] = true
		var r := rooms[id]
		if not r.cleared and active_room < 0:
			var inner := Rect2(Vector2(r.rect.position) * T, Vector2(r.rect.size) * T).grow(-2.2)
			if inner.has_point(Vector2(p.global_position.x, p.global_position.z)): _begin(r)
	_tick_hazards(dt, p)
	if p.state == Player.S.DEAD: return
	if active_room >= 0: _run_encounter(dt)
	if _way_on == 1: _open_way_on()


func _begin(r: Dictionary) -> void:
	active_room = r.id
	_waves = _plan(r)
	_wave_t = 0.0
	_spawned = 0
	_seal(r)
	Sfx.music("music_battle")
	Sfx.play("ignite", -6.0)
	var tip: int = Game.profile.tutorial - 1
	if tip >= 0 and tip < TIPS.size():
		Game.hud.tip(TIPS[tip])
		Game.profile.tutorial += 1
	if r.type == "boss":
		pass
	elif r.type == "guardian": Game.hud.banner("FLOOR GUARDIANS", Color(1.0, 0.5, 0.25))


## Encounter budget grows with floor and depth. Each wave is an array of spawn specs.
func _plan(r: Dictionary) -> Array:
	var out := []
	if r.type == "boss":
		var id := Bosses.at(level)
		if not Bosses.ALL[id].has("with"): return [[{"kind": id, "boss": true}]]
		return [[{"kind": id, "boss": true, "pos": center(r) + Vector3(-3.5, 0, 0)}, {"kind": Bosses.ALL[id].with, "boss": true, "pos": center(r) + Vector3(3.5, 0, 0)}]]
	var waves := 2 + (1 if level >= 4 and rng.randf() < 0.5 else 0)
	var far: float = r.depth * (0.2 if DungeonGen.is_big(level) else 0.4)      # big floors run about twice as deep
	var size := mini(5 + int(level * 0.5) + int(far), 11)
	for w in waves:
		var list := []
		for i in size + (1 if w > 0 else 0): list.append({"kind": Foes.pick_mob(level, rng)})
		out.append(list)
	if r.type in ["elite", "guardian"]:
		for k in (2 if r.type == "guardian" and level > 3 else 1):
			var mods: Array[String] = []
			var pool := Foes.ELITE.keys()
			for i in (2 if level >= 6 else 1): mods.append(pool.pop_at(rng.randi() % pool.size()))
			out[-1].push_front({"kind": ["warrior", "rogue", "mage"][rng.randi() % 3], "elite": mods})
	for i in hazards.size():
		if hazards[i].end != "keeper" or hazards[i].source != r.id or not hazards[i].on: continue
		var mods: Array[String] = [Foes.ELITE.keys()[rng.randi() % Foes.ELITE.size()]]
		out[-1].push_front({"kind": ["warrior", "rogue", "mage"][rng.randi() % 3], "elite": mods, "keeper": i})
	return out


func _seal(r: Dictionary) -> void:
	var rect: Rect2i = r.rect
	for t: Vector2i in tiles:
		if tiles[t] != r.id: continue
		for d in DungeonGen.DIRS:
			if tiles.has(t + d) and not rect.has_point(t + d):
				var b := StaticBody3D.new()
				b.collision_layer = 8
				add_child(b)
				var yaw := 0.0 if d.x == 0 else PI / 2
				b.position = pos(t) + Vector3(d.x, 0, d.y) * T * 0.5
				b.rotation.y = yaw
				box(Vector3(T, 6, 0.6), Transform3D(Basis.IDENTITY, Vector3.UP * 3), b)
				var m := MeshInstance3D.new()
				var q := QuadMesh.new()
				q.size = Vector2(T, 3.6)
				q.center_offset.y = 1.8
				m.mesh = q
				var sm := ShaderMaterial.new()
				sm.shader = load("res://shaders/flame.gdshader")
				sm.set_shader_parameter("barrier", 1.0)
				sm.set_shader_parameter("color", theme.torch)
				sm.set_shader_parameter("cold", theme.cold)
				m.material_override = sm
				m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				b.add_child(m)
				_barriers.append(b)


func _run_encounter(dt: float) -> void:
	_wave_t -= dt
	if not _spawn_q.is_empty():
		if _wave_t <= 0.0:
			_wave_t = 0.14
			_spawn(_spawn_q.pop_front())
		return
	if not _waves.is_empty():
		if _wave_t <= 0.0 and Game.foes.size() <= (2 if _spawned > 0 else 0):
			_spawn_q = _waves.pop_front()
			_wave_t = 0.5
		return
	if Game.foes.is_empty(): _finish()


func _spot(r: Dictionary) -> Vector3:
	var inner := Rect2(Vector2(r.rect.position) * T, Vector2(r.rect.size) * T).grow(-2.4)
	var best := center(r)
	for i in 14:
		var p := Vector3(rng.randf_range(inner.position.x, inner.end.x), 0, rng.randf_range(inner.position.y, inner.end.y))
		var d := p.distance_to(Game.player.global_position)
		if d > 5.0 and d < 17.0 and _free(p): return p
		if d > 4.0: best = p
	return best


func _free(p: Vector3) -> bool:
	var q := PhysicsShapeQueryParameters3D.new()
	var s := SphereShape3D.new()
	s.radius = 0.9
	q.shape = s
	q.transform.origin = p + Vector3.UP * 1.3
	q.collision_mask = 1 | 8 | 16
	return get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty()


func _spawn(spec: Dictionary) -> Foe:
	var r := rooms[active_room if active_room >= 0 else current]
	var mods: Array[String] = []
	mods.assign(spec.get("elite", []))
	var f := Foe.create(spec.kind, level, mods, spec.get("boss", false))
	f.position = spec.get("pos", center(r) if f.boss else _spot(r))
	if spec.has("keeper"):
		var h: Dictionary = hazards[spec.keeper]
		var e: Dictionary = Hazards.EFFECTS[h.effects[0]]
		f.epithet = e.keeper
		f.died.connect(func(_f: Foe) -> void: end_hazard(h))
		Game.hud.banner(e.keeper.to_upper(), e.color, "Slay it to end the %s" % e.name)
		Sfx.play("roar", -4.0, 0.05, 1.3)
	f.died.connect(_on_died)
	add_child(f)
	f.reset_physics_interpolation()
	_spawned += 1
	if f.boss:
		Game.hud.bosses.append(f)
		Game.hud.banner(f.data.name.to_upper(), Color(1.0, 0.45, 0.3), "Floor %d" % level)
		Sfx.play("roar")
		Game.camera.shake(0.7)
	return f


func summon(p: Vector3, n: int, _lvl: int) -> void:
	for i in n:
		var a := TAU * i / n
		var q := p + Vector3(sin(a), 0, cos(a)) * 3.0
		_spawn({"kind": "minion", "pos": q if walkable(q) else p})


func _on_died(f: Foe) -> void:
	var p := f.global_position
	for z: RoomHazard in _hazards_at(Game.player.global_position):
		if z.kind == "blood": Game.player.heal(Game.stats.hp * RoomHazard.BLOOD_KILL)
	var mult := pow(1.17, level - 1)
	_embers(p, int(f.data.embers * mult * (4.0 if not f.elite.is_empty() else 1.0)))
	if f.boss and Game.foes.any(func(o: Foe) -> bool: return o.boss): pass       # its other half still stands
	elif f.boss:
		for i in 3: drop(p, _roll(Loot.MAGIC))             # never anything Common: the other tiers share its part
		Game.profile.shards += 12 + level * 2
		Game.toast.emit("+%d Shards" % (12 + level * 2), Color(0.6, 0.85, 1.0))
		for o: Foe in Game.foes.duplicate(): o._hurt(1e9)
	elif not f.elite.is_empty():
		drop(p, _roll(Loot.MAGIC))
		if Game.rng.randf() < 0.3: drop(p, _roll())
		Game.profile.shards += 3 + int(level / 2.0)
		if Game.player.flasks < Game.player.max_flasks():
			Game.player.flasks += 1
			Game.toast.emit("Flask refilled", Color(1.0, 0.7, 0.3))
	elif Game.rng.randf() < (0.08 if f.data.poise > 30.0 else 0.035): drop(p, _roll())


func _finish() -> void:
	var r := rooms[active_room]
	r.cleared = true
	active_room = -1
	Game.hud.bosses.clear()
	for b in _barriers: b.queue_free()
	_barriers.clear()
	Sfx.music("music_hub")
	Sfx.play("levelup", -6.0)
	if r.type in ["boss", "guardian"]:
		cleared_exit = true
		_chest(center(r) + (stairs.on as Transform3D).basis.z * 5.0, true, Loot.MAGIC if r.type == "boss" else 0)
		_way_on = 1
		floor_cleared.emit()
		Game.hud.banner("FLOOR %d CLEARED" % level, Color(1.0, 0.8, 0.4), "The way %s is open" % flights.on)
	else:
		if Time.get_ticks_msec() * 0.001 - _lifted_t > 1.5: Game.hud.banner("ROOM CLEARED", Color(0.95, 0.85, 0.6))
		if r.type == "elite" or rng.randf() < 0.3: _chest(center(r), false)
	Game.save_game()


## The wall before the stairs gives way (at the top of the tower the slab over them, once nobody is standing on it).
func _open_way_on() -> void:
	if on_stairs(Game.player.global_position, 0.7): return
	_way_on = 2
	open_stairs("on")
	var xf: Transform3D = stairs.on
	for c in get_children():
		if c is LootDrop and on_stairs(c.global_position, 0.3): c.global_position = xf * Vector3(randf_range(-2.0, 2.0), 0, 2.2)
	for k in 3: Game.fx.burst(xf * (Vector3(0, 0.4 + k * 1.2, 0.6) if flights.on == "up" else Vector3(0, 0.2, -1.5 - k * 2.4)), Color(0.5, 0.46, 0.42), 16, 5.0, 3.0, 0.8, Vector3.UP, 80.0, 7.0)
	Game.camera.shake(0.5)
	Sfx.play("break", -2.0, 0.1)
	if flights.on == "up": add_interactable(xf * Vector3(0, 0, -2.5), "Climb", func() -> void: Game.main.portal_menu(), 5.0)
	else: add_interactable(xf * Vector3(0, 0, -4.0), "Return to the Hearth", func() -> void: Game.main.portal_menu(), 5.2)

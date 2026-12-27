class_name Dungeon
extends World
## A playable floor: rooms seal on entry, waves spawn, rewards drop, exit portal opens.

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
var boss: Foe
var cleared_exit := false
var _waves: Array = []
var _wave_t := 0.0
var _barriers: Array[Node3D] = []
var _spawn_q: Array = []
var _spawned := 0


func build(lvl: int, seed_v: int) -> void:
	level = lvl
	layout = DungeonGen.generate(seed_v, lvl)
	rooms = layout.rooms
	tiles = layout.tiles
	rng.seed = seed_v + 99
	theme = Foes.theme(lvl)
	setup_environment()
	build_tiles()
	for r in rooms:
		r["cleared"] = r.type in ["start", "treasure", "shrine"]
		_decorate(r)
	flush()
	_place_lost()
	Sfx.music("music_hub")
	visited[0] = true


func center(r: Dictionary) -> Vector3:
	return Vector3((r.rect.position.x + r.rect.size.x * 0.5) * T, 0, (r.rect.position.y + r.rect.size.y * 0.5) * T)


func room_at(p: Vector3) -> int:
	return tiles.get(tile_at(p), -1)


func _decorate(r: Dictionary) -> void:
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
		if tiles.has(t + d): continue
		var lane: bool = t.x in [c.x, c.x - 1] or t.y in [c.y, c.y - 1]
		n += 1
		var yaw := atan2(-d.x, -d.y)
		var wall := pos(t) + Vector3(d.x, 0, d.y) * T * 0.5
		if n % 4 == 1:
			torch(t, d, lights < want)
			lights += 1
		elif n % 4 == 2:
			batch(theme.banner, t, Transform3D(Basis(Vector3.UP, yaw), wall))
		elif not lane and r.type != "start" and rng.randf() < 0.7:
			var p := pos(t) + Vector3(d.x, 0, d.y) * 0.7 + Vector3(rng.randf_range(-0.4, 0.4), 0, rng.randf_range(-0.4, 0.4))
			var id: String = ["barrel_large", "crates_stacked", "box_large", "keg_decorated", "box_stacked"][rng.randi() % 5]
			var node := MeshInstance3D.new()
			node.mesh = Art.mesh(id)
			node.material_override = Art.material("prop")
			node.position = p
			node.rotation.y = rng.randf() * TAU
			add_child(node)
			breakables.append({"pos": p, "node": node, "shape": box(Vector3(1.6, 2, 1.6), Transform3D(Basis.IDENTITY, p + Vector3.UP))})
	if rect.size.x >= 7 and rect.size.y >= 7 and r.type != "boss":
		for o in [Vector2i(1, 1), Vector2i(rect.size.x - 1, 1), Vector2i(1, rect.size.y - 1), Vector2i(rect.size.x - 1, rect.size.y - 1)]:
			if rng.randf() < 0.55: _pillar((rect.position + o + Vector2i(1 if o.x == 1 else -1, 1 if o.y == 1 else -1)))
	elif r.type == "boss":
		for o in [Vector2i(2, 2), Vector2i(7, 2), Vector2i(2, 7), Vector2i(7, 7)]: _pillar(rect.position + o)
	match r.type:
		"treasure": _chest(center(r), true)
		"shrine": _shrine(center(r))


func _pillar(corner: Vector2i) -> void:
	var p := Vector3(corner.x * T, 0, corner.y * T)
	batch("pier", corner, Transform3D(Basis.IDENTITY, p))
	box(Vector3(1.5, 5, 1.5), Transform3D(Basis.IDENTITY, p + Vector3.UP * 2.5))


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
		for k in (3 if gold else 2): drop(p, _roll(maxi(min_rarity, Loot.MAGIC if gold and k == 0 else 0)))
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
	var mf: float = Game.stats.magic_find + Game.player.rank() * 0.07 + level * 0.02
	return Loot.generate(Game.rng, level, Loot.roll_rarity(Game.rng, mf, min_r))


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
	Game.hud.number(p + Vector3.UP * 1.6, "+%d" % n, Color(1.0, 0.62, 0.25), 0.8)


func on_break(p: Vector3) -> void:
	if randf() < 0.45: _embers(p, int(randf_range(2, 5) * pow(1.17, level - 1)))
	if randf() < 0.035: drop(p, _roll())


# --- death marker ---------------------------------------------------------------------
func _place_lost() -> void:
	var l: Dictionary = Game.profile.lost
	if l.is_empty() or l.floor != level: return
	var p := center(rooms[clampi(l.room, 0, rooms.size() - 1)]) + Vector3(2.5, 0, 2.5)
	var f := Game.fx.flame(1.5, Color(0.35, 1.0, 0.55))
	add_child(f)
	f.position = p
	var i := add_interactable(p, "Reclaim %d lost Embers" % l.amount, Callable(), 2.4)
	i.fn = func() -> void:
		interactables.erase(i)
		f.queue_free()
		Game.gain_embers(l.amount)
		Game.fx.orbs(p, 5, Color(0.35, 1.0, 0.55))
		Game.profile.lost = {}
		Game.save_game()
		Sfx.play("ignite")
		Game.hud.banner("EMBERS RECLAIMED", Color(0.45, 1.0, 0.6), "+%d" % l.amount)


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
	if active_room >= 0: _run_encounter(dt)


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
		return [[{"kind": Foes.boss_for(level), "boss": true}]]
	var waves := 2 + (1 if level >= 4 and rng.randf() < 0.5 else 0)
	var size := mini(5 + int(level * 0.5) + int(r.depth * 0.4), 11)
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
	f.died.connect(_on_died)
	add_child(f)
	f.reset_physics_interpolation()
	_spawned += 1
	if f.boss:
		boss = f
		Game.hud.boss = f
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
	var mult := pow(1.17, level - 1)
	_embers(p, int(f.data.embers * mult * (4.0 if not f.elite.is_empty() else 1.0)))
	if f.boss:
		for i in 5: drop(p, _roll(Loot.EPIC if i == 0 else (Loot.RARE if i < 3 else Loot.MAGIC)))
		if Game.rng.randf() < 0.45: drop(p, Loot.generate(Game.rng, level, [Loot.LEGENDARY, Loot.SET][Game.rng.randi() % 2]))
		Game.profile.shards += 12 + level * 2
		Game.toast.emit("+%d Shards" % (12 + level * 2), Color(0.6, 0.85, 1.0))
		for o: Foe in Game.foes.duplicate(): o._hurt(1e9)
	elif not f.elite.is_empty():
		drop(p, _roll(Loot.RARE))
		if Game.rng.randf() < 0.6: drop(p, _roll(Loot.MAGIC))
		Game.profile.shards += 3 + int(level / 2.0)
		if Game.player.flasks < Game.player.max_flasks():
			Game.player.flasks += 1
			Game.toast.emit("Flask refilled", Color(1.0, 0.7, 0.3))
	elif Game.rng.randf() < (0.16 if f.data.poise > 30.0 else 0.075): drop(p, _roll())


func _finish() -> void:
	var r := rooms[active_room]
	r.cleared = true
	active_room = -1
	Game.hud.boss = null
	for b in _barriers: b.queue_free()
	_barriers.clear()
	Sfx.music("music_hub")
	Sfx.play("levelup", -6.0)
	if r.type in ["boss", "guardian"]:
		cleared_exit = true
		_chest(center(r) + Vector3(0, 0, -5), true, Loot.RARE if r.type == "boss" else Loot.MAGIC)
		_portal(center(r) + Vector3(0, 0, 4))
		floor_cleared.emit()
		Game.hud.banner("FLOOR %d CLEARED" % level, Color(1.0, 0.8, 0.4), "The way down is open")
	else:
		Game.hud.banner("ROOM CLEARED", Color(0.95, 0.85, 0.6))
		if r.type == "elite" or rng.randf() < 0.3: _chest(center(r), false, Loot.MAGIC if r.type == "elite" else 0)
	Game.save_game()


func _portal(p: Vector3) -> void:
	var m := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 1.25
	tm.outer_radius = 1.5
	tm.rings = 24
	tm.ring_segments = 8
	m.mesh = tm
	var mat := StandardMaterial3D.new()
	mat.albedo_color = theme.torch
	mat.emission_enabled = true
	mat.emission = theme.torch
	mat.emission_energy_multiplier = 2.0
	m.material_override = mat
	m.position = p + Vector3.UP * 1.7
	m.rotation.x = PI / 2
	add_child(m)
	var q := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(4.4, 4.4)
	q.mesh = qm
	q.material_override = Game.fx.glow_mat(theme.torch)
	q.position = m.position
	add_child(q)
	add_interactable(p, "Enter portal", func() -> void: Game.main.portal_menu(), 3.0)

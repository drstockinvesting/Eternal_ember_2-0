class_name TestBot
extends Node
## Plays the game through the public input layer (InputMap actions) - used by balance sims and screenshots.

var skill := 0.75          ## chance to react to a telegraph
var t := 0.0
var used := {}
var _held := {}
var _decided := {}
var _stuck := 0.0
var _around := 0.0
var _around_t := 0.0
var _airing := false
var _last := Vector3.ZERO


func press(a: String, time := 0.05) -> void:
	if _held.has(a): return
	Input.action_press(a)
	_held[a] = time
	used[a] = used.get(a, 0) + 1


func _exit_tree() -> void:
	for a: String in _held: Input.action_release(a)
	Controls.touch_move = Vector2.ZERO


func _physics_process(dt: float) -> void:
	t += dt
	for a: String in _held.keys():
		_held[a] -= dt
		if _held[a] <= 0.0:
			Input.action_release(a)
			_held.erase(a)
	var p := Game.player
	if p.state == Player.S.DEAD or not p.control: return
	var d := Game.main.world as Dungeon
	if d == null: return
	var goal := Vector3.INF
	var foe := _prey(p)
	_waves(p)
	var here := d.hazard_in(d.room_at(p.global_position))
	var refuge := _survive(d, p, here)
	if foe:
		if p.hp < Game.stats.hp * 0.4 and p.flasks > 0: press("flask")
		for f in Game.foes:
			if f.state == Foe.S.ATTACK and f.st > f._atk.wind_r - 0.17 and f.st < f._atk.wind_r and f.global_position.distance_to(p.global_position) < f._atk.max + 3.0:
				var k := "%s%d" % [f.get_instance_id(), int((t - f.st) * 10)]
				if not _decided.has(k):
					_decided[k] = true
					if randf() < skill: press("guard" if not f._atk.red and randf() < 0.4 else "dodge", 0.12)
		if p.gauge >= 100.0: press("ember")
		var gap := p._gap(foe)
		if gap < 3.2:
			var r := randf()
			if r < 0.18: press("light")
			elif r < 0.21: press("heavy", 0.05)
			elif r < 0.216: press("heavy", 0.35)
			elif r < 0.226: press("skill1" if randf() < 0.5 else "skill2")
			elif r < 0.229: press("swap")
			elif r < 0.231: press("jump")
			Controls.touch_move = Vector2.ZERO
			if foe.state != Foe.S.STUN and gap > 1.6: goal = foe.global_position
		else: goal = foe.global_position
	else:
		goal = _explore(d)
	if refuge != Vector3.INF: goal = refuge
	if goal != Vector3.INF:
		var to := goal - p.global_position
		to.y = 0
		var l := Game.camera.basis_flat().inverse() * to.normalized()
		Controls.touch_move = Vector2(l.x, l.z).limit_length(1.0) if to.length() > 0.5 else Vector2.ZERO
		if Vector2(p.global_position.x - _last.x, p.global_position.z - _last.z).length() < 0.02: _stuck += dt
		else: _stuck = maxf(0.0, _stuck - dt)
		if _stuck > 0.5:
			_around = randf_range(1.2, 1.9) * (1.0 if randf() < 0.5 else -1.0)
			_around_t = 0.5
			_stuck = 0.0
			if randf() < 0.5: press("light")
		if _around_t > 0.0:              # around whatever stands there, keeping to one side
			_around_t -= dt
			Controls.touch_move = Controls.touch_move.rotated(_around)
	_last = p.global_position


## Whom to go for: blooms first, and as often as `skill` allows the pillar or the one with the candle that is real.
func _prey(p: Player) -> Foe:
	for f in Game.foes:
		if f is BossPart and f.what == "bloom": return f
	for b in Game.hud.bosses:
		if not is_instance_valid(b) or not b.alive or b.mode == "": continue
		var k := "%s%s%d" % [b.get_instance_id(), b.mode, int(t - b._mode_t)]
		if not _decided.has(k): _decided[k] = randf() < skill * 0.4        # it takes a moment to see through it
		if not _decided[k]: continue
		if b.mode == "dark": return b
		for f in b.parts: if f.real: return f
	return p.pick_target(Vector3.ZERO, 40.0)


## Jumps the waves it sees coming.
func _waves(p: Player) -> void:
	for b in Game.hud.bosses:
		if not is_instance_valid(b): continue
		for w: Dictionary in b.waves:
			if w.t < 1.0: continue
			var side := -1.0 if w.back else 1.0
			var at: float = (w.area.end if w.back else w.area.position)[w.axis] + side * (w.t - 1.0) * Boss.WAVE_SPEED
			var gap: float = (p.global_position[0 if w.axis == 0 else 2] - at) * side
			if gap < 1.0 or gap > 3.2: continue
			var k := "w%d%.2f" % [b.get_instance_id(), t - w.t]
			if not _decided.has(k):
				_decided[k] = true
				if randf() < skill: press("jump", 0.1)


## Reacts to a room hazard as often as `skill` allows. Returns where to go because of it, or INF.
func _survive(d: Dungeon, p: Player, h: Dictionary) -> Vector3:
	if h.is_empty(): return Vector3.INF
	if p.root_t > 0.0 and randf() < skill * 0.1: press("dodge", 0.1)
	for z: RoomHazard in h.nodes:
		if z.danger(p.global_position):
			var k := "%s%d" % [z.get_instance_id(), int(t * 2.0)]
			if not _decided.has(k):
				_decided[k] = true
				if randf() < skill: press("dodge", 0.1)
		var flee: bool = (z.kind == "poison" and (z.meter > 0.75 or (_airing and z.meter > 0.1))) or (z.kind == "shadow" and z._t > 0.5
			and Game.foes.any(func(f: Foe) -> bool: return not f.data.has("ranged")))       # archers and mages never come to the light: go and get them
		if z.kind == "poison": _airing = flee
		if flee and not z.spots.is_empty() and not Game.foes.is_empty():       # an empty room is left, not sheltered in
			var best := z.spots[0]
			for s in z.spots:
				if s.distance_to(p.global_position) < best.distance_to(p.global_position): best = s
			return Vector3(best.x, 0, best.z)
	if h.end == "braziers":
		for i in d.interactables:
			if not i.has("brazier") or not is_same(i.brazier, h): continue
			if i.pos.distance_to(p.global_position) < i.r - 0.2: press("interact")
			return i.pos
	return Vector3.INF


func _explore(d: Dungeon) -> Vector3:
	var p := Game.player.global_position
	for i in d.interactables:
		if i.label in ["Open chest", "Kindle shrine", "Throw the switch"] or i.label.begins_with("Reclaim"):
			if d.room_at(i.pos) == d.current:
				if i.pos.distance_to(p) < i.r - 0.2:
					press("interact")
					return Vector3.INF
				return i.pos
	for c in d.get_children():
		if c is LootDrop and d.room_at(c.global_position) == d.current and Game.profile.bag.size() < Game.BAG_SIZE: return c.global_position
	for z in [true, false]:       # around rooms that are still dangerous while there is anything else to do
		var to := _toward_next(d, p, z)
		if to != Vector3.INF: return to
	return Vector3.INF


## BFS over tiles to the nearest uncleared room (exit last).
func _toward_next(d: Dungeon, p: Vector3, wary: bool) -> Vector3:
	var start := d.tile_at(p)
	var q: Array[Vector2i] = [start]
	var prev := {start: start}
	var goal := Vector2i(9999, 0)
	var fallback := goal
	while not q.is_empty():
		var c: Vector2i = q.pop_front()
		var rid: int = d.tiles[c]
		if wary and rid >= 0 and rid != d.current and not d.hazard_in(rid).is_empty(): continue
		if rid >= 0 and not d.rooms[rid].cleared and c == d.rooms[rid].center:
			if d.rooms[rid].type in ["boss", "guardian"]: fallback = c
			else:
				goal = c
				break
		if rid >= 0 and d.rooms[rid].type in ["boss", "guardian"] and not d.rooms[rid].cleared and fallback.x != 9999: pass
		for o in DungeonGen.DIRS:
			var n := c + o
			if d.tiles.has(n) and not prev.has(n):
				prev[n] = c
				q.append(n)
	if goal.x == 9999 and not wary: goal = fallback
	if goal.x == 9999: return Vector3.INF
	while prev[goal] != start and goal != start: goal = prev[goal]
	return d.pos(goal)


## Dress like a sensible player: equip upgrades, spend everything at the hearth.
func manage(rest := false) -> void:
	for it: Dictionary in Game.profile.bag.duplicate():
		var s: String = it.slot if it.slot != "weapon" else Game._best_weapon_slot(it)
		if Loot.score(it) > Loot.score(Game.profile.equip.get(s, {})): Game.equip_item(it, s)
	for it: Dictionary in Game.profile.bag.duplicate(): Game.salvage(it)
	if rest:
		while Game.level_up(["str", "vit", "str", "vit", "dex", "end", "flm"][Game.profile.level % 7]): pass
		while Game.profile.points > 0:
			var ids := ["edge", "vigor", "keen", "flow", "kindle", "focus", "wind", "fortune"].filter(func(i: String) -> bool: return Game.profile.skills.get(i, 0) < 1)
			if ids.is_empty(): break
			Game.learn_skill(ids[randi() % ids.size()])
		var deep: bool = Game.profile.max_floor > Foes.STEEP_TO       # tempering is cheap down there, so everyone does more of it
		for i in 20:
			for s: String in (Loot.SLOTS if deep else ["weapon1", "weapon2", "chest", "helm"]):
				if Game.profile.equip.has(s) and Game.profile.equip[s].plus < (8 if deep else 4): Game.upgrade(Game.profile.equip[s])

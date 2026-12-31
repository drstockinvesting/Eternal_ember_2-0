extends Node
## Scripted checks of signature mechanics in the live game.
## godot --headless --fixed-fps 60 res://tests/mechanics.tscn   (use a throwaway XDG_DATA_HOME: this writes a save)
var fails := 0


func ok(c: bool, what: String) -> void:
	print("ok    " if c else "FAIL  ", what)
	if not c: fails += 1


func frames(n: int) -> void:
	for i in n: await get_tree().physics_frame


func tap(a: String, n := 3) -> void:
	Input.action_press(a)
	await frames(n)
	Input.action_release(a)


func arena(kind := "warrior", dist := 2.0, boss := false, lvl := 1) -> Foe:
	var m: Node = Game.main
	m._load_world(lvl)            # not a refuge
	var d: Dungeon = m.world
	d.set_physics_process(false)
	Game.camera.lock = null
	Game.player.restore()
	var c := d.center(d.rooms[0])
	Game.player.teleport(c, 0.0)
	var f := Foe.create(kind, lvl, [], boss)
	f.position = c + Vector3(0, 0, dist)
	d.add_child(f)
	await frames(2)
	if not boss: f.state = Foe.S.CHASE
	f._cd = 99.0
	f._face = PI
	return f


func clear_save() -> void:
	for end: String in ["", ".tmp", ".bad"]:
		if FileAccess.file_exists(Game.save_path + end): DirAccess.remove_absolute(Game.save_path + end)


func attack(f: Foe, i: int) -> void:
	f._begin(Foes.attack(f.data.attacks[i]))


func _ready() -> void:
	Game.save_enabled = false
	Game.profile = Game.new_profile()
	Game.recompute()
	seed(11)
	add_child(load("res://scenes/main.tscn").instantiate())
	run.call_deferred()


func run() -> void:
	var m: Node = Game.main
	m.start_game()
	var p := Game.player
	# Plain hit
	var f := await arena()
	attack(f, 0)
	await frames(70)
	ok(p.hp < Game.stats.hp, "unanswered attack hurts")
	# Block
	f = await arena()
	Input.action_press("guard")
	await frames(20)
	attack(f, 0)
	await frames(60)
	Input.action_release("guard")
	ok(p.hp > Game.stats.hp * 0.95 and p.stamina < Game.stats.stamina, "guard trades stamina for safety (hp %d)" % p.hp)
	# Red ignores guard
	f = await arena()
	Input.action_press("guard")
	await frames(20)
	attack(f, 2)
	await frames(80)
	Input.action_release("guard")
	ok(p.hp < Game.stats.hp * 0.9, "red attack goes through guard")
	# Perfect guard + riposte
	f = await arena()
	attack(f, 0)
	await frames(int((f._atk.wind_r - 0.08) * 60))
	await tap("guard", 2)
	await frames(14)
	ok(p.hp == Game.stats.hp and f.vulnerable(), "perfect guard stuns attacker")
	var h := f.hp
	await tap("light")
	await frames(25)
	ok(p.move_id == "riposte" and f.hp < h - 30, "riposte lands (%d damage)" % (h - f.hp))
	# Perfect dodge
	f = await arena()
	attack(f, 0)
	await frames(int((f._atk.wind_r - 0.1) * 60))
	await tap("dodge", 2)
	await frames(8)
	ok(p.hp == Game.stats.hp and Game.foe_time < 0.5, "perfect dodge triggers Ember Time")
	await frames(150)
	ok(Game.foe_time == 1.0, "Ember Time ends")
	# Launch, follow, juggle, plunge
	f = await arena("minion")
	f.hp = 9999
	f.max_hp = 9999
	Input.action_press("heavy")
	var top := 0.0
	var mine := 0.0
	for i in 45:
		await frames(1)
		top = maxf(top, f.global_position.y)
		mine = maxf(mine, p.global_position.y)
	Input.action_release("heavy")
	ok(top > 1.2 and mine > 1.0, "held heavy launches foe %.1fm and follows %.1fm" % [top, mine])
	var c0 := p.combo
	for i in 3:
		await tap("light")
		await frames(12)
	ok(p.combo >= c0 + 2, "launched foe can be struck on (%d hits)" % (p.combo - c0))
	# A jump lasts as long with attacks as without, on every weapon, whether they hit or not
	for cls: String in Loot.WEAPONS:
		var times := {}
		for how: String in ["nothing", "light, no foe", "light, foe", "heavy, foe", "light then heavy, foe"]:
			f = await arena("minion")
			Game.active_weapon().cls = cls
			Game.active_weapon().model = Loot.WEAPONS[cls].models.keys()[0]
			Game.recompute()
			f.hp = 1e9
			f.max_hp = 1e9
			if how.ends_with("no foe") or how == "nothing": f.global_position += Vector3(0, 0, 30)
			await frames(20)
			p.buffer("jump")
			await frames(3)
			var n := 0
			var hits := p.combo
			while p.airborne() and n < 300:
				if n % 3 == 0 and how.begins_with("light"): p.buffer("heavy" if n > 15 and "then" in how else "light")
				elif n % 3 == 0 and how.begins_with("heavy"): p.buffer("heavy")
				await frames(1)
				n += 1
			times[how] = n
			if how == "light, foe": ok(p.combo > hits, "%s: air attacks hit (%d)" % [cls, p.combo - hits])
			await frames(60)
		var usual: int = times.nothing
		ok(usual > 30 and absi(times["light, no foe"] - usual) <= 2 and absi(times["light, foe"] - usual) <= 2 and times["heavy, foe"] <= usual and times["light then heavy, foe"] <= usual, "%s: attacks do not lengthen a jump %s" % [cls, times])
	# Every combo string runs for every weapon class
	for cls: String in Loot.WEAPONS:
		Game.active_weapon().cls = cls
		Game.active_weapon().model = Loot.WEAPONS[cls].models.keys()[0]
		Game.recompute()
		for s: String in ["LLLL", "LH", "LLH", "LLLH", "HH", "HL"]:
			f = await arena("minion", 1.8)
			f.hp = 9999
			p.god = true
			for ch in s:
				await tap("light" if ch == "L" else "heavy", 2)
				await frames(3)  # let the release register before the next press
				for i in 60:
					if p.state != Player.S.ATTACK or (p._at - p.move.c) * signf(p.move.s) >= 0.0: break
					await frames(1)
			var waited := 0
			while p.state != Player.S.MOVE and waited < 110:
				waited += 1
				await frames(1)
			if f.hp > 9999 - 15 or p.state != Player.S.MOVE: ok(false, "%s %s (state %d)" % [cls, s, p.state])
	p.god = false
	ok(true, "all combo strings executed")
	# Touch must survive the mouse events browsers and Windows send alongside it
	Controls.gameplay = true
	var td := InputEventScreenTouch.new()
	td.index = 0
	td.position = Vector2(200, 500)
	td.pressed = true
	Controls._input(td)
	Game.hud._input(td)
	var mm := InputEventMouseMotion.new()
	mm.relative = Vector2(30, 0)
	Controls._touch_ms = -10000
	Controls._input(mm)
	ok(Controls.touch, "mouse echo ignored while a finger is down")
	var tu: InputEventScreenTouch = td.duplicate()
	tu.pressed = false
	Controls._input(tu)
	Game.hud._input(tu)
	Controls._input(mm)
	ok(Controls.touch, "mouse echo ignored right after a tap")
	Controls._touch_ms = -10000
	Controls._input(mm)
	ok(not Controls.touch, "a real mouse still takes over")
	# Skills
	for id: String in Skills.ACTIVE:
		Game.profile.skills[id] = 5
		Game.profile.slots = [id, "hook" if id != "hook" else "wave"]
		p.cds = [0.0, 0.0]
		f = await arena("minion", 4.0 if id != "storm" else 1.5)
		f.hp = 99999
		await tap("skill1")
		await frames(140)
		ok(f.hp < 99999, "skill %s connects" % id)
	# Every boss attack
	for b: String in Bosses.ALL:
		var fired := 0
		for i in Bosses.ALL[b].attacks.size():
			f = await arena(b, 5.0, true, 52)
			p.god = true
			f.state = Foe.S.CHASE
			Game.metrics.clear()
			attack(f, i)
			f._again.clear()
			await frames(170)
			if Game.metrics.get("strikes", 0) >= 1: fired += 1
			else: print("      silent: ", f.data.attacks[i].id)
		f = await arena(b, 5.0, true, 3)
		p.god = true
		f.state = Foe.S.CHASE
		f.hp = f.max_hp * 0.4
		await frames(5)
		var paired: bool = f.data.has("pair")
		ok(fired == Bosses.ALL[b].attacks.size() and f.phase == (0 if paired else 1), "%s: %d attacks fire%s" % [b, fired, "" if paired else ", enrages as its health falls"])
	p.god = false
	# Death drops Embers; revisit reclaims
	m._load_world(1)
	Game.profile.embers = 500
	var dungeon: Dungeon = m.world
	dungeon.current = 2
	p.take_hit(99999, p.global_position + Vector3.ONE, {"red": true})
	await frames(330)
	ok(m.level == 0 and Game.profile.embers == 0 and Game.profile.lost.get("amount", 0) == 500 and p.hp == Game.stats.hp, "death returns to hub, Embers left behind")
	m._load_world(1)
	dungeon = m.world
	var it: Array = dungeon.interactables.filter(func(i: Dictionary) -> bool: return i.label.begins_with("Reclaim"))
	ok(it.size() == 1 and dungeon.room_at(it[0].pos) == 2, "lost Embers wait in the same room")
	it[0].fn.call()
	ok(Game.profile.embers == 500 and Game.profile.lost.is_empty(), "Embers reclaimed")
	# Climbing: the hero starts above the stairs just taken, with their stairwell behind; the stairs on go up behind a wall with nothing in their way
	for sd in 60:
		var d := Dungeon.new()
		add_child(d)
		d.build(1 + sd % 11 * 3, sd)
		var way: Transform3D = d.stairs.back
		var start: Vector3 = way * m.ARRIVE
		if d.flights.back != "down" or d.room_at(start) != 0 or d.room_at(way * Vector3(0, 0, -7)) != 0 or d.tiles.has(d.tile_at(way * Vector3(0, 0, -9))) or not d.solid_ground(start) or d.solid_ground(way * Vector3(0, 0, -4)):
			ok(false, "seed %d: a stairwell in the first room, the hero before it" % sd)
		var on: Transform3D = d.stairs.on
		var free := true
		for x: float in [-1.9, 1.9]: for z: float in [-1.0, -4.0, -7.6]: free = free and not d.tiles.has(d.tile_at(on * Vector3(x, 0, z)))
		if d.flights.on != "up" or not free or d.room_at(on * Vector3(0, 0, 1)) != d.layout.exit: ok(false, "seed %d: the stairs up have room behind the wall" % sd)
		d.free()
	m._load_world(0)
	for n in [1, 2]:
		if n == 2:
			m.world.cleared_exit = true
			m.world._open_way_on()
		p.teleport(m.world.stairs.on * Vector3(0, 0, 0.8), 0.0)
		ok(m.world.nearest_interactable(p.global_position).get("label", "") == "Climb", "stairs offer the climb to floor %d" % n)
		m.go(n)
		while m._busy: await frames(1)
		dungeon = m.world
		var at: Vector3 = (dungeon.stairs.back as Transform3D).affine_inverse() * p.global_position
		ok(m.level == n and p.control and dungeon.room_at(p.global_position) == 0 and absf(at.y) < 0.2, "the hero stands ready in the first room of floor %d" % n)
		ok(absf(at.x) < 0.1 and at.z > 2.5 and p.model.global_basis.z.dot(dungeon.stairs.back.basis.z) > 0.99, "the stairwell is right behind the hero")
	p.global_position.y = -0.8
	await frames(2)
	ok(p.global_position.y > -0.06, "a hero driven into the floor comes back up")
	# On foot up the stairs on, and down the ones back home
	dungeon.cleared_exit = true
	dungeon._open_way_on()
	var up: Transform3D = dungeon.stairs.on
	p.teleport(up * Vector3(0, 0, 2.0), 0.0)
	p.control = false
	await m._stroll(up * Vector3(0, 0, -6.4), 4.0)
	ok(p.global_position.y > 2.3, "the stairs on can be climbed (%.1fm)" % p.global_position.y)
	var back: Transform3D = dungeon.stairs.back
	p.teleport(back * Vector3(0, 0, 2.0), 0.0)
	await m._stroll(back * Vector3(0, 0, -8.0), 4.0)
	ok(p.global_position.y < -1.6, "the stairs back lead down (%.1fm)" % p.global_position.y)
	p.control = true
	p.teleport(back * Vector3(0.6, 0, 1.0), 0.0)
	ok(dungeon.nearest_interactable(p.global_position).get("label", "") == "Descend", "they offer the way back")
	m.go(0)
	while m._busy: await frames(1)
	ok(m.level == 0 and p.control and p.global_position.y > -0.2, "going down them brings the hero home")
	# Disk save, in a file of its own so the player's save is never touched
	Game.save_path = "user://mechanics_test_save.json"
	clear_save()
	Game.save_enabled = true
	Game.profile.level = 9
	Game.save_game()
	Game.profile = Game.new_profile()
	Game.load_game()
	ok(Game.profile.level == 9 and Game.profile.embers == 500, "save survives restart")
	FileAccess.open(Game.save_path, FileAccess.WRITE).store_string("{broken")
	Game.profile = Game.new_profile()
	Game.load_game()
	ok(Game.profile.level == 1 and FileAccess.file_exists(Game.save_path + ".bad"), "corrupt save is backed up, not fatal")
	Game.save_enabled = false
	clear_save()
	print("MECHANICS %s" % ("PASS" if fails == 0 else "%d FAILED" % fails))
	get_tree().quit(1 if fails else 0)

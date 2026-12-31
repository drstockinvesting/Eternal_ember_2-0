extends Node
## The bosses, one by one.
## godot --headless --fixed-fps 60 res://tests/bosses.tscn                          checks: schedule and every trick
## godot --headless --fixed-fps 60 res://tests/bosses.tscn -- fight <seed> <skill> <floor>...    a bot fights only the boss of those floors
## godot res://tests/bosses.tscn -- look <folder> [boss]...                          pictures: portrait, and each attack about to land (RUIN=1 second visit)
var fails := 0
var checks := 0


func ok(c: bool, what: String) -> void:
	checks += 1
	print("ok    " if c else "FAIL  ", what)
	if not c: fails += 1


func frames(n: int) -> void:
	for i in n: await get_tree().physics_frame


func _ready() -> void:
	Game.save_enabled = false
	Game.profile = Game.new_profile()
	Game.profile.tutorial = 99
	Game.profile.ended = true
	Game.recompute()
	var a := OS.get_cmdline_user_args()
	seed(int(a[1]) if a.size() > 1 and a[0] == "fight" else 7)
	add_child(load("res://scenes/main.tscn").instantiate())
	if a.size() > 0 and a[0] == "fight": fight.call_deferred(int(a[1]), float(a[2]), a.slice(3))
	elif a.size() > 0 and a[0] == "look": look.call_deferred(a[1], a.slice(2))
	else: check.call_deferred()


## Loads a floor and puts the hero into its boss room.
func enter(n: int) -> Dungeon:
	var m: Node = Game.main
	m._load_world(n)
	m._fade.color.a = 0.0
	var d: Dungeon = m.world
	var r := d.rooms[d.layout.exit]
	Game.player.restore()
	var side: Vector3 = (d.stairs.on as Transform3D).basis.z
	Game.player.teleport(d.center(r) + side * 7.0, atan2(-side.x, -side.z))
	Game.camera.snap(Game.player.global_position, atan2(side.x, side.z))
	return d


func the_boss() -> Boss:
	for f in Game.hud.bosses:
		if is_instance_valid(f): return f
	return null


## Floor 100's boss room is the broken room at the top of the great tower.
func top() -> void:
	for sd in 6:
		Game.profile.seeds = {}
		seed(900 + sd)
		Game.rng.seed = 900 + sd
		var d := enter(100)
		d.set_physics_process(false)
		var r := d.rooms[d.layout.exit]
		var c := d.center(r)
		await frames(8)
		ok(d.top != null and d.theme.id == "heart" and d.top.inside, "the last boss waits at the top of the tower (%d)" % sd)
		ok(Game.main.world._env.background_mode == Environment.BG_SKY and Game.camera.cam.far > 500.0, "under the open sky")
		ok(d.walkable(c) and d.walkable(c + Vector3(17, 0, 0)) and not d.walkable(c + Vector3(15, 0, 15)) and not d._free(c + Vector3(15, 0, 15)), "eight sides: its corners are not there")
		ok(d.floor_at(r.rect.position) == "" and d.underfoot(c) == "stone", "stone underfoot")
		for l: int in r.links:                  # every way in is open, and the way down
			var to: Vector3 = d.center(d.rooms[l]) - c
			var ax := Vector3(signf(to.x), 0, 0) if absf(to.x) > absf(to.z) else Vector3(0, 0, signf(to.z))
			var lane := Vector3(-2, 0, 0) if ax.x == 0.0 else Vector3(0, 0, -2)
			var free := true
			for k in 14: free = free and d._free(c + lane + ax * (14.0 + k * 0.6))
			ok(free, "the way in is clear")
		var far := d.chunk_of(d.rooms[0].center)
		ok(not d._chunks[far].visible or far == d.chunk_of(r.center), "the halls below are out of sight")
		for i in 8:                              # the hero cannot leave it, whichever way they run
			var way := Vector3(sin(i * TAU / 8.0 + 0.2), 0, cos(i * TAU / 8.0 + 0.2))
			var q := PhysicsRayQueryParameters3D.create(c + Vector3(1, 1, 1), c + Vector3(1, 1, 1) + way * 40.0, 1)
			var hit := d.get_world_3d().direct_space_state.intersect_ray(q)
			var door: bool = r.links.any(func(l: int) -> bool: return (d.center(d.rooms[l]) - c).normalized().dot(way) > 0.8)
			ok(not hit.is_empty() or door, "something stops them at %d degrees" % (i * 45))
		d.set_physics_process(true)
		await frames(40)
		ok(the_boss() != null and the_boss().kind == "shatterer", "and it is the Shatterer")
		for i in 40:
			var l: Dictionary = the_boss()._lane_from(c, i * TAU / 40.0, 60.0)
			if not d.walkable(c + Vector3(sin(l.yaw), 0, cos(l.yaw)) * (l.len - 0.8)): ok(false, "its attacks end where the room does")
	Game.main._load_world(99)
	await frames(4)
	ok((Game.main.world as Dungeon).top == null and Game.camera.cam.far == 90.0, "no other floor is like it")


# --- bot fights --------------------------------------------------------------------------
func fight(sd: int, skill: float, floors: Array) -> void:
	Game.main.start_game()
	for w: String in floors:
		var n := int(w)
		seed(sd * 1000 + n)
		Game.rng.seed = sd * 1000 + n
		Game.profile = Game.new_profile()
		Game.profile.seed = sd
		Game.profile.tutorial = 99
		Game.profile.ended = true
		Game.profile.settings.quality = 0
		Game.recompute()
		Arrive.at(n)
		Game.player.refresh_gear()
		var bot := TestBot.new()
		bot.skill = skill
		var d := enter(n)
		add_child(bot)
		Game.metrics.clear()
		var t := 0.0
		while not d.cleared_exit and Game.player.state != Player.S.DEAD and t < 240.0:
			await get_tree().physics_frame
			t += get_physics_process_delta_time()
		var left := 0.0
		for f in Game.foes:
			if f.boss: left += f.hp / f.max_hp
		print("floor %d %s seed %d %s in %ds, health left %d%%, hurt for %d%%, flasks left %d, boss %d%% %s" % [n, d._plan(d.rooms[d.layout.exit])[0][0].kind, sd,
			"won" if d.cleared_exit else ("LOST" if t < 240.0 else "STUCK"), t, 100 * maxf(Game.player.hp, 0) / Game.stats.hp, 100 * Game.metrics.get("dmg", 0.0) / Game.stats.hp, Game.player.flasks, 100 * left, ""])
		bot.free()
		await frames(5)
		if Game.player.state == Player.S.DEAD: await frames(280)       # let the death run its course
	get_tree().quit()


# --- pictures ----------------------------------------------------------------------------
func shot(path: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_jpg(path, 0.9)
	print("%s draws %d prims %d" % [path.get_file(), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)])


func look(folder: String, which: Array) -> void:
	Game.main.start_game()
	Game.apply_settings()
	Game.player.god = true
	if which.is_empty(): which = Bosses.ALL.keys().filter(func(k: String) -> bool: return k != "shades2")
	for id: String in which:
		var d := enter(Bosses.first_floor(id, OS.has_environment("RUIN")))
		await get_tree().create_timer(3.2).timeout
		var b := the_boss()
		for f in Game.foes: f._cd = 1e9
		var cam := Camera3D.new()
		d.add_child(cam)
		cam.fov = 42
		b._face = 0.0
		b.model.rotation.y = 0.0
		var h: float = b.model.scale.x
		cam.global_position = b.global_position + Vector3(0.5, 1.5 * h, 3.6 * h)
		cam.look_at(b.global_position + Vector3(0, 1.15 * h, 0))
		cam.make_current()
		var lamp := OmniLight3D.new()
		lamp.omni_range = 14.0
		lamp.light_energy = 2.2
		cam.add_child(lamp)
		Game.player.visible = false
		b.set_physics_process(false)
		b.model.loop("2H_Melee_Idle")
		await get_tree().create_timer(0.4).timeout
		await shot("%s/%s_0.jpg" % [folder, id])
		b.set_physics_process(true)
		cam.queue_free()
		Game.player.visible = true
		Game.camera.cam.make_current()
		for f: Boss in Game.hud.bosses.duplicate():
			f.phase = 2
			for a: Dictionary in f.data.attacks:
				if a.get("chained", false) and a.get("kind", "melee") not in ["leap", "lanes", "dash"]: continue
				var side: Vector3 = (d.stairs.on as Transform3D).basis.z
				Game.player.teleport(d.center(d.rooms[d.layout.exit]) + side * 5.0, atan2(-side.x, -side.z))
				Game.camera.snap(Game.player.global_position, atan2(side.x, side.z))
				f.global_position = d.center(d.rooms[d.layout.exit]) - side * 2.0
				f._face = f._yaw_to(Game.player.global_position)
				f._begin(Foes.attack(a))
				f._atk.next = ""
				var wind: float = f._atk.wind_r
				await get_tree().create_timer(wind * 0.8).timeout
				await shot("%s/%s_%s.jpg" % [folder, f.kind, a.id])
				var after: float = {"waves": 2.4, "hide": 2.3, "dark": 1.8, "blooms": 2.5, "breath": 0.7, "march": 0.6, "cage": 0.5, "closing": 0.5, "rings": 0.9}.get(a.get("kind", "melee"), 0.26)
				await get_tree().create_timer(wind * 0.2 + after).timeout
				if a.get("kind", "") in ["waves", "hide", "dark", "blooms", "breath", "march", "cage", "closing", "lanes", "dash", "hook"]: await shot("%s/%s_%s2.jpg" % [folder, f.kind, a.id])
				if f.mode == "hide": f._come_out(false)
				if f.mode == "dark": f._lights_on(false)
				f._clear_parts()
				for i in range(f.waves.size() - 1, -1, -1): f._drop_wave(i)
				f._zones.clear()
				Game.fx.clear()
				f._goto(Foe.S.CHASE)
				f._cd = 1e9
				await get_tree().create_timer(0.4).timeout
	get_tree().quit()


# --- checks ------------------------------------------------------------------------------
func check() -> void:
	_schedule()
	Game.main.start_game()
	await _tricks()
	await top()
	print("%d checks, %d failures" % [checks, fails])
	get_tree().quit(1 if fails else 0)


func _schedule() -> void:
	var met := {}
	var seen := {}
	for n in range(1, 101):
		var due := n in [3, 6, 10] or (n > 10 and n % 10 in [0, 4, 7])
		var id := Bosses.at(n)
		if (id != "") != due: ok(false, "floor %d: %s" % [n, "a boss" if due else "guardians"])
		if id == "": continue
		if n >= 30 and n <= 80 and n % 10 == 0: ok(not seen.has(id), "floor %d ends its region with a new boss" % n)
		elif n > 10 and n < 100: ok(seen.has(id), "floor %d is a rematch" % n)
		if id == Bosses.at(n - 3) or id == Bosses.at(n - 4): ok(false, "floor %d: the same boss twice in a row" % n)
		seen[id] = true
		met[id] = met.get(id, 0) + 1
	ok(met.size() == 10 and met.shatterer == 1, "ten bosses up to floor 100, the Shatterer on the last alone")
	for id: String in met: if id != "shatterer": ok(met[id] in [3, 4], "%s is met %d times" % [id, met[id]])
	ok(Bosses.at(90) == "knight" and Bosses.at(10) == "knight", "Malgrave ends the first region and comes back to end the Storm Stair")
	ok(Bosses.at(98) == "" and Bosses.at(99) == "" and Bosses.at(100) == "shatterer", "guardians on 99, the Shatterer on 100")
	ok(Bosses.at(103) == "butcher" and Bosses.at(190) == "knight" and Bosses.at(193) == "butcher", "past 100 they go round again")
	for n in range(1, 400): if Bosses.at(n) == "shatterer" and n != 100: ok(false, "only one Shatterer")
	for id: String in Bosses.ALL:
		for a: Dictionary in Bosses.ALL[id].attacks:
			if a.has("next"): ok(not Bosses.attack(id, a.next).is_empty(), "%s: %s leads to %s" % [id, a.id, a.next])
	ok(DungeonGen.generate(5, 99).rooms.any(func(r: Dictionary) -> bool: return r.type == "guardian"), "floor 99 has a guardian room")


## Boss awake, hero in front, nothing decided by chance. where = a floor, or the boss itself.
func face_off(where: Variant, phase := 0) -> Boss:
	var d := enter(where if where is int else Bosses.first_floor(where))
	while the_boss() == null or not d._spawn_q.is_empty(): await get_tree().physics_frame
	var b := the_boss()
	Game.player.god = false
	Game.stats.hp = 1e7            # outlives whatever is tried on them
	Game.player.hp = 1e7
	for f: Boss in Game.hud.bosses:
		f._goto(Foe.S.CHASE)
		f._cd = 1e9
		f.phase = phase
	var c := d.center(d.rooms[d.layout.exit])
	Game.player.teleport(c + Vector3(0, 0, 6), PI)
	b.global_position = c
	await frames(2)
	return b


func use(b: Boss, id: String) -> void:
	b._again.clear()
	b._begin(Bosses.attack(b.kind, id))


func _tricks() -> void:
	var p := Game.player
	# The Abbess in the ice
	var b := await face_off("abbess", 1)
	use(b, "pillars")
	await frames(80)
	ok(b.mode == "hide" and b.parts.size() == 4 and b not in Game.foes and not b.model.visible, "Eirwen hides, four pillars stand")
	ok(b.take_hit(1e6, false, {}) == 0.0, "nothing reaches her in there")
	var sham: BossPart = b.parts.filter(func(f: BossPart) -> bool: return not f.real)[0]
	for i in 3: sham.take_hit(1.0, false, {})
	ok(b.mode == "hide" and b.parts.size() == 3 and not b._zones.is_empty(), "an empty pillar bursts and she stays hidden")
	var den: BossPart = b.parts.filter(func(f: BossPart) -> bool: return f.real)[0]
	for i in 3: den.take_hit(1.0, false, {})
	ok(b.mode == "" and b.state == Foe.S.STUN and b in Game.foes and b.model.visible and b.parts.is_empty(), "hers does, and she is stunned")
	var d := Game.main.world as Dungeon
	await frames(10)
	ok(not d.cleared_exit, "the room is not taken for won meanwhile")
	use(b, "pillars")
	p.god = true
	await frames(int(60 * (Boss.HIDE_TIME + 1.5)))
	ok(b.mode == "" and b.state != Foe.S.STUN and b.alive, "left alone she comes out by herself")
	# Breath
	b = await face_off("abbess")
	use(b, "breath")
	await frames(90)
	ok(p.hp < Game.stats.hp, "frost breath hurts in front of her")
	# Orrin
	b = await face_off("drowned")
	use(b, "anchor")
	await frames(85)
	ok(p.hp < Game.stats.hp and p.global_position.distance_to(b.global_position) < 4.0, "the anchor drags the hero in (%.1f m)" % p.global_position.distance_to(b.global_position))
	b = await face_off("drowned")
	use(b, "anchor")
	await frames(20)
	p.teleport(p.global_position + Vector3(4, 0, 0), PI)
	await frames(70)
	ok(p.hp == Game.stats.hp and p.global_position.distance_to(b.global_position) > 5.0, "beside its path it misses")
	for how: String in ["stand", "dodge", "jump"]:
		b = await face_off("drowned")
		b._send_waves(1, 10.0)
		var w := b.waves[0]
		while not b.waves.is_empty():
			await get_tree().physics_frame
			if w.t < 1.0 or b.waves.is_empty(): continue
			var a: Rect2 = w.area
			var at: float = a.end[w.axis] - (w.t - 1.0) * Boss.WAVE_SPEED if w.back else a.position[w.axis] + (w.t - 1.0) * Boss.WAVE_SPEED
			var gap := absf(p.global_position[0 if w.axis == 0 else 2] - at)
			if gap < 2.4 and gap > 2.0 and how != "stand" and p.state == Player.S.MOVE and p.is_on_floor(): p.buffer(how)
		ok((p.hp == Game.stats.hp) == (how == "jump"), "wave: %s %s" % [how, "clears it" if how == "jump" else "does not help"])
	# The Archivist
	b = await face_off("archivist", 1)
	p.god = true
	use(b, "lights_out")
	await frames(75)
	d = Game.main.world
	ok(b.mode == "dark" and b.parts.size() == 4 and d.blackout, "the lights go out, four copies walk")
	ok(b.flame != null and b.parts.all(func(f: BossPart) -> bool: return f.model.hand_l.find_children("*", "OmniLight3D", true, false).is_empty()), "only the real one's candle burns")
	b.parts[0].take_hit(1.0, false, {})
	ok(b.mode == "dark" and b.parts.size() == 3, "a copy bursts at one blow")
	b.take_hit(5.0, false, {})
	ok(b.mode == "" and not d.blackout and b.parts.is_empty() and b.state == Foe.S.STUN, "struck, he lights them again")
	use(b, "lights_out")
	await frames(75)
	b._hurt(1e12)
	ok(not d.blackout and not b.alive, "and they come back if he dies in the dark")
	await frames(20)
	ok(d.cleared_exit, "floor cleared")
	# The Shades
	b = await face_off("shades")
	ok(Game.hud.bosses.size() == 2, "two Shades")
	var o := b.partner()
	b._begin(Bosses.attack(b.kind, "flurry"))
	ok(not o._token(false), "they take turns")
	d = Game.main.world
	b._hurt(1e12)
	await frames(5)
	ok(o.alive and o.phase == 2 and not d.cleared_exit, "one falls, the other rages")
	o._hurt(1e12)
	await frames(5)
	ok(d.cleared_exit, "both down, floor cleared")
	# Mother Thorn
	b = await face_off("thorn")
	p.god = true
	b.hp = b.max_hp * 0.8
	use(b, "blooms")
	await frames(90)
	ok(b.parts.size() == 3, "three blooms")
	b.parts[0].take_hit(1.0, false, {"heavy": true})
	b.parts[0].take_hit(1.0, false, {})
	ok(b.parts.size() == 2, "a heavy blow and a light one cut a bloom")
	await frames(int(60 * Boss.BLOOM_TIME))
	ok(absf(b.hp / b.max_hp - 0.8 - 2 * Boss.BLOOM_HEAL) < 0.002 and b.parts.is_empty(), "the other two heal her")
	b = await face_off("thorn")
	use(b, "roots")
	await frames(80)
	ok(p.hp < Game.stats.hp, "roots strike along their lines")
	# Aurelian
	b = await face_off("king")
	p.god = true
	for i in 3: b.parried()
	ok(b.state == Foe.S.STUN and b.poise <= 0.0, "three perfect guards break the king's stance")
	b = await face_off("king")
	p.god = true
	use(b, "stance")
	await frames(20)
	var hp0 := b.hp
	b.take_hit(100.0, false, {})
	ok(b._atk.id == "answer" and hp0 - b.hp < 30.0, "striking his raised guard is answered")
	# Phases
	for n: int in [30, 64, 100]:
		b = await face_off(n)
		p.god = true
		var seen := 0
		for share: float in [0.45, 0.2]:
			b.hp = b.max_hp * share
			await frames(100)
			b._cd = 1e9
			b._goto(Foe.S.CHASE)
			b.mode = ""
			b._clear_parts()
			seen = b.phase
		ok(seen == (1 if n == 30 else 2), "floor %d: %d phases" % [n, seen + 1])
	# The ending, once
	Game.profile.ended = false
	b = await face_off(100)
	b._hurt(1e12)
	await get_tree().create_timer(6.0).timeout
	var told := Game.hud.get_parent().find_children("*", "Ending", false, false)
	ok(told.size() == 1 and get_tree().paused and Game.profile.ended, "the ending is told when the Shatterer falls")
	for i in 2:
		var tap := InputEventKey.new()
		tap.keycode = KEY_SPACE
		tap.pressed = true
		Input.parse_input_event(tap)
		await get_tree().create_timer(1.0).timeout
	await get_tree().create_timer(1.0).timeout
	ok(not get_tree().paused and not Game.main._busy and (Game.main.world as Dungeon)._way_on > 0, "two presses later the way down stands open")
	b = await face_off(100)
	b._hurt(1e12)
	await get_tree().create_timer(4.5).timeout
	ok(not get_tree().paused, "it is told once")
	# Second visits have an attack more
	for id: String in Bosses.ALL: ok(Bosses.ALL[id].attacks.any(func(a: Dictionary) -> bool: return a.get("phase", 0) == 2), "%s has something for its last phase" % id)

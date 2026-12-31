extends Node
## The nine places of rest: every one can be crossed from stair to stair, its people are met once, one wakes there after falling above it, and the menus lead there and back.
## godot --headless res://tests/refuges.tscn
## godot res://tests/refuges.tscn -- <folder> [<floor>...]        instead takes pictures of them (needs a window)

var fails := 0
var m: Node


func ok(yes: bool, what: String) -> void:
	if yes: return
	fails += 1
	print("FAIL ", what)


func _ready() -> void:
	Game.save_enabled = false
	Game.profile = Game.new_profile()
	Game.profile.seed = 4
	Game.profile.tutorial = 99
	Game.profile.story = Story.DONE
	Game.profile.max_floor = 100
	if OS.has_environment("Q"): Game.profile.settings.quality = int(OS.get_environment("Q"))
	Game.recompute()
	if OS.get_cmdline_user_args().size() > 0: _deaf()
	add_child(load("res://scenes/main.tscn").instantiate())
	m = Game.main
	(pictures if OS.get_cmdline_user_args().size() > 0 else run).call_deferred()


## Pictures are taken in a window: no key or mouse of whoever is at the computer may reach the game.
func _deaf() -> void:
	get_window().unfocusable = true
	get_window().mouse_passthrough = true
	get_viewport().set_disable_input(true)
	for a in InputMap.get_actions(): InputMap.action_erase_events(a)


func shot(path: String) -> void:
	await get_tree().create_timer(0.5).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_jpg(path, 0.9)
	print("%s draws %d prims %d" % [path.get_file(), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)])


## Three of each: as one arrives, the first meeting, and all of it from above and to the side.
func pictures() -> void:
	var a := OS.get_cmdline_user_args()
	m.start_game()
	m._fade.color.a = 0.0
	Game.apply_settings()
	for n: int in (Array(a.slice(1)) if a.size() > 1 else Refuges.ALL.keys()).map(func(w: Variant) -> int: return int(w)):
		Game.profile.refuges = {}
		m._load_world(n)
		var r: Refuge = m.world
		r.met = true
		Game.hud.visible = false
		var back: Transform3D = r.stairs.back * Transform3D(Basis.IDENTITY, m.ARRIVE)
		Game.player.teleport(back.origin, PI)
		Game.camera.snap(back.origin, 0.0)
		await shot("%s/r%d_a.jpg" % [a[0], n])
		Game.player.teleport(r.spawn, PI)
		Game.camera.snap(r.spawn, 0.6)
		await shot("%s/r%d_b.jpg" % [a[0], n])
		Game.player.teleport(r.meet + Vector3(0, 0, minf(r.meet_r, 3.2)), PI)
		r.met = false
		r._age = 5.0
		await get_tree().create_timer(1.6).timeout
		await shot("%s/r%d_c.jpg" % [a[0], n])
		if not r.glance.is_empty():
			while r._talk.at < int(r.glance.keys()[0]): r._talk.tap()
			await get_tree().create_timer(2.5).timeout
			await shot("%s/r%d_d.jpg" % [a[0], n])
		if r._talk: r._talk.queue_free()
		r.busy = false
		Game.player.control = true
	get_tree().quit()


func frames(n: int) -> void:
	for i in n: await get_tree().physics_frame
	for i in 2: await get_tree().process_frame


func run() -> void:
	m.start_game()
	Game.player.god = true
	Engine.time_scale = 6.0
	Engine.physics_ticks_per_second = 360
	for n: int in Refuges.ALL: await visit(n)
	await falling()
	await menus()
	print("refuges: %s" % ("all fine" if fails == 0 else "%d FAILED" % fails))
	get_tree().quit(1 if fails else 0)


## Can a body as wide as the hero get from a to b on the floor of this place? Tiles of half a metre, tested against everything solid.
func reach(w: World, a: Vector3, b: Vector3) -> bool:
	const S := 0.5
	var space := w.get_world_3d().direct_space_state
	var q := PhysicsShapeQueryParameters3D.new()
	var c := CapsuleShape3D.new()
	c.radius = 0.42
	c.height = 1.6
	q.shape = c
	q.collision_mask = 1 | 16
	var at := func(p: Vector3) -> Vector2i: return Vector2i(roundi(p.x / S), roundi(p.z / S))
	var goal: Vector2i = at.call(b)
	var todo: Array[Vector2i] = [at.call(a)]
	var seen := {todo[0]: true}
	while not todo.is_empty():
		var t: Vector2i = todo.pop_back()
		if (t - goal).length() <= 1.5: return true
		for d: Vector2i in DungeonGen.DIRS:
			var u := t + d
			if seen.has(u) or not w.walkable(Vector3(u.x, 0, u.y) * S): continue
			seen[u] = true
			q.transform = Transform3D(Basis.IDENTITY, Vector3(u.x * S, 1.0, u.y * S))
			if space.intersect_shape(q, 1).is_empty(): todo.append(u)
	return false


func visit(n: int) -> void:
	var what := "floor %d, %s: " % [n, Refuges.title(n)]
	Game.profile.refuges = {}
	Game.profile.max_floor = n
	m.level = n - 1
	m._load_world(n)
	var r := m.world as Refuge
	ok(r != null, what + "is a refuge")
	if r == null: return
	await frames(3)
	ok(Game.profile.max_floor == n + 1, what + "arriving opens the next floor")
	var start: Vector3 = r.stairs.back * m.ARRIVE
	for to: Array in [["where one wakes", r.spawn], ["who is met there", r.meet + (start - r.meet).normalized() * minf(1.6, r.meet_r)], ["the stairs on", r.stairs.on * Vector3(0, 0, 1.6)]]: ok(reach(r, start, to[1]), what + "one can walk from the stairs to " + to[0])
	for i in r.interactables: ok(reach(r, start, i.pos + (start - i.pos).normalized() * (i.r - 0.3)) or i.label in ["Climb", "Descend"], what + "one can get to: " + i.label)
	ok(r.interactables.any(func(i: Dictionary) -> bool: return i.label == Refuges.ALL[n].rest), what + "has a fire to rest at")
	for p: ActorModel in r.people.values(): ok(r.walkable(p.position), what + "people stand on the floor")
	var sealed := n == Refuges.FIRST
	ok(r.interactables.any(func(i: Dictionary) -> bool: return i.label == "Climb") != sealed, what + ("barred at first" if sealed else "open at once"))
	if sealed: ok(not reach(r, start, r.stairs.on * Vector3(0, 0, -2.0)), what + "the bar holds")
	# met once
	Game.player.teleport(r.meet + (start - r.meet).normalized() * minf(1.6, r.meet_r), 0.0)
	r._age = 5.0
	await frames(4)
	ok(r.busy and r._talk != null, what + "somebody speaks as one comes near")
	if not r.busy: return
	ok(not Game.player.control and not Game.hud.visible, what + "the hero listens")
	for i in 80:
		if not is_instance_valid(r._talk): break
		r._talk.tap()
		await frames(2)
	await frames(12)
	ok(r.met and not r.busy and Game.player.control and Game.hud.visible, what + "and is let go afterwards")
	ok(Game.profile.refuges.has(r.info.id), what + "is remembered")
	ok(r.interactables.any(func(i: Dictionary) -> bool: return i.label == "Climb"), what + "the way on is open")
	await frames(700 if sealed else 10)
	ok(reach(r, start, r.stairs.on * Vector3(0, 0, 0.8)), what + "nothing stands before the stairs on")
	ok(not r.busy, what + "is not told twice")
	for i in r.interactables:
		if i.label.begins_with("Talk") or i.label.begins_with("Look"):
			i.fn.call()
			ok(not Game.hud._said.is_empty(), what + i.label + " gets an answer")
			Game.hud.hush()
	# left in the middle of it
	Game.profile.refuges = {}
	m._load_world(n)
	r = m.world
	await frames(3)
	Game.player.teleport(r.meet + (start - r.meet).normalized() * minf(1.6, r.meet_r), 0.0)
	r._age = 5.0
	await frames(4)
	var t := r._talk
	m._load_world(0)
	await frames(3)
	ok(not is_instance_valid(t) and Game.hud.visible and not Game.profile.refuges.has(Refuges.ALL[n].id), what + "can be left in mid-sentence")
	Game.player.control = true


func falling() -> void:
	for e: Array in [[1, 0], [10, 0], [12, 11], [20, 11], [22, 21], [60, 51], [90, 81], [100, 91], [123, 91]]:
		ok(Refuges.below(e[0]) == e[1], "who falls on floor %d wakes on %d, not %d" % [e[0], e[1], Refuges.below(e[0])])
	Game.profile.max_floor = 26
	m._load_world(25)
	await frames(3)
	m._on_death()
	for i in 6000:
		if m.level != 25: break
		await get_tree().physics_frame
	ok(m.level == 21 and m.world is Refuge, "falling on floor 25 one wakes in the Warm Room, not on %d" % m.level)
	ok(Game.player.global_position.distance_to((m.world as Refuge).spawn) < 1.5, "beside its fire")


func menus() -> void:
	for n: int in Refuges.ALL: Game.profile.refuges[Refuges.ALL[n].id] = 1
	Game.profile.max_floor = 57
	var labels := func() -> Array: return m.menus.find_children("*", "Button", true, false).filter(func(b: Button) -> bool: return not b.is_queued_for_deletion()).map(func(b: Button) -> String: return b.text if b.text != "" else b.accessibility_name)
	var press := func(what: String) -> void:
		for b: Button in m.menus.find_children("*", "Button", true, false):
			if not b.is_queued_for_deletion() and (b.text.begins_with(what) or b.accessibility_name.begins_with(what)):
				b.pressed.emit()
				return
		ok(false, "there is no button '%s' in %s" % [what, labels.call()])
	var wait := func() -> void:
		for i in 9000:
			await get_tree().physics_frame
			if not m._busy: break
	m._load_world(0)
	await frames(3)
	m.open_menu("gate")
	await get_tree().process_frame
	ok(m.menus._gate_floor == 57, "the gate starts at the highest floor")
	for to in [51, 41]:
		press.call("Previous refuge")
		await get_tree().process_frame
		ok(m.menus._gate_floor == to, "one step from refuge to refuge: %d, not %d" % [to, m.menus._gate_floor])
	press.call("Next refuge")
	await get_tree().process_frame
	ok(m.menus._gate_floor == 51, "and back up")
	press.call("Climb")
	await wait.call()
	ok(m.level == 51 and m.world is Refuge, "the gate leads to the chapel, not to %d" % m.level)
	m.open_menu("hearth")
	await get_tree().process_frame
	ok(not labels.call().any(func(t: String) -> bool: return t.begins_with("Skills")), "nobody teaches skills there")
	m.close_menu()
	m.open_menu("gate")
	await get_tree().process_frame
	ok(m.menus._gate_floor == 57, "its stairs go up to the highest floor")
	m.menus._gate_floor = 1
	m.menus.refresh()
	await get_tree().process_frame
	ok(m.menus._gate_floor == 52, "and never below it")
	press.call("Climb")
	await wait.call()
	ok(m.level == 52, "on to floor 52")
	m.open_menu("leave")
	await get_tree().process_frame
	ok(labels.call().any(func(t: String) -> bool: return "chapel" in t.to_lower()) and labels.call().any(func(t: String) -> bool: return "Hearth" in t), "from floor 52 one may go back to the chapel or the Hearth: %s" % [labels.call()])
	m.close_menu()
	m.go(51)
	await wait.call()
	var r := m.world as Refuge
	ok(r != null and Game.player.global_position.distance_to(r.stairs.on * Vector3(0, 0, 4.6)) < 2.5, "and comes down by the stairs there")
	m.go(0)
	await wait.call()
	ok(m.level == 0, "home again")

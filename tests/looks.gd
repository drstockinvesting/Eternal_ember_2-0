extends Node
## Pictures of what a floor looks like, one play view and one wide view each. Needs a window.
## godot res://tests/looks.tscn -- <folder> <floor>...        (Q=0 low quality, ROOM=boss|start|combat|guardian picks the room; the way down stands open in the last two,
## HAZARD=fire and so on shows a room with that hazard; otherwise a room without any,
## DANGER=1 adds foes and the marks of their attacks, to see that both stand out;
## FLASH=1 waits for lightning, on the Storm Stair;
## CLOSE=1 shows the landmark and the breakables from nearby instead)


func _ready() -> void:
	Game.save_enabled = false
	Game.profile = Game.new_profile()
	Game.profile.seed = 4          # the same rooms every time, so that pictures can be compared
	Game.profile.tutorial = 99
	if OS.has_environment("Q"): Game.profile.settings.quality = int(OS.get_environment("Q"))
	Game.recompute()
	_deaf()
	add_child(load("res://scenes/main.tscn").instantiate())
	run.call_deferred()


## Pictures are taken in a window: no key or mouse of whoever is at the computer may reach the game.
func _deaf() -> void:
	get_window().unfocusable = true
	get_window().mouse_passthrough = true
	get_viewport().set_disable_input(true)
	for a in InputMap.get_actions(): InputMap.action_erase_events(a)


func shot(path: String) -> void:
	if OS.has_environment("FLASH"):          # lightning, on the Storm Stair
		await get_tree().create_timer(0.5).timeout
		for c in Game.main.world.get_children(): if c is Storm: c._flash = 1.0
		await get_tree().create_timer(0.1).timeout
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_jpg(path, 0.9)
		return
	await get_tree().create_timer(0.6).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_jpg(path, 0.9)
	print("%s draws %d prims %d" % [path.get_file(), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)])


func close(d: Dungeon, path: String) -> void:
	if d.landmarks.is_empty(): return
	var p := d.landmarks[0]
	var side := (d.center(d.rooms[d.room_at(p + Vector3(1, 0, 1))]) - p).normalized()
	Game.player.teleport(p + side * 14.0, 0.0)
	var ids: Array = d.theme.breakables
	for i in ids.size():
		var n := Art.node(ids[i], "prop", d.theme.tint)
		d.add_child(n)
		n.position = p + side * 3.4 + side.cross(Vector3.UP) * (i - (ids.size() - 1) * 0.5) * 2.0
	var l := OmniLight3D.new()
	l.omni_range = 11.0
	l.light_energy = 1.7
	l.light_color = Color(1.0, 0.8, 0.6)
	d.add_child(l)
	l.position = p + side * 5.0 + Vector3.UP * 4.0
	var cam := Camera3D.new()
	d.add_child(cam)
	cam.fov = 50
	cam.position = p + side * 10.0 + Vector3.UP * 4.2
	cam.look_at(p + Vector3.UP * 1.7)
	cam.make_current()
	await shot(path)
	Game.camera.cam.make_current()


func run() -> void:
	var a := OS.get_cmdline_user_args()
	if OS.has_environment("HAZARD"): Hazards.only = OS.get_environment("HAZARD")
	var m: Node = Game.main
	m.start_game()
	m._fade.color.a = 0.0
	Game.apply_settings()
	Game.player.god = true
	Game.hud.visible = false
	for w in a.slice(1):
		m._load_world(int(w))
		var d: Dungeon = m.world
		d.set_physics_process(false)
		var want := OS.get_environment("ROOM") if OS.has_environment("ROOM") else "combat"
		var best: Dictionary = d.rooms[0]
		for r in d.rooms:
			if d.hazard_in(r.id).is_empty() == OS.has_environment("HAZARD"): continue
			if r.type == want and (best.type != want or r.rect.get_area() > best.rect.get_area()): best = r
		if OS.has_environment("CLOSE"):
			await close(d, "%s/f%03d_close.jpg" % [a[0], int(w)])
			continue
		var c := d.center(best)
		var size := Vector2(best.rect.size) * World.T
		var at := c + Vector3(-size.x * 0.06, 0, size.y * 0.2)
		Game.player.teleport(at, PI)
		Game.camera.snap(at, 0.0)
		if best.type in ["boss", "guardian"]: d.open_stairs("on")
		if OS.has_environment("DANGER"):
			for k in 5:
				var o := Vector3(sin(k * 1.25 - 2.5), 0, cos(k * 1.25 - 2.5)) * (4.0 + k)
				Game.fx.telegraph(at + o, 2.2 + 0.4 * (k % 3), 1.5)
			for k in 4:
				var f := Foe.create(["minion", "warrior", "rogue", "mage"][k], int(w), [] as Array[String])
				f.position = at + Vector3(-5.0 + k * 3.2, 0, -5.5 + (k % 2) * 2.0)
				d.add_child(f)
				f.set_physics_process(false)
		await shot("%s/f%03d_play.jpg" % [a[0], int(w)])
		var cam := Camera3D.new()
		d.add_child(cam)
		cam.fov = 62
		cam.position = c + Vector3(size.x * 0.36, 5.4, size.y * 0.42)
		cam.look_at(c + Vector3(-size.x * 0.22, 0.4, -size.y * 0.3))
		cam.make_current()
		await shot("%s/f%03d_wide.jpg" % [a[0], int(w)])
		Game.camera.cam.make_current()
	get_tree().quit()

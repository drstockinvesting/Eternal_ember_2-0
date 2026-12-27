extends Node
## Title screen pictures: godot res://tests/title.tscn -- <out_dir>
var out := "/tmp"
func shot(n: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [out, n])
	print("shot ", n)
func at(t: float) -> void:
	var s: DoorTitle = Game.main.menus._door
	s._t = t
	await get_tree().process_frame
	await get_tree().process_frame
func click(p: Vector2) -> void:
	for d in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = d
		e.position = p
		e.global_position = p
		get_viewport().push_input(e, true)
		await get_tree().process_frame
func center(n: String) -> Vector2:
	for e in Game.main.menus._door._items: if e.text == n: return e.get_global_rect().get_center()
	push_error("no entry " + n); return Vector2.ZERO
func check(ok: bool, what: String) -> void: print("PASS " if ok else "FAIL ", what)
func _ready() -> void:
	Game.save_enabled = false
	Game.profile = Game.new_profile()
	if OS.get_environment("KILLS") != "0":
		Game.profile.kills = 40; Game.profile.level = 7; Game.profile.max_floor = 12
	Game.recompute()
	var a := OS.get_cmdline_user_args()
	if a.size(): out = a[0]
	add_child(load("res://scenes/main.tscn").instantiate())
	run.call_deferred()
func run() -> void:
	Controls.touch = OS.get_environment("TOUCH") != "0"
	Game.apply_settings()
	var m: Menus = Game.main.menus
	Game.main._fade.color.a = 0.0
	m._door._scale = 1.0
	await get_tree().create_timer(1.4).timeout
	Game.main._fade.visible = false
	m._door._layout()
	await at(17.05); await shot("title")
	await at(30.0)
	check(not m._door._menu.visible, "menu hidden on the title")
	if not Controls.touch:
		var k := InputEventKey.new()
		k.keycode = KEY_ENTER
		k.physical_keycode = KEY_ENTER
		k.pressed = true
		get_viewport().push_input(k)
		await get_tree().process_frame
	else: await click(Vector2(300, 200))
	check(m._door._open, "a tap opens the menu")
	m._door._m = 0.5; await at(20.0); await shot("between")
	m._door._m = 1.0; await get_tree().create_timer(.6).timeout; await at(21.0); await shot("menu")
	if not Controls.touch:
		for i in 2:
			var k := InputEventAction.new()
			k.action = "ui_right"
			k.pressed = true
			get_viewport().push_input(k)
			await get_tree().process_frame
		check(m._door._items[2].has_focus() and m._door._items[2].lit, "arrow keys move along the entries")
	for e in m._door._items: print("entry %s size %s points %s" % [e.text, e.size, e.size * get_window().content_scale_factor * 393.0 / get_window().size.y * (get_window().size.y / (get_viewport().get_visible_rect().size.y * get_window().content_scale_factor))])
	if OS.get_environment("KILLS") != "0":
		await click(center("New game"))
		await get_tree().create_timer(.4).timeout
		check(Game.profile.kills == 40 and m._door._items[1]._l.text.begins_with("Erase"), "first tap only asks"); await shot("ask")
		await click(center("Settings"))
	else: await click(center("Settings"))
	await get_tree().create_timer(.3).timeout
	check(m.current == "settings" and m._door != null, "settings opens over the door"); await shot("settings")
	m._back(); await get_tree().process_frame
	check(m.current == "title" and m._door._open and m._door._m == 1.0, "back returns to the menu, not the tap screen")
	if OS.get_environment("KILLS") != "0":
		await click(center("New game")); await click(center("New game")); await get_tree().process_frame
		check(Game.profile.kills == 0 and m._door._items[0].text == "Begin", "second tap erases and shows Begin")
	var go := center(m._door._items[0].text); await click(go); await click(go); await get_tree().create_timer(.7).timeout
	check(not Game.main.in_title and m._door == null and not get_tree().root.disable_3d, "play starts, door is freed, world draws again")
	await get_tree().create_timer(.8).timeout
	check(Game.main._fade.color.a < 0.01, "the world has faded in"); await shot("play")
	Game.main.title(); await get_tree().process_frame
	check(m._door != null and not m._door._open, "exit to title shows the tap screen again")
	get_tree().quit()

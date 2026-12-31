extends Node
## In-game menu checks: godot res://tests/menus.tscn -- <out_dir>
var out := "/tmp"
var bad := 0
var m: Menus
func shot(n: String) -> void:
	RenderingServer.force_draw(false)          # macOS stops drawing covered windows; do not wait for it
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [out, n])
func check(ok: bool, what: String) -> void:
	print("PASS " if ok else "FAIL ", what)
	if not ok: bad += 1
func wait(t: float) -> void: await get_tree().create_timer(t).timeout
func click(b: Control) -> void:
	for d in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = d
		e.position = b.get_global_rect().get_center()
		e.global_position = e.position
		get_viewport().push_input(e, true)
		await get_tree().process_frame
	await wait(0.05)
func act(a: String) -> void:
	for d in [true, false]:
		var e := InputEventAction.new()
		e.action = a
		e.pressed = d
		get_viewport().push_input(e)
		await get_tree().process_frame
func button(n: String) -> Button:
	for b: Button in m._buttons(): if b.text == n or b.accessibility_name.begins_with(n): return b
	push_error("no button " + n); return null
func focus() -> Button: return get_viewport().gui_get_focus_owner() as Button
## Every button inside the screen and at least `least` units tall, none on top of another.
func fits(n: String, least := 40.0) -> void:
	var v := get_viewport().get_visible_rect()
	var seen: Array[Button] = []
	var ok := true
	for b: Button in m._buttons():
		var r := b.get_global_rect()
		var p := b.get_parent()
		while p and not p is ScrollContainer: p = p.get_parent()
		if p: continue                    # scrolls into view
		if not v.grow(0.5).encloses(r) or r.size.y < least:
			ok = false; print("   ", b.text, " ", r, " screen ", v)
		for o in seen:
			if o.get_global_rect().grow(-1).intersects(r.grow(-1)): ok = false; print("   ", b.text, " covers ", o.text)
		seen.append(b)
	for c: Control in m._host.get_children():
		if c is VBoxContainer and c.size.y > c.get_combined_minimum_size().y + 0.5: continue
		if c is VBoxContainer and c.get_global_rect().end.y > v.end.y + 0.5: ok = false; print("   column runs to ", c.get_global_rect().end.y)
	for c: Control in m._host.get_children():
		if c is VBoxContainer and c.get_global_rect().end.x > v.end.x - 30.0: ok = false; print("   column is too wide, ends at ", c.get_global_rect().end.x, " of ", v.end.x)
	check(ok, n + " fits the screen")
func _ready() -> void:
	Game.save_enabled = false
	Game.profile = Game.new_profile()
	Game.profile.merge({"embers": 900000, "shards": 9000, "points": 3, "max_floor": 6, "level": 27, "kills": 40}, true)
	Game.profile.settings.ui = float(OS.get_environment("UI")) if OS.has_environment("UI") else 0.0
	seed(5)
	for i in 40: Game.profile.bag.append(Loot.generate(Game.rng, 12, 2 + i % 4))
	Game.recompute()
	get_window().unfocusable = true            # the mouse of whoever is at the computer must not press anything here
	get_window().mouse_passthrough = true
	var a := OS.get_cmdline_user_args()
	if a.size(): out = a[0]
	add_child(load("res://scenes/main.tscn").instantiate())
	run.call_deferred()
func run() -> void:
	var g: Node = Game.main
	m = g.menus
	Controls.touch = OS.get_environment("TOUCH") == "1"
	Controls.pad = false
	Game.apply_settings()
	g.start_game()
	g._fade.visible = false
	g._load_world(3)
	await wait(0.6)
	for n in ["pause", "gate", "portal", "leave", "settings", "controls", "hearth", "skills", "character", "forge"]:
		if m.current == "": g.open_menu(n)
		else: m.open(n)
		if n in ["character", "forge"]:
			m._sel = Game.profile.bag[7]
			m.refresh()
		await wait(0.3)
		fits(n)
		await shot(n)
	# high up, where there is a refuge to go back to and lost Embers to find
	g.close_menu()
	var low: int = Game.profile.max_floor
	Game.profile.max_floor = 97
	Game.profile.lost = {"floor": 88, "room": 2, "amount": 123456}
	for lv in [88, 71]:
		g._load_world(lv)
		if g.world is Refuge: g.world.met = true
		await wait(0.3)
		for n in ["pause", "leave", "gate"] + (["hearth"] if lv == 71 else ["portal"]):
			if m.current == "": g.open_menu(n)
			else: m.open(n)
			if n == "gate" and lv == 71:
				m._gate_floor = 81
				m.refresh()
			await wait(0.3)
			fits("%s on floor %d" % [n, lv])
			await shot("%s_%d" % [n, lv])
		g.close_menu()
	Game.profile.max_floor = low
	Game.profile.lost = {}
	g._load_world(3)
	await wait(0.3)
	g.open_menu("pause")
	# pause: arrows, second tap, back and forth
	g.close_menu()
	Controls.touch = false
	g.open_menu("pause"); await wait(0.25)
	check(get_tree().paused, "the game is paused")
	check(focus() and focus().text == "Resume", "arrow keys start on Resume")
	await act("ui_down")
	check(focus().text == "Equipment" and (focus() as MenuEntry).lit, "down lights the next entry")
	await click(button("Return to the Hearth"))
	check(g.level == 3 and (button("Return to the Hearth") as MenuEntry)._l.text.begins_with("Abandon"), "leaving a floor asks first"); await wait(0.3); await shot("pause_ask")
	await click(button("Settings"))
	check(m.current == "settings", "settings opens from pause")
	var fps: bool = Game.setting("fps")
	await click(button("Show FPS"))
	check(Game.setting("fps") != fps and button("Show FPS").accessibility_name.ends_with("On"), "a setting changes and shows it")
	await click(button("Interface size")); await wait(0.1)
	fits("settings after an interface size change")
	await click(button("Back"))
	check(m.current == "pause", "back returns to pause")
	await click(button("Resume"))
	check(m.current == "" and not get_tree().paused, "resume closes the menu and unpauses")
	# gate
	g.open_menu("gate"); await wait(0.1)
	var f := m._gate_floor
	await click(button("Previous floor"))
	check(m._gate_floor == f - 1, "gate arrow changes the floor")
	check(focus() is MenuEntry and focus().text == "Climb", "Climb stays chosen")
	await click(button("Next floor"))
	check(m._gate_floor == f, "and back")
	Controls.pad = true
	button("Previous floor").grab_focus()
	await act("ui_accept"); await wait(0.05)
	check(focus() == button("Previous floor") and m._gate_floor == f - 1, "a gamepad stays on the arrow it pressed")
	await act("ui_down")
	check(focus().text == "Climb", "down from the arrows reaches Climb")
	# hearth and forge
	m.open("hearth"); await wait(0.1)
	var lv: int = Game.profile.level
	await click(button("Raise"))
	check(Game.profile.level == lv + 1, "raising an attribute levels up")
	Controls.pad = false
	m.open("character"); await wait(0.1)
	var bag: int = Game.profile.bag.size()
	m._sel = Game.profile.bag[0]; m.refresh(); await wait(0.1); await shot("item")
	for b: Button in m._buttons():
		if b.text.begins_with("Salvage +"): await click(b); break
	check(Game.profile.bag.size() == bag - 1, "salvage works")
	# sets: worn, half worn, and what a swap would cost
	var before: Dictionary = Game.profile.equip.duplicate()
	for c: Array in [["glass", 5], ["grave", 3]]:
		Arrive.dress(c[0], c[1], 13)
		m._sel = Game.profile.equip.helm; m._sel_slot = "helm"; m.refresh(); await wait(0.1); await shot("set_%s" % c[0])
		fits("a set with %d pieces" % c[1])
		var said := " ".join(m._host.find_children("*", "Label", true, false).map(func(l: Label) -> String: return l.text))
		check(said.contains("(%d of 5 worn)" % c[1]) and said.contains("2 pieces: ") and said.contains("4 pieces: ") and said.contains("5 pieces: "), "a set piece names its bonuses and how many are worn")
	Arrive.dress("sky", 4, 13)
	m._sel = {}; m._sel_slot = ""; m.refresh(); await wait(0.1); await shot("set_overview")
	var swap: Dictionary = Loot.generate(Game.rng, 12, Loot.EPIC, "helm")
	Game.profile.bag[0] = swap
	m._sel = swap; m.refresh(); await wait(0.1); await shot("set_swap")
	check(m._host.find_children("*", "Label", true, false).any(func(l: Label) -> bool: return l.text == "Ends the 4-piece bonus of Skybreaker"), "a swap that breaks a set says so")
	Game.profile.equip = before
	Game.recompute()
	m._sel = Game.profile.bag[1]; m.refresh(); await wait(0.1)
	var hot := button("Sort")
	hot.grab_focus(); await wait(0.1); await shot("focus")
	g.close_menu()
	print("DONE %d failed" % bad)
	get_tree().quit(1 if bad else 0)

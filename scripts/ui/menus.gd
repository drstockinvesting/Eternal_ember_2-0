class_name Menus
extends Control
## All menus. Rebuilt on demand; big touch targets throughout.
## Each one stands in a stone doorway like the title screen's: `_hall` for the big ones, `_gateway` for short lists.

var current := ""
var _dim := ColorRect.new()
var _frame := MenuFrame.new()
var _host := Control.new()
var _built := ""          ## the menu now in _host
var _in: Tween
var _sel := {}
var _sel_slot := ""
var _gate_floor := 1
var _keep_scroll := 0
var _starting := false
var _door: DoorTitle      ## the title picture; stays behind Settings and How to fight


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	theme = Ui.theme()
	_dim.color = Color(0.012, 0.012, 0.022, 0.66)
	_dim.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(_dim)
	add_child(_frame)
	_host.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(_host)
	visible = false
	resized.connect(func() -> void: if current != "": refresh.call_deferred())


func open(id: String) -> void:
	if id != current:
		_sel = {}
		_sel_slot = ""
		_keep_scroll = 0
	current = id
	visible = true
	_dim.visible = id != "title"
	refresh()


func close() -> void:
	current = ""
	_built = ""
	visible = false
	if _door:
		_door.queue_free()
		_door = null


func refresh() -> void:
	for sc: ScrollContainer in _host.find_children("bag_scroll", "ScrollContainer", true, false): _keep_scroll = sc.scroll_vertical
	var had := -1             # a gamepad keeps its place when the same menu is rebuilt
	if current == _built and Controls.pad: had = _buttons().find(get_viewport().gui_get_focus_owner())
	for c in _host.get_children():
		_host.remove_child(c)
		c.queue_free()
	_host.visible = current != "title"     # the door takes the taps on the title
	_frame.visible = _host.visible
	if _door: _door.quiet = current != "title"
	if current != _built and current != "title": _fade_in()
	_built = current
	match current:
		"title": _title()
		"character": _character(false)
		"forge": _character(true)
		"hearth": _hearth()
		"skills": _skills()
		"gate": _gate()
		"portal": _portal()
		"leave": _leave()
		"pause": _pause()
		"settings": _settings()
		"controls": _controls()
	if not Controls.touch: _focus.call_deferred(had)


func _fade_in() -> void:
	if _in: _in.kill()
	_in = create_tween().set_parallel()
	for c: Control in [_frame, _host]:
		c.modulate.a = 0.0
		_in.tween_property(c, "modulate:a", 1.0, 0.16)


func _buttons() -> Array:
	return _host.find_children("*", "Button", true, false)


## Arrow keys and sticks need a starting point: where they were, else the first choice.
func _focus(had: int) -> void:
	var all := _buttons()
	var entry := all.find_custom(func(b: Button) -> bool: return b is MenuEntry)
	if had >= 0 and had < all.size() and not all[had].disabled: all[had].grab_focus()
	elif entry >= 0: all[entry].grab_focus()
	elif Controls.pad:
		for b: Button in all:
			if not b.disabled:
				b.grab_focus()
				return


# --- doorways --------------------------------------------------------------------------------
## Fills the screen: the name and what you carry on the lintel, everything else in the hall under it. Returns the hall's column.
func _hall(title: String, sub := "", back := Callable(), width := 0.0, purse := true) -> VBoxContainer:
	var v := get_viewport_rect().size
	var m := Ui.safe_margins(v)
	var left := maxf(m.x, 26.0)
	var right := v.x - maxf(m.z, 26.0)
	if width > 0.0 and width < right - left:
		left = (v.x - width) * 0.5
		right = left + width
	var top := maxf(m.y, 6.0)
	var lintel := Rect2(maxf(left - MenuFrame.JAMB - 24.0, 6.0), top, 0, 68)
	lintel.end.x = minf(right + MenuFrame.JAMB + 24.0, v.x - 6.0)
	_frame.shape(lintel, Rect2(left, lintel.end.y, right - left, v.y - lintel.end.y), true, 1.0)
	var h := HBoxContainer.new()
	h.position = Vector2(maxf(lintel.position.x + 26.0, m.x + 6.0), top + 10.0)
	h.size = Vector2(minf(lintel.end.x - 18.0, v.x - m.z - 6.0) - h.position.x, 48)
	h.add_theme_constant_override("separation", 18)
	_host.add_child(h)
	var name_l := Ui.carved(title)
	h.add_child(name_l)
	var wide := name_l.get_minimum_size()
	_frame.name_at(Vector2(h.position.x + wide.x * 0.5, top + 34.0), wide.x, wide.y)
	h.add_child(Ui.heading(sub, 18, Ui.TEXT))
	var sp := Control.new()
	sp.size_flags_horizontal = SIZE_EXPAND_FILL
	h.add_child(sp)
	if purse:
		h.add_child(_coin("ember", "%s Embers" % Loot.short(Game.profile.embers), Color(1, 0.75, 0.45)))
		h.add_child(_coin("shard", "%d Shards" % Game.profile.shards, Color(0.62, 0.85, 1.0)))
	h.add_child(Ui.button("Back" if back.is_valid() else "Close", back if back.is_valid() else func() -> void: Game.main.close_menu(), Vector2(110, 48)))
	var c := VBoxContainer.new()
	c.position = Vector2(left + 16.0, lintel.end.y + 12.0)
	c.size = Vector2(right - left - 32.0, v.y - maxf(m.w, 12.0) - c.position.y)
	_host.add_child(c)
	return c


func _coin(icon: String, text: String, c: Color) -> Control:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 6)
	var i := Control.new()
	i.custom_minimum_size = Vector2(18, 0)
	i.draw.connect(func() -> void: Glyph.draw(i, icon, i.size * 0.5, 9, c))
	h.add_child(i)
	h.add_child(Ui.label(text, 21, c, Ui.bold))
	return h


## A small doorway standing in the world, with entries like the title menu's: [text, small text, Callable, text that asks for a second tap].
## `extra` goes above the entries.
func _gateway(title: String, list: Array, extra: Control = null) -> void:
	var v := get_viewport_rect().size
	var m := Ui.safe_margins(v)
	var u := v.y / 100.0
	var wide := minf(92.0 * u, v.x - 2.0 * (MenuFrame.JAMB + 30.0))
	var lift := extra.get_combined_minimum_size().y + 3.0 * u if extra else 0.0
	var talls: Array = list.map(func(e: Array) -> float: return (16.0 if e[1] != "" else 11.8) * u)
	var sum: float = talls.reduce(func(a: float, b: float) -> float: return a + b, 0.0)
	var fixed := 13.0 * u + lift + 5.0 * u + 18.0
	var k := minf(1.0, (v.y - m.y - m.w - 2.0 * u - fixed) / sum)
	var top := m.y + (v.y - m.y - m.w - fixed - sum * k) * 0.5
	var door := Rect2((v.x - wide) * 0.5, top + 13.0 * u, wide, lift + 5.0 * u + sum * k)
	var lintel := Rect2(door.position.x - MenuFrame.JAMB - 24.0, top, wide + 2.0 * (MenuFrame.JAMB + 24.0), 13.0 * u)
	_frame.shape(lintel, door, false, 0.0)
	var name_l := Ui.carved(title, int(6.4 * u))
	name_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	name_l.position = lintel.position
	name_l.size = lintel.size
	_host.add_child(name_l)
	var ns := name_l.get_minimum_size()
	_frame.name_at(lintel.get_center(), ns.x, ns.y)
	var y := door.position.y + 2.5 * u
	if extra:
		extra.position = Vector2(door.position.x, y)
		extra.size = Vector2(wide, lift)
		_host.add_child(extra)
		y += lift
	var items: Array[MenuEntry] = []
	for i in list.size():
		var e := MenuEntry.new()
		e.max_width = wide - 4.0 * u
		e.setup(list[i], u, i == 0, talls[i] * k)
		_host.add_child(e)
		var place := func() -> void: e.position.x = (v.x - e.size.x) * 0.5
		e.resized_words.connect(place)
		place.call()
		e.position.y = y
		y += e.size.y
		items.append(e)
	MenuEntry.ring(items)
	items[0].lit = true


# --- title / pause ---------------------------------------------------------------------------
func _title() -> void:
	var telling := Story.pending(Game.profile)
	var fresh: bool = Game.profile.kills == 0 and Game.profile.story in ["", Story.CHAPTERS[0], Story.DONE]
	var list: Array = [["Begin", "", _start] if fresh
			else ["Continue", Story.place(Game.profile) if telling else "Level %d, Floor %d" % [Game.profile.level, Game.profile.max_floor], _start]]
	if not fresh:
		list.append(["New game", "", func() -> void:
			Game.reset_profile()
			Game.player.restore()
			refresh(), "Erase this save? Tap again"])
	list.append(["How to fight", "", func() -> void: open("controls")])
	list.append(["Settings", "", func() -> void: open("settings")])
	if not OS.has_feature("mobile") and not OS.has_feature("web"): list.append(["Quit", "", func() -> void: get_tree().quit()])
	if _door:
		_door.set_entries(list)
		return
	_door = DoorTitle.new()
	_door.entries = list
	add_child(_door)
	move_child(_door, 0)


## The door fades out before the world fades in.
func _start() -> void:
	if _starting or Game.main._busy: return
	_starting = true
	await Game.main._fade_to(1.0, 0.45)
	Game.main.begin()
	await Game.main._fade_to(0.0, 0.6)
	_starting = false


func _confirm_button(text: String, ask: String, fn: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(0, 44)
	b.pressed.connect(func() -> void:
		if b.text == ask: fn.call()
		else: b.text = ask)
	return b


func _pause() -> void:
	var lv: int = Game.main.level
	if Game.main.story:
		_story_pause()
		return
	var list: Array = [["Resume", "Level %d, %s" % [Game.profile.level, "Floor %d" % lv if lv > 0 else "The Last Hearth"], func() -> void: Game.main.close_menu()],
		["Equipment", "", func() -> void: open("character")],
		["How to fight", "", func() -> void: open("controls")],
		["Settings", "", func() -> void: open("settings")]]
	list.append_array(_ways_back())
	list.append(["Save and exit to title", "", func() -> void:
		Game.main.close_menu()
		if Game.main.level > 0: await Game.main.go(0, false)
		Game.main.title()])
	_gateway("Paused", list)


func _story_pause() -> void:
	var list: Array = [["Resume", Story.PLACES[Game.main.story.chapter], func() -> void: Game.main.close_menu()]]
	if not Game.hud.bare: list.append(["Equipment", "", func() -> void: open("character")])
	list.append(["How to fight", "", func() -> void: open("controls")])
	list.append(["Settings", "", func() -> void: open("settings")])
	list.append(["Skip the opening", "", func() -> void:
		Game.main.close_menu()
		Game.main.end_story(), "Go straight to the Hearth? Tap again"])
	list.append(["End the replay" if Game.replaying() else "Save and exit to title", "", func() -> void:
		Game.main.close_menu()
		Game.main.title()])
	_gateway("Paused", list)


## Where one can go back to from here: the last refuge on the way, and the Hearth. Done = there is nothing left here to abandon.
func _ways_back(done := false) -> Array:
	var lv: int = Game.main.level
	var out := []
	if lv == 0: return out
	for n: int in ([Refuges.below(lv), 0] if Refuges.below(lv) > 0 else [0]):
		var way: Array = ["Return to " + (_mid(Refuges.title(n)) if n > 0 else "the Hearth"), "Floor %d" % n if n > 0 else "", func() -> void:
			Game.main.close_menu()
			Game.main.go(n)]
		if not done and not Refuges.has(lv): way.append("Abandon this floor? Tap again")
		out.append(way)
	return out


## A name in the middle of a sentence.
func _mid(title: String) -> String: return title[0].to_lower() + title.substr(1)


func _back() -> void:
	open("title" if Game.main.in_title else "pause")


func _percent(x: float) -> String: return "Off" if x <= 0.0 else "%d%%" % roundi(x * 100.0)


func _settings() -> void:
	var v := _hall("Settings", "", func() -> void:
		Game.save_game()
		_back(), 900.0, false)
	for s: Array in [["Camera sensitivity", "sens", 0.3, 2.5], ["Music", "music", 0.0, 1.0], ["Sound effects", "fx", 0.0, 1.0], ["Screen shake", "shake", 0.0, 2.0]]:
		var h := HBoxContainer.new()
		var l := Ui.heading(s[0], 19, Ui.TEXT)
		l.custom_minimum_size.x = 250
		h.add_child(l)
		var sl := HSlider.new()
		sl.min_value = s[2]
		sl.max_value = s[3]
		sl.step = 0.05
		sl.value = Game.setting(s[1])
		var n := Ui.label(_percent(sl.value), 18, Ui.DIM, Ui.body)
		n.custom_minimum_size.x = 70
		n.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		sl.size_flags_horizontal = SIZE_EXPAND_FILL
		sl.custom_minimum_size.y = 40
		sl.value_changed.connect(func(x: float) -> void:
			Game.profile.settings[s[1]] = x
			n.text = _percent(x)
			Game.apply_settings())
		h.add_child(sl)
		h.add_child(n)
		v.add_child(h)
	var g := GridContainer.new()
	g.columns = 3
	g.add_theme_constant_override("h_separation", 10)
	g.add_theme_constant_override("v_separation", 8)
	v.add_child(g)
	var q := ["Low (fastest)", "Medium", "High"]
	_cycle(g, "Graphics", "quality", [0, 1, 2], q)
	_cycle(g, "Auto-salvage", "autosalvage", [-1, 0, 1, 2], ["Off", "Common", "Magic and below", "Rare and below"])
	_cycle(g, "Camera assist", "autocam", [true, false], ["On", "Off"])
	_cycle(g, "Invert Y", "invert", [false, true], ["Off", "On"])
	_cycle(g, "Vibration", "vibrate", [true, false], ["On", "Off"])
	_cycle(g, "Interface size", "ui", [0.0, 1.0, 1.15, 1.3], ["Auto", "Small", "Medium", "Large"])
	_cycle(g, "Show FPS", "fps", [false, true], ["Off", "On"])
	if Game.main.story == null and not Story.pending(Game.profile):       # seen already, so it can be seen again
		var again := Button.new()
		again.text = "Replay the intro" if Game.main.level == 0 else "Replay the intro (at the Hearth)"
		again.disabled = Game.main.level > 0
		again.custom_minimum_size = Vector2(250, 50)
		again.size_flags_horizontal = SIZE_EXPAND_FILL
		again.pressed.connect(func() -> void:
			Game.save_game()
			Game.main.replay())
		g.add_child(again)
	v.add_child(Ui.wrap("Graphics shadows and glow update when you enter the next area.", 17))


func _cycle(g: Control, title: String, key: String, vals: Array, names: Array) -> void:
	var b := Button.new()
	b.custom_minimum_size = Vector2(250, 50)
	b.size_flags_horizontal = SIZE_EXPAND_FILL
	var h := HBoxContainer.new()           # what it is on the left, how it is set on the right
	h.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	h.offset_left = 16
	h.offset_right = -16
	h.mouse_filter = MOUSE_FILTER_IGNORE
	b.add_child(h)
	var l := Ui.label(title, 19, Ui.TEXT)
	l.size_flags_horizontal = SIZE_EXPAND_FILL
	h.add_child(l)
	var now := Ui.label("", 19, Color("ffc27a"), Ui.bold)
	h.add_child(now)
	var show := func() -> void:
		now.text = names[maxi(0, vals.find(Game.setting(key)))]
		b.accessibility_name = "%s: %s" % [title, now.text]
	show.call()
	b.pressed.connect(func() -> void:
		Game.profile.settings[key] = vals[(vals.find(Game.setting(key)) + 1) % vals.size()]
		Game.apply_settings()
		Sfx.play("ui")
		show.call())
	g.add_child(b)


func _controls() -> void:
	var v := _hall("How to fight", "", _back, 1140.0, false)
	var sc := ScrollContainer.new()
	sc.size_flags_vertical = SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(sc)
	var g := GridContainer.new()
	g.columns = 3
	g.size_flags_horizontal = SIZE_EXPAND_FILL
	g.add_theme_constant_override("h_separation", 26)
	g.add_theme_constant_override("v_separation", 9)
	sc.add_child(g)
	var icons := {"Light": "Big sword", "Heavy": "Broad blade", "Launcher": "Hold Heavy", "Stinger": "Toward + Heavy", "Plunge": "Heavy in the air", "Dodge": "Double arrow", "Guard": "Shield",
		"Swap": "Two arrows", "Skills": "Blue buttons", "Ember": "Flame", "Flask": "Flask"}
	for r: Array in [
		["Light", "J / LMB / X", "Fast string. Tap, or hold to keep swinging."],
		["Heavy", "K / RMB / Y", "Tap in a string to branch: L-H sweep, LL-H launcher, LLL-H ground slam."],
		["Launcher", "Hold Heavy", "Throws foes skyward. Keep holding to follow them up, then juggle with Light."],
		["Stinger", "Toward + Heavy", "At range, a long lunging thrust."],
		["Plunge", "Heavy in the air", "Dive into a shockwave."],
		["Dodge", "Shift / B", "Invulnerable roll. Dodge at the last moment for EMBER TIME: foes slow to a crawl."],
		["Guard", "Ctrl / LB", "Hold to block. Raise it just before impact for a PERFECT GUARD: stuns, then Light to riposte."],
		["Red flash", "", "Cannot be guarded. Dodge or jump. Gold flashes can be guarded."],
		["Swap", "Q / RB", "Change weapon mid-combo. Variety raises your style rank, which raises loot quality."],
		["Skills", "1, 2 / LT, RT", "Two equipped skills on cooldown."],
		["Ember", "R / L3", "At full gauge: 10s of more damage, life steal and no flinching."],
		["Flask", "F / D-pad up", "Heals 45%. Refilled at the Hearth, at shrines and by slaying elites."],
		["Death", "", "Your Embers stay where you fell. Reclaim them, or lose them if you fall again."]]:
		g.add_child(Ui.heading(r[0], 20))
		g.add_child(Ui.label(icons.get(r[0], "") if Controls.touch else r[1], 18, Ui.DIM))
		g.add_child(Ui.wrap(r[2], 19, Ui.TEXT))


# --- hearth / skills ---------------------------------------------------------------------------
func _hearth() -> void:
	var refuge := Refuges.has(Game.main.level)
	var v := _hall(Refuges.title(Game.main.level) if refuge else "The Hearth", "Level %d" % Game.profile.level)
	var cost := Game.level_cost()
	var can: bool = Game.profile.embers >= cost
	v.add_child(Ui.label("Next level: %s Embers. Each level also grants a point to learn a skill with (%d unspent)." % [Loot.short(cost), Game.profile.points], 20, Ui.TEXT if can else Color(1, 0.55, 0.45)))
	var h := HBoxContainer.new()
	h.size_flags_vertical = SIZE_EXPAND_FILL
	v.add_child(h)
	var left := VBoxContainer.new()
	left.size_flags_horizontal = SIZE_EXPAND_FILL
	left.size_flags_stretch_ratio = 1.5
	left.add_theme_constant_override("separation", 5)
	h.add_child(left)
	for a: String in Game.ATTRS:
		var row := HBoxContainer.new()
		if left.get_child_count() > 0: left.add_child(HSeparator.new())
		left.add_child(row)
		var t := VBoxContainer.new()
		t.add_theme_constant_override("separation", -4)
		t.size_flags_horizontal = SIZE_EXPAND_FILL
		row.add_child(t)
		var nm := HBoxContainer.new()
		nm.add_child(Ui.heading(Game.ATTRS[a][0], 22, Ui.TEXT))
		nm.add_child(Ui.heading(str(Game.profile.attrs[a]), 24, Ui.EMBER.lightened(0.25)))
		t.add_child(nm)
		t.add_child(Ui.label(Game.ATTRS[a][1], 17, Ui.DIM))
		row.add_child(Ui.button("Raise", func() -> void:
			if Game.level_up(a):
				Sfx.play("levelup")
				Game.player.restore()
				refresh(), Vector2(130, 56), can))
	h.add_child(_stat_panel())
	if not refuge: v.add_child(Ui.button("Skills" + (" (%s)" % _points() if Game.profile.points > 0 else ""), func() -> void: open("skills")))


func _points() -> String:
	return "%d point%s" % [Game.profile.points, "" if Game.profile.points == 1 else "s"]


func _stat_panel() -> Control:
	var p := PanelContainer.new()
	p.custom_minimum_size.x = 300
	var g := GridContainer.new()
	g.columns = 2
	g.add_theme_constant_override("h_separation", 22)
	g.add_theme_constant_override("v_separation", 1)
	p.add_child(g)
	var s: Dictionary = Game.stats
	for r: Array in [["Damage", Loot.short(s.damage)], ["Health", Loot.short(s.hp)], ["Armor", Loot.short(s.armor)], ["Stamina", "%d" % roundi(s.stamina)],
			["Crit chance", "%.1f%%" % (s.crit * 100)], ["Crit damage", "+%d%%" % roundi(s.crit_dmg * 100)], ["Attack speed", "+%d%%" % roundi(s.haste * 100)], ["Fire damage", "+%d%%" % roundi(s.fire * 100)],
			["Skill damage", "+%d%%" % roundi(s.skill_dmg * 100)], ["Cooldowns", "-%d%%" % roundi(s.cdr * 100)], ["Life steal", "%.1f%%" % (s.lifesteal * 100)], ["Move speed", "+%d%%" % roundi(s.move * 100)],
			["Ember gain", "+%d%%" % roundi(s.gauge * 100)], ["Magic find", "+%d%%" % roundi(s.magic_find * 100)]]:
		var l := Ui.label(r[0], 18, Ui.DIM)
		l.size_flags_horizontal = SIZE_EXPAND_FILL
		g.add_child(l)
		var val := Ui.label(r[1], 18, Ui.TEXT, Ui.bold)
		val.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		g.add_child(val)
	return p


func _skills() -> void:
	var v := _hall("Skills", "%s. Skills grow with use, passives with kills." % _points())
	var sc := ScrollContainer.new()
	sc.name = "bag_scroll"
	sc.size_flags_vertical = SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(sc)
	var g := GridContainer.new()
	g.columns = 2
	g.size_flags_horizontal = SIZE_EXPAND_FILL
	g.add_theme_constant_override("h_separation", 12)
	g.add_theme_constant_override("v_separation", 10)
	sc.add_child(g)
	for id: String in Skills.ACTIVE: g.add_child(_skill_card(id, Skills.ACTIVE[id], true))
	for id: String in Skills.PASSIVE: g.add_child(_skill_card(id, Skills.PASSIVE[id], false))
	sc.set_deferred("scroll_vertical", _keep_scroll)


func _skill_card(id: String, d: Dictionary, active: bool) -> Control:
	var rank: int = Game.profile.skills.get(id, 0)
	var p := PanelContainer.new()
	p.size_flags_horizontal = SIZE_EXPAND_FILL
	p.mouse_filter = MOUSE_FILTER_PASS
	p.add_theme_stylebox_override("panel", _card(rank > 0, active and id in Game.profile.slots))
	var v := VBoxContainer.new()
	p.add_child(v)
	var h := HBoxContainer.new()
	v.add_child(h)
	if active: h.add_child(ItemCell.icon(id, Color(0.75, 0.88, 1.0) if rank > 0 else Ui.DIM))
	var t := VBoxContainer.new()
	t.add_theme_constant_override("separation", -2)
	t.size_flags_horizontal = SIZE_EXPAND_FILL
	h.add_child(t)
	var nm := HBoxContainer.new()
	t.add_child(nm)
	var nl := Ui.heading(d.name, 20, Ui.LIT if rank > 0 else Ui.DIM)
	nl.size_flags_horizontal = SIZE_EXPAND_FILL
	nm.add_child(nl)
	nm.add_child(_pips(rank))
	nm.add_child(Ui.label("%d/%d" % [rank, Skills.MAX_RANK], 17, Ui.DIM))
	t.add_child(Ui.wrap(d.desc + ("  %ds cooldown, %d%% damage." % [d.cd, roundi(d.dmg * Skills.rank_mult(maxi(rank, 1)) * 100)] if active else ""), 17))
	var b := HBoxContainer.new()
	v.add_child(b)
	if rank > 0: b.add_child(_progress(id, rank))
	else: b.add_child(Ui.button("Learn", func() -> void:
		if Game.learn_skill(id):
			Sfx.play("levelup", -4.0)
			refresh(), Vector2(120, 46), Game.profile.points > 0))
	if active and rank > 0:
		for i in 2:
			var on: bool = Game.profile.slots[i] == id
			b.add_child(Ui.button(("In slot %d" if on else "Slot %d") % (i + 1), func() -> void:
				var o := 1 - i
				if Game.profile.slots[o] == id: Game.profile.slots[o] = Game.profile.slots[i]
				Game.profile.slots[i] = id
				Game.save_game()
				refresh(), Vector2(100, 46), not on))
	return p


## Experience toward the next rank.
func _progress(id: String, rank: int) -> Control:
	var most := rank >= Skills.MAX_RANK
	var xp: float = Game.profile.skill_xp.get(id, 0.0)
	var need := Skills.need(rank)
	var c := VBoxContainer.new()
	c.name = "xp"
	c.size_flags_horizontal = SIZE_EXPAND_FILL
	c.size_flags_vertical = SIZE_SHRINK_CENTER
	c.add_theme_constant_override("separation", 2)
	c.add_child(Ui.label("Mastered" if most else "%d / %d to rank %d" % [int(xp), int(need), rank + 1], 16, Ui.GOLD if most else Ui.DIM))
	var bar := Control.new()
	bar.custom_minimum_size = Vector2(120, 7)
	bar.draw.connect(func() -> void:
		bar.draw_rect(Rect2(Vector2.ZERO, bar.size), Color(1.0, 0.7, 0.45, 0.13))
		bar.draw_rect(Rect2(Vector2.ZERO, Vector2(bar.size.x * (1.0 if most else clampf(xp / need, 0.0, 1.0)), bar.size.y)), Color("ffab4a")))
	c.add_child(bar)
	return c


## A learned skill's card is warm, one in use is lit at the edge.
func _card(learned: bool, used: bool) -> StyleBoxFlat:
	var s := Ui.slab(Color(1.0, 0.60, 0.25, 0.85) if used else Ui.SEAM)
	if learned: s.bg_color = Color(0.16, 0.065, 0.022, 0.55)
	if used:
		s.shadow_color = Color(1.0, 0.42, 0.08, 0.20)
		s.shadow_size = 5
	return s


## Ranks as slivers of the shard.
func _pips(rank: int) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(12 * Skills.MAX_RANK, 20)
	c.draw.connect(func() -> void:
		for i in Skills.MAX_RANK:
			var p := Vector2(6 + 12 * i, c.size.y * 0.5)
			var a := PackedVector2Array([p + Vector2(0, -8), p + Vector2(3.6, -2.5), p + Vector2(0, 8), p + Vector2(-3.6, -2.5)])
			c.draw_colored_polygon(a, Color("ffab4a") if i < rank else Color(1.0, 0.7, 0.45, 0.13))
			if i < rank: c.draw_colored_polygon(PackedVector2Array([a[0], a[1], a[2]]), Color("d9611c")))
	return c


# --- stairs -------------------------------------------------------------------------------
func _gate() -> void:
	var from: int = Game.main.level + 1            # 1 at the Hearth; from a refuge only further up
	_gate_floor = clampi(_gate_floor, from, Game.profile.max_floor)
	if not _host.has_meta("init"):
		_host.set_meta("init", true)
		_gate_floor = Game.profile.max_floor
	var f := _gate_floor
	var u := get_viewport_rect().size.y / 100.0
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 0)
	var h := HBoxContainer.new()
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_child(h)
	if Game.profile.max_floor >= Refuges.FIRST and _leap(f, -1) != _leap(f, 1): h.add_child(_step(-1, f > from, true))
	h.add_child(_step(-1, f > from))
	var l := Label.new()
	MenuEntry.style(l, 6.4 * u, 0.05, MenuEntry.LIT)
	l.add_theme_color_override("font_shadow_color", MenuEntry.GLOW)
	l.text = "Floor %d" % f
	l.custom_minimum_size.x = 34.0 * u
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	h.add_child(l)
	h.add_child(_step(1, f < Game.profile.max_floor))
	if h.get_child_count() == 4: h.add_child(_step(1, f < Game.profile.max_floor, true))
	var info: Array = [[Refuges.title(f) if Refuges.has(f) else Looks.theme(f).name + (", in ruins" if Looks.ruined(f) else ""), Ui.TEXT]]
	if Refuges.has(f): info.append(["A place of rest", Color(1.0, 0.8, 0.5)])
	if Bosses.at(f) != "": info.append(["Boss: " + Bosses.title(f), Color("ff9a52")])
	var lost: Dictionary = Game.profile.lost
	if not lost.is_empty(): info.append(["%s lost Embers burn on floor %d" % [Loot.short(lost.amount), lost.floor], Color(0.55, 1.0, 0.66)])
	for i: Array in info:
		var w := Label.new()
		MenuEntry.style(w, 3.4 * u, 0.04, i[1])
		w.text = i[0]
		w.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(w)
	_gateway("The Burning Gate" if from == 1 else "The Stair Up", [["Climb", "", func() -> void:
		Game.main.close_menu()
		_host.remove_meta("init")
		Game.main.go(f)], ["Stay", "", func() -> void: Game.main.close_menu()]], v)
	var ends := _host.find_children("*", "Button", true, false).filter(func(b: Button) -> bool: return b is MenuEntry)
	for b: Button in h.find_children("*", "Button", true, false):      # up from Climb reaches the floor arrows
		b.focus_neighbor_bottom = b.get_path_to(ends[0])
		if not b.disabled: ends[0].focus_neighbor_top = ends[0].get_path_to(b)


## The next refuge from floor f, or the last floor there is that way.
func _leap(f: int, dir: int) -> int:
	var to: int = Game.profile.max_floor if dir > 0 else int(Game.main.level) + 1
	for n: int in Refuges.ALL:
		if dir > 0 and n > f: return mini(n, to)
		if dir < 0 and n < f and n > to: to = n
	return to


## Unboxed arrow that changes the floor on the gate. leap = straight to the next refuge.
func _step(dir: int, on: bool, leap := false) -> Button:
	var b := Ui.button("", func() -> void:
		_gate_floor = _leap(_gate_floor, dir) if leap else _gate_floor + dir
		refresh(), Vector2(84, 68), on)
	b.accessibility_name = ("Next refuge" if dir > 0 else "Previous refuge") if leap else "Next floor" if dir > 0 else "Previous floor"
	for k: String in ["normal", "hover", "pressed", "focus", "disabled"]: b.add_theme_stylebox_override(k, StyleBoxEmpty.new())
	b.draw.connect(func() -> void:
		var hot := b.is_hovered() or b.has_focus()
		var c := Color(MenuEntry.TEXT, 0.18) if b.disabled else MenuEntry.LIT if hot else Color(MenuEntry.TEXT, 0.86)
		var at := b.size * 0.5
		if hot and not b.disabled:
			b.draw_circle(at, 30, Color(1.0, 0.45, 0.1, 0.08))
			b.draw_circle(at, 19, Color(1.0, 0.45, 0.1, 0.10))
		for x: float in [-7.0, 7.0] if leap else [0.0]: b.draw_polyline(PackedVector2Array([at + Vector2(x - 7 * dir, -15), at + Vector2(x + 8 * dir, 0), at + Vector2(x - 7 * dir, 15)]), c, 4.0, true))
	return b


func _portal() -> void:
	var n: int = Game.main.level + 1
	var home := _ways_back(true)
	var stay := ["Not yet", "", func() -> void: Game.main.close_menu()]
	if Game.main.world.flights.on == "down":        # the top of the tower: there is nothing above it
		_gateway("The Way Home", home + [stay])
		return
	_gateway("The Way Opens", [["Climb", Refuges.title(n) if Refuges.has(n) else "Floor %d%s" % [n, ", Boss" if Bosses.at(n) != "" else ""], func() -> void:
		Game.main.close_menu()
		Game.main.go(n)]] + home + [stay])


func _leave() -> void:
	_gateway("The Stair Down", _ways_back() + [["Stay", "", func() -> void: Game.main.close_menu()]])


# --- equipment / forge ------------------------------------------------------------------------------
func _character(forge: bool) -> void:
	var v := _hall("Brannoc's Forge" if forge else "Equipment", "" if forge else "Level %d" % Game.profile.level)
	var h := HBoxContainer.new()
	h.size_flags_vertical = SIZE_EXPAND_FILL
	h.add_theme_constant_override("separation", 16)
	v.add_child(h)
	# Equipped
	var eq := GridContainer.new()
	eq.columns = 2
	eq.add_theme_constant_override("h_separation", 6)
	eq.add_theme_constant_override("v_separation", 4)
	h.add_child(eq)
	for s in Loot.SLOTS:
		var it: Dictionary = Game.profile.equip.get(s, {})
		var box := VBoxContainer.new()
		box.add_theme_constant_override("separation", 0)
		eq.add_child(box)
		var cell := ItemCell.make(it, 82, s, not it.is_empty() and it.uid == _sel.get("uid", ""))
		cell.active = s == Game.profile.active
		cell.pressed.connect(func() -> void:
			if it.is_empty(): return
			_sel = it
			_sel_slot = s
			Sfx.play("ui")
			refresh())
		box.add_child(cell)
		var nm := Ui.label(Loot.SLOT_NAMES[s] + (" *" if s == Game.profile.active else ""), 15, Ui.DIM)
		nm.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		box.add_child(nm)
	# Bag
	var mid := VBoxContainer.new()
	mid.size_flags_horizontal = SIZE_EXPAND_FILL
	h.add_child(mid)
	var top := HBoxContainer.new()
	mid.add_child(top)
	var narrow := v.size.x < 960.0         # a squarer screen with a large interface
	var bl := Ui.heading(("%d / %d" if narrow else "Bag  %d / %d") % [Game.profile.bag.size(), Game.BAG_SIZE], 19, Ui.TEXT)
	bl.size_flags_horizontal = SIZE_EXPAND_FILL
	top.add_child(bl)
	top.add_child(Ui.button("Sort", func() -> void:
		Game.profile.bag.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return Loot.score(a) > Loot.score(b))
		refresh(), Vector2(80, 44)))
	top.add_child(_confirm_button("Salvage weaker", "Sure? Tap again", func() -> void:
		var n := 0
		for it: Dictionary in Game.profile.bag.duplicate():
			if it.rarity < Loot.LEGENDARY and not _is_better(it): n += Game.salvage(it)
		Sfx.play("break")
		Game.toast.emit("+%d Shards" % n, Color(0.6, 0.85, 1.0))
		_sel = {}
		refresh()))
	var sc := ScrollContainer.new()
	sc.name = "bag_scroll"
	sc.size_flags_vertical = SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	mid.add_child(sc)
	var g := HFlowContainer.new()
	g.size_flags_horizontal = SIZE_EXPAND_FILL
	g.add_theme_constant_override("h_separation", 6)
	g.add_theme_constant_override("v_separation", 6)
	sc.add_child(g)
	for it: Dictionary in Game.profile.bag:
		var cell := ItemCell.make(it, 78, "", it.uid == _sel.get("uid", ""))
		cell.better = _is_better(it)
		cell.pressed.connect(func() -> void:
			_sel = it
			_sel_slot = ""
			Sfx.play("ui")
			refresh())
		g.add_child(cell)
	if Game.profile.bag.is_empty(): g.add_child(Ui.label("Slay foes and open chests to find gear.", 19, Ui.DIM))
	sc.set_deferred("scroll_vertical", _keep_scroll)
	# Details
	var det := ScrollContainer.new()
	det.custom_minimum_size.x = 370 if narrow else 400
	det.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	h.add_child(det)
	var dv := VBoxContainer.new()
	dv.size_flags_horizontal = SIZE_EXPAND_FILL
	dv.add_theme_constant_override("separation", 6)
	det.add_child(dv)
	if _sel.is_empty():
		dv.add_child(Ui.heading("Select an item", 19, Ui.TEXT))
		dv.add_child(_stat_panel())
		for id: String in Loot.SETS:
			if Game.set_count(id) > 0: _set_lines(dv, id)
	else: _details(dv, forge)


func _cmp_slot(it: Dictionary) -> String:
	return it.slot if it.slot != "weapon" else Game._best_weapon_slot(it)


func _is_better(it: Dictionary) -> bool:
	return Loot.score(it) > Loot.score(Game.profile.equip.get(_cmp_slot(it), {}))


func _details(v: VBoxContainer, forge: bool) -> void:
	var it := _sel
	var c: Color = Loot.COLORS[it.rarity]
	var n := Ui.wrap(it.name + (" +%d" % it.plus if it.plus > 0 else ""), 23, c.lightened(0.12))
	n.add_theme_font_override("font", Ui.face)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 12)
	v.add_child(head)
	head.add_child(ItemCell.picture(it, 132))
	var title := VBoxContainer.new()
	title.size_flags_horizontal = SIZE_EXPAND_FILL
	title.alignment = BoxContainer.ALIGNMENT_CENTER
	head.add_child(title)
	title.add_child(n)
	var kind: String = Loot.WEAPONS[it.cls].name if it.slot == "weapon" else (str(it.cls).capitalize() + " " + Loot.SLOT_NAMES[it.slot] if it.cls != "" else Loot.SLOT_NAMES[it.slot])
	title.add_child(Ui.wrap("%s %s" % [Loot.label(it), kind], 17))
	title.add_child(Ui.label("Item level %d" % it.ilvl, 17, Ui.DIM))
	if it.slot == "weapon": v.add_child(Ui.wrap(Loot.WEAPONS[it.cls].desc, 16))
	# Buttons first so they are always reachable without scrolling.
	if _sel_slot == "":
		var b := HBoxContainer.new()
		v.add_child(b)
		if it.slot == "weapon":
			for s in ["weapon1", "weapon2"]:
				b.add_child(Ui.button("Equip " + ("I" if s == "weapon1" else "II"), func() -> void: _equip(it, s), Vector2(108, 52)))
		else: b.add_child(Ui.button("Equip", func() -> void: _equip(it, ""), Vector2(150, 52)))
		b.add_child(Ui.button("Salvage +%d" % Loot.salvage_value(it), func() -> void:
			Game.salvage(it)
			Sfx.play("break")
			_sel = {}
			refresh(), Vector2(130, 52), not it.fav))
		v.add_child(Ui.button("Unlock" if it.fav else "Lock", func() -> void:
			it.fav = not it.fav
			refresh(), Vector2(0, 42)))
	var other: Dictionary = {} if _sel_slot != "" else Game.profile.equip.get(_cmp_slot(it), {})
	var os := Loot.item_stats(other) if not other.is_empty() else {}
	var st := Loot.item_stats(it)
	var affix: Array = it.affixes.map(func(a: Array) -> String: return a[0])
	for k: String in st:
		var h := HBoxContainer.new()
		v.add_child(h)
		var l := Ui.label(Loot.fmt(k, st[k]), 20, Color("9fc3ff") if k in affix and not it.base.has(k) else Ui.TEXT)
		l.size_flags_horizontal = SIZE_EXPAND_FILL
		h.add_child(l)
		if _sel_slot == "" and not other.is_empty():
			var d: float = st[k] - os.get(k, 0.0)
			if absf(d) > 0.0005:
				h.add_child(Ui.label(("%+.1f%%" % (d * 100.0)) if Loot.STATS[k][3] else ("+" if d > 0 else "") + Loot.short(d), 18, Color(0.45, 0.95, 0.5) if d > 0 else Color(1, 0.45, 0.4), Ui.bold))
	for k: String in os:
		if not st.has(k): v.add_child(Ui.label("Loses " + Loot.fmt(k, os[k]).trim_prefix("+"), 17, Color(1, 0.45, 0.4)))
	if it.power != "": v.add_child(Ui.wrap("%s: %s" % [Loot.POWERS[it.power].name, Loot.POWERS[it.power].desc], 19, c))
	if it.set != "":
		_set_lines(v, it.set)
	if _sel_slot == "" and other.get("set", "") not in ["", it.set] and Game.set_count(other.set) in Loot.SET_TIERS:
		v.add_child(Ui.wrap("Ends the %d-piece bonus of %s" % [Game.set_count(other.set), Loot.SETS[other.set].name], 17, Color(1, 0.45, 0.4)))
	if forge: _forge(v, it)
	elif other.has("name"): v.add_child(Ui.wrap("Compared with %s" % other.name, 15))


## A set as the hero wears it: which slots are filled and which bonuses are awake.
func _set_lines(v: VBoxContainer, id: String) -> void:
	var s: Dictionary = Loot.SETS[id]
	var c: Color = Loot.COLORS[Loot.SET]
	var cnt := Game.set_count(id)
	v.add_child(Ui.label("%s  (%d of %d worn)" % [s.name, cnt, Loot.SET_SLOTS.size()], 19, c, Ui.bold))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	v.add_child(row)
	for slot in Loot.SET_SLOTS:
		var worn: bool = Game.profile.equip.get(slot, {}).get("set", "") == id
		row.add_child(Ui.label(Loot.SLOT_NAMES[slot], 16, c if worn else Ui.DIM, Ui.bold if worn else null))
	for n in Loot.SET_TIERS: v.add_child(Ui.wrap("%d pieces: %s" % [n, s[n]], 17, c if cnt >= n else Ui.DIM))


func _equip(it: Dictionary, slot: String) -> void:
	Game.equip_item(it, slot)
	Sfx.play("block", -6.0)
	_sel = {}
	refresh()


func _forge(v: VBoxContainer, it: Dictionary) -> void:
	v.add_child(HSeparator.new())
	if it.plus < Loot.MAX_PLUS:
		var c := Loot.upgrade_cost(it)
		v.add_child(Ui.button("Temper to +%d\n%s Embers, %d Shards" % [it.plus + 1, Loot.short(c.embers), c.shards], func() -> void:
			if Game.upgrade(it):
				Sfx.play("upgrade")
				refresh(), Vector2(0, 72), Game.can_pay(c)))
	else: v.add_child(Ui.label("Fully tempered", 19, Ui.EMBER))
	if it.affixes.size() > 0:
		var c := Loot.reroll_cost(it)
		v.add_child(Ui.label("Reforge one property: %s Embers, %d Shards" % [Loot.short(c.embers), c.shards], 17, Ui.DIM))
		for i: int in it.affixes.size():
			var b := Ui.button("Reforge  " + Loot.fmt(it.affixes[i][0], it.affixes[i][1]), func() -> void:
				if Game.reroll(it, i):
					Sfx.play("upgrade", 0.0, 0.0, 1.2)
					refresh(), Vector2(0, 46), Game.can_pay(c))
			b.add_theme_font_override("font", Ui.bold)        # numbers read better in the text face
			b.add_theme_font_size_override("font_size", 19)
			v.add_child(b)

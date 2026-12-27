class_name Menus
extends Control
## All full-screen menus. Rebuilt on demand; big touch targets throughout.

var current := ""
var _dim := ColorRect.new()
var _host := MarginContainer.new()
var _sel := {}
var _sel_slot := ""
var _gate_floor := 1
var _keep_scroll := 0


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	theme = Ui.theme()
	_dim.color = Color(0.02, 0.012, 0.025, 0.72)
	_dim.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(_dim)
	_host.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(_host)
	visible = false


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
	visible = false


func refresh() -> void:
	for sc: ScrollContainer in _host.find_children("bag_scroll", "ScrollContainer", true, false): _keep_scroll = sc.scroll_vertical
	for c in _host.get_children():
		_host.remove_child(c)
		c.queue_free()
	var m := Ui.safe_margins(get_viewport_rect().size)
	_host.add_theme_constant_override("margin_left", int(maxf(m.x, 24)))
	_host.add_theme_constant_override("margin_right", int(maxf(m.z, 24)))
	_host.add_theme_constant_override("margin_top", int(maxf(m.y, 16)))
	_host.add_theme_constant_override("margin_bottom", int(maxf(m.w, 16)))
	match current:
		"title": _title()
		"character": _character(false)
		"forge": _character(true)
		"hearth": _hearth()
		"skills": _skills()
		"gate": _gate()
		"portal": _portal()
		"climb": _climb()
		"pause": _pause()
		"settings": _settings()
		"controls": _controls()
	if not Controls.touch: _focus_first.call_deferred()


func _focus_first() -> void:
	if Controls.pad:
		for b: Button in _host.find_children("*", "Button", true, false):
			if not b.disabled:
				b.grab_focus()
				return


func _header(title: String, back := Callable()) -> VBoxContainer:
	var p := PanelContainer.new()
	_host.add_child(p)
	var v := VBoxContainer.new()
	p.add_child(v)
	var h := HBoxContainer.new()
	v.add_child(h)
	h.add_child(Ui.heading(title))
	var sp := Control.new()
	sp.size_flags_horizontal = SIZE_EXPAND_FILL
	h.add_child(sp)
	h.add_child(Ui.label("%d Embers" % Game.profile.embers, 21, Color(1, 0.75, 0.45), Ui.bold))
	h.add_child(Ui.label("   %d Shards   " % Game.profile.shards, 21, Color(0.62, 0.85, 1.0), Ui.bold))
	h.add_child(Ui.button("Close", back if back.is_valid() else func() -> void: Game.main.close_menu(), Vector2(110, 48)))
	return v


# --- title / pause ---------------------------------------------------------------------------
func _title() -> void:
	var v := VBoxContainer.new()
	v.size_flags_horizontal = SIZE_SHRINK_BEGIN
	v.size_flags_vertical = SIZE_SHRINK_CENTER
	v.custom_minimum_size.x = 420
	_host.add_child(v)
	var t := Ui.label("ETERNAL\nEMBER", 78, Color("ffb35c"), Ui.title_font)
	t.add_theme_constant_override("line_spacing", -18)
	t.add_theme_color_override("font_shadow_color", Color(0.6, 0.12, 0.0, 0.8))
	t.add_theme_constant_override("shadow_offset_y", 4)
	t.add_theme_constant_override("shadow_outline_size", 14)
	v.add_child(t)
	v.add_child(Ui.label("Descend. Burn bright. Fall. Rise again.", 22, Color("d8c7ad")))
	var g := Control.new()
	g.custom_minimum_size.y = 24
	v.add_child(g)
	var fresh: bool = Game.profile.kills == 0
	v.add_child(Ui.button("Begin" if fresh else "Continue   -   Level %d, Floor %d" % [Game.profile.level, Game.profile.max_floor], func() -> void: Game.main.start_game(), Vector2(380, 64)))
	if not fresh:
		v.add_child(_confirm_button("New game", "Erase this save? Tap again", func() -> void:
			Game.reset_profile()
			Game.player.restore()
			refresh()))
	v.add_child(Ui.button("How to fight", func() -> void: open("controls")))
	v.add_child(Ui.button("Settings", func() -> void: open("settings")))
	if not OS.has_feature("mobile") and not OS.has_feature("web"): v.add_child(Ui.button("Quit", func() -> void: get_tree().quit()))


func _confirm_button(text: String, ask: String, fn: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(0, 52)
	b.pressed.connect(func() -> void:
		if b.text == ask: fn.call()
		else: b.text = ask)
	return b


func _center_panel(title: String, w := 460) -> VBoxContainer:
	var p := PanelContainer.new()
	p.size_flags_horizontal = SIZE_SHRINK_CENTER
	p.size_flags_vertical = SIZE_SHRINK_CENTER
	p.custom_minimum_size.x = w
	_host.add_child(p)
	var v := VBoxContainer.new()
	p.add_child(v)
	var h := Ui.heading(title)
	h.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(h)
	return v


func _pause() -> void:
	var v := _center_panel("Paused")
	v.add_child(Ui.button("Resume", func() -> void: Game.main.close_menu(), Vector2(0, 58)))
	v.add_child(Ui.button("Equipment", func() -> void: open("character")))
	v.add_child(Ui.button("How to fight", func() -> void: open("controls")))
	v.add_child(Ui.button("Settings", func() -> void: open("settings")))
	if Game.main.level > 0:
		v.add_child(_confirm_button("Return to the Hearth", "Abandon this floor? Tap again", func() -> void:
			Game.main.close_menu()
			Game.main.go(0)))
	v.add_child(Ui.button("Save and exit to title", func() -> void:
		Game.main.close_menu()
		if Game.main.level > 0: await Game.main.go(0, false)
		Game.main.title()))


func _back() -> void:
	open("title" if Game.main.in_title else "pause")


func _settings() -> void:
	var v := _center_panel("Settings", 860)
	for s: Array in [["Camera sensitivity", "sens", 0.3, 2.5], ["Music", "music", 0.0, 1.0], ["Sound effects", "fx", 0.0, 1.0], ["Screen shake", "shake", 0.0, 1.5]]:
		var h := HBoxContainer.new()
		var l := Ui.label(s[0])
		l.custom_minimum_size.x = 230
		h.add_child(l)
		var sl := HSlider.new()
		sl.min_value = s[2]
		sl.max_value = s[3]
		sl.step = 0.05
		sl.value = Game.setting(s[1])
		sl.size_flags_horizontal = SIZE_EXPAND_FILL
		sl.custom_minimum_size.y = 40
		sl.value_changed.connect(func(x: float) -> void:
			Game.profile.settings[s[1]] = x
			Game.apply_settings())
		h.add_child(sl)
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
	v.add_child(Ui.wrap("Graphics shadows and glow update when you enter the next area.", 16))
	v.add_child(Ui.button("Back", func() -> void:
		Game.save_game()
		_back()))


func _cycle(g: Control, title: String, key: String, vals: Array, names: Array) -> void:
	var b := Button.new()
	b.custom_minimum_size = Vector2(250, 48)
	b.size_flags_horizontal = SIZE_EXPAND_FILL
	var show := func() -> void: b.text = "%s: %s" % [title, names[maxi(0, vals.find(Game.setting(key)))]]
	show.call()
	b.pressed.connect(func() -> void:
		Game.profile.settings[key] = vals[(vals.find(Game.setting(key)) + 1) % vals.size()]
		Game.apply_settings()
		Sfx.play("ui")
		show.call())
	g.add_child(b)


func _controls() -> void:
	var v := _header("How to fight", _back)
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
		g.add_child(Ui.label(r[0], 21, Color("f3c98b"), Ui.bold))
		g.add_child(Ui.label(icons.get(r[0], "") if Controls.touch else r[1], 18, Ui.DIM))
		g.add_child(Ui.wrap(r[2], 19, Ui.TEXT))


# --- hearth / skills ---------------------------------------------------------------------------
func _hearth() -> void:
	var v := _header("The Hearth  -  Level %d" % Game.profile.level)
	var cost := Game.level_cost()
	var can: bool = Game.profile.embers >= cost
	v.add_child(Ui.label("Next level: %d Embers. Each level also grants a skill point (%d unspent)." % [cost, Game.profile.points], 20, Ui.TEXT if can else Color(1, 0.55, 0.45)))
	var h := HBoxContainer.new()
	h.size_flags_vertical = SIZE_EXPAND_FILL
	v.add_child(h)
	var left := VBoxContainer.new()
	left.size_flags_horizontal = SIZE_EXPAND_FILL
	left.size_flags_stretch_ratio = 1.5
	h.add_child(left)
	for a: String in Game.ATTRS:
		var row := HBoxContainer.new()
		left.add_child(row)
		var t := VBoxContainer.new()
		t.add_theme_constant_override("separation", -4)
		t.size_flags_horizontal = SIZE_EXPAND_FILL
		row.add_child(t)
		t.add_child(Ui.label("%s  %d" % [Game.ATTRS[a][0], Game.profile.attrs[a]], 24, Ui.TEXT, Ui.bold))
		t.add_child(Ui.label(Game.ATTRS[a][1], 17, Ui.DIM))
		row.add_child(Ui.button("Raise", func() -> void:
			if Game.level_up(a):
				Sfx.play("levelup")
				Game.player.restore()
				refresh(), Vector2(130, 60), can))
	h.add_child(_stat_panel())
	v.add_child(Ui.button("Skills" + (" (%d points)" % Game.profile.points if Game.profile.points > 0 else ""), func() -> void: open("skills")))


func _stat_panel() -> Control:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", Ui.sb(Color(1, 1, 1, 0.03), Ui.LINE, 1, 8, 14))
	p.custom_minimum_size.x = 300
	var g := GridContainer.new()
	g.columns = 2
	g.add_theme_constant_override("h_separation", 22)
	g.add_theme_constant_override("v_separation", 1)
	p.add_child(g)
	var s: Dictionary = Game.stats
	for r: Array in [["Damage", "%d" % roundi(s.damage)], ["Health", "%d" % roundi(s.hp)], ["Armor", "%d" % roundi(s.armor)], ["Stamina", "%d" % roundi(s.stamina)],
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
	var v := _header("Skills  -  %d points" % Game.profile.points)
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
	p.add_theme_stylebox_override("panel", Ui.sb(Color("1a141c") if rank > 0 else Color("121015"), Ui.EMBER if active and id in Game.profile.slots else Ui.LINE, 1, 8, 12))
	var v := VBoxContainer.new()
	p.add_child(v)
	var h := HBoxContainer.new()
	v.add_child(h)
	if active: h.add_child(ItemCell.icon(id, Color(0.75, 0.88, 1.0) if rank > 0 else Ui.DIM))
	var t := VBoxContainer.new()
	t.add_theme_constant_override("separation", -2)
	t.size_flags_horizontal = SIZE_EXPAND_FILL
	h.add_child(t)
	t.add_child(Ui.label("%s   %d/%d" % [d.name, rank, Skills.MAX_RANK], 21, Ui.TEXT if rank > 0 else Ui.DIM, Ui.bold))
	t.add_child(Ui.wrap(d.desc + ("  %ds cooldown, %d%% damage." % [d.cd, roundi(d.dmg * Skills.rank_mult(maxi(rank, 1)) * 100)] if active else ""), 17))
	var b := HBoxContainer.new()
	v.add_child(b)
	b.add_child(Ui.button("Learn" if rank == 0 else "Rank up", func() -> void:
		if Game.rank_skill(id):
			Sfx.play("levelup", -4.0)
			refresh(), Vector2(120, 46), Game.profile.points > 0 and rank < Skills.MAX_RANK))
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


# --- stairs -------------------------------------------------------------------------------
func _gate() -> void:
	_gate_floor = clampi(_gate_floor, 1, Game.profile.max_floor)
	if not _host.has_meta("init"):
		_host.set_meta("init", true)
		_gate_floor = Game.profile.max_floor
	var v := _center_panel("The Burning Gate", 560)
	var f := _gate_floor
	var h := HBoxContainer.new()
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_child(h)
	h.add_child(Ui.button("-", func() -> void:
		_gate_floor -= 1
		refresh(), Vector2(76, 64), f > 1))
	var l := Ui.label("Floor %d" % f, 34, Ui.EMBER, Ui.title_font)
	l.custom_minimum_size.x = 220
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	h.add_child(l)
	h.add_child(Ui.button("+", func() -> void:
		_gate_floor += 1
		refresh(), Vector2(76, 64), f < Game.profile.max_floor))
	var info: String = Foes.theme(f).name
	if f % 3 == 0: info += "\nBoss: " + Foes.BOSSES[Foes.boss_for(f)].name
	var w := Ui.wrap(info, 21, Ui.TEXT)
	w.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(w)
	var lost: Dictionary = Game.profile.lost
	if not lost.is_empty():
		var ll := Ui.wrap("%d lost Embers burn on floor %d" % [lost.amount, lost.floor], 19, Color(0.45, 1.0, 0.6))
		ll.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(ll)
	v.add_child(Ui.button("Descend", func() -> void:
		Game.main.close_menu()
		_host.remove_meta("init")
		Game.main.go(f), Vector2(0, 66)))
	v.add_child(Ui.button("Stay", func() -> void: Game.main.close_menu()))


func _portal() -> void:
	var v := _center_panel("The Way Opens")
	var n: int = Game.main.level + 1
	v.add_child(Ui.button("Descend to floor %d%s" % [n, "  (BOSS)" if n % 3 == 0 else ""], func() -> void:
		Game.main.close_menu()
		Game.main.go(n), Vector2(0, 66)))
	v.add_child(Ui.button("Return to the Hearth", func() -> void:
		Game.main.close_menu()
		Game.main.go(0), Vector2(0, 58)))
	v.add_child(Ui.button("Not yet", func() -> void: Game.main.close_menu()))


func _climb() -> void:
	var v := _center_panel("The Stair Up")
	v.add_child(_confirm_button("Return to the Hearth", "Abandon this floor? Tap again", func() -> void:
		Game.main.close_menu()
		Game.main.go(0)))
	v.add_child(Ui.button("Stay", func() -> void: Game.main.close_menu()))


# --- equipment / forge ------------------------------------------------------------------------------
func _character(forge: bool) -> void:
	var v := _header("Brannoc's Forge" if forge else "Equipment  -  Level %d" % Game.profile.level)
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
	var bl := Ui.label("Bag  %d / %d" % [Game.profile.bag.size(), Game.BAG_SIZE], 20, Ui.DIM)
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
	det.custom_minimum_size.x = 400
	det.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	h.add_child(det)
	var dv := VBoxContainer.new()
	dv.size_flags_horizontal = SIZE_EXPAND_FILL
	dv.add_theme_constant_override("separation", 6)
	det.add_child(dv)
	if _sel.is_empty():
		dv.add_child(Ui.label("Select an item", 20, Ui.DIM))
		dv.add_child(_stat_panel())
	else: _details(dv, forge)


func _cmp_slot(it: Dictionary) -> String:
	return it.slot if it.slot != "weapon" else Game._best_weapon_slot(it)


func _is_better(it: Dictionary) -> bool:
	return Loot.score(it) > Loot.score(Game.profile.equip.get(_cmp_slot(it), {}))


func _details(v: VBoxContainer, forge: bool) -> void:
	var it := _sel
	var c: Color = Loot.COLORS[it.rarity]
	var n := Ui.wrap(it.name + (" +%d" % it.plus if it.plus > 0 else ""), 25, c)
	n.add_theme_font_override("font", Ui.bold)
	v.add_child(n)
	var kind: String = Loot.WEAPONS[it.cls].name if it.slot == "weapon" else (str(it.cls).capitalize() + " " + Loot.SLOT_NAMES[it.slot] if it.cls != "" else Loot.SLOT_NAMES[it.slot])
	v.add_child(Ui.label("%s %s   -   item level %d" % [Loot.RARITY[it.rarity], kind, it.ilvl], 17, Ui.DIM))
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
				h.add_child(Ui.label(("%+.1f%%" % (d * 100.0)) if Loot.STATS[k][3] else "%+d" % roundi(d), 18, Color(0.45, 0.95, 0.5) if d > 0 else Color(1, 0.45, 0.4), Ui.bold))
	for k: String in os:
		if not st.has(k): v.add_child(Ui.label("Loses " + Loot.fmt(k, os[k]).trim_prefix("+"), 17, Color(1, 0.45, 0.4)))
	if it.power != "": v.add_child(Ui.wrap("%s: %s" % [Loot.POWERS[it.power].name, Loot.POWERS[it.power].desc], 19, c))
	if it.set != "":
		var s: Dictionary = Loot.SETS[it.set]
		var cnt := Game.set_count(it.set)
		v.add_child(Ui.label("%s  (%d worn)" % [s.name, cnt], 19, c, Ui.bold))
		v.add_child(Ui.wrap("2 pieces: " + s[2], 17, c if cnt >= 2 else Ui.DIM))
		v.add_child(Ui.wrap("4 pieces: " + s[4], 17, c if cnt >= 4 else Ui.DIM))
	if forge: _forge(v, it)
	elif other.has("name"): v.add_child(Ui.wrap("Compared with %s" % other.name, 15))


func _equip(it: Dictionary, slot: String) -> void:
	Game.equip_item(it, slot)
	Sfx.play("block", -6.0)
	_sel = {}
	refresh()


func _forge(v: VBoxContainer, it: Dictionary) -> void:
	v.add_child(HSeparator.new())
	if it.plus < Loot.MAX_PLUS:
		var c := Loot.upgrade_cost(it)
		v.add_child(Ui.button("Temper to +%d\n%d Embers, %d Shards" % [it.plus + 1, c.embers, c.shards], func() -> void:
			if Game.upgrade(it):
				Sfx.play("upgrade")
				refresh(), Vector2(0, 72), Game.can_pay(c)))
	else: v.add_child(Ui.label("Fully tempered", 19, Ui.EMBER))
	if it.affixes.size() > 0:
		var c := Loot.reroll_cost(it)
		v.add_child(Ui.label("Reforge one property: %d Embers, %d Shards" % [c.embers, c.shards], 17, Ui.DIM))
		for i: int in it.affixes.size():
			v.add_child(Ui.button("Reforge  " + Loot.fmt(it.affixes[i][0], it.affixes[i][1]), func() -> void:
				if Game.reroll(it, i):
					Sfx.play("upgrade", 0.0, 0.0, 1.2)
					refresh(), Vector2(0, 46), Game.can_pay(c)))

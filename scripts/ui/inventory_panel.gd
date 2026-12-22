class_name InventoryPanel
extends CanvasLayer
## Bag, equipment, upgrades, salvage, set bonuses and attribute points.
## Opening it pauses the game. Works with mouse, touch and gamepad focus.

var root: Control
var equip_buttons := {}  # slot -> Button
var bag_list: ItemList
var bag_title: Label
var details: RichTextLabel
var char_label: RichTextLabel
var sets_label: RichTextLabel
var equip_btn: Button
var upgrade_btn: Button
var salvage_btn: Button
var reset_btn: Button
var attr_buttons := {}
var selected: Item = null
var _bag_items: Array[Item] = []
var _reset_armed := false


func _ready() -> void:
	layer = 10
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build()
	root.visible = false
	GameState.inventory.changed.connect(_refresh)


func is_open() -> bool:
	return root.visible


func toggle() -> void:
	if is_open():
		close()
	else:
		open()


func open() -> void:
	root.visible = true
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	# Inventory may have been replaced by a load; re-bind.
	if not GameState.inventory.changed.is_connected(_refresh):
		GameState.inventory.changed.connect(_refresh)
	selected = null
	_reset_armed = false
	reset_btn.text = "Reset progress"
	_refresh()
	bag_list.grab_focus()
	Events.inventory_toggled.emit(true)


func close() -> void:
	root.visible = false
	get_tree().paused = false
	Events.stats_changed.emit()
	GameState.save_game()
	Events.inventory_toggled.emit(false)


func _build() -> void:
	root = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(root)
	var theme := Theme.new()
	theme.default_font_size = 20
	root.theme = theme

	var bg := ColorRect.new()
	bg.color = Color(0.05, 0.03, 0.03, 0.92)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(bg)

	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 24)
	root.add_child(margin)
	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 20)
	margin.add_child(cols)

	# Column 1: equipment + character
	var c1 := VBoxContainer.new()
	c1.custom_minimum_size = Vector2(320, 0)
	cols.add_child(c1)
	c1.add_child(_title("Equipped"))
	for s in Item.SLOT_NAMES.size():
		var b := Button.new()
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.custom_minimum_size = Vector2(0, 40)
		b.clip_text = true
		b.pressed.connect(_select_equipped.bind(s))
		c1.add_child(b)
		equip_buttons[s] = b
	c1.add_child(_title("Character"))
	for a in Progression.ATTRIBUTES:
		var row := HBoxContainer.new()
		var lbl := Label.new()
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(lbl)
		var plus := Button.new()
		plus.text = " + "
		plus.custom_minimum_size = Vector2(48, 40)
		plus.pressed.connect(_spend.bind(a))
		row.add_child(plus)
		c1.add_child(row)
		attr_buttons[a] = {"label": lbl, "button": plus}
	char_label = RichTextLabel.new()
	char_label.bbcode_enabled = true
	char_label.fit_content = true
	char_label.size_flags_vertical = Control.SIZE_EXPAND_FILL
	c1.add_child(char_label)

	# Column 2: bag
	var c2 := VBoxContainer.new()
	c2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cols.add_child(c2)
	bag_title = _title("Bag")
	c2.add_child(bag_title)
	bag_list = ItemList.new()
	bag_list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	bag_list.item_selected.connect(_select_bag)
	c2.add_child(bag_list)
	var bag_actions := HBoxContainer.new()
	c2.add_child(bag_actions)
	var s1 := Button.new()
	s1.text = "Salvage Common"
	s1.pressed.connect(func() -> void: _salvage_all(Rarity.Tier.COMMON))
	bag_actions.add_child(s1)
	var s2 := Button.new()
	s2.text = "Salvage up to Rare"
	s2.pressed.connect(func() -> void: _salvage_all(Rarity.Tier.RARE))
	bag_actions.add_child(s2)

	# Column 3: details + actions + sets
	var c3 := VBoxContainer.new()
	c3.custom_minimum_size = Vector2(380, 0)
	cols.add_child(c3)
	c3.add_child(_title("Details"))
	details = RichTextLabel.new()
	details.bbcode_enabled = true
	details.custom_minimum_size = Vector2(0, 260)
	details.size_flags_vertical = Control.SIZE_EXPAND_FILL
	c3.add_child(details)
	var actions := HBoxContainer.new()
	c3.add_child(actions)
	equip_btn = _action_button("Equip", _on_equip)
	actions.add_child(equip_btn)
	upgrade_btn = _action_button("Upgrade", _on_upgrade)
	actions.add_child(upgrade_btn)
	salvage_btn = _action_button("Salvage", _on_salvage)
	actions.add_child(salvage_btn)
	c3.add_child(_title("Sets"))
	sets_label = RichTextLabel.new()
	sets_label.bbcode_enabled = true
	sets_label.custom_minimum_size = Vector2(0, 150)
	c3.add_child(sets_label)
	var bottom := HBoxContainer.new()
	c3.add_child(bottom)
	reset_btn = _action_button("Reset progress", _on_reset)
	bottom.add_child(reset_btn)
	var close_btn := _action_button("Resume", close)
	close_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bottom.add_child(close_btn)


func _title(t: String) -> Label:
	var l := Label.new()
	l.text = t
	l.add_theme_font_size_override("font_size", 26)
	l.add_theme_color_override("font_color", Color(1, 0.6, 0.2))
	return l


func _action_button(text: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(110, 52)
	b.pressed.connect(cb)
	return b


func _unhandled_input(event: InputEvent) -> void:
	if not is_open():
		return
	if event.is_action_pressed("inventory") or event.is_action_pressed("pause") or event.is_action_pressed("ui_cancel"):
		close()
		get_viewport().set_input_as_handled()


# ------------------------------------------------------------------ refresh

func _refresh() -> void:
	if root == null or not root.visible:
		return
	var inv := GameState.inventory
	for s in equip_buttons:
		var b: Button = equip_buttons[s]
		var it: Item = inv.equipped.get(s)
		b.text = "%s: %s" % [Item.slot_name(s), it.display_name() if it else "(empty)"]
		b.add_theme_color_override("font_color", it.color() if it else Color(0.5, 0.5, 0.5))
	_bag_items = inv.items.duplicate()
	_bag_items.sort_custom(func(a: Item, b: Item) -> bool:
		if a.rarity != b.rarity:
			return a.rarity > b.rarity
		return a.power_score() > b.power_score())
	bag_list.clear()
	for it in _bag_items:
		var idx := bag_list.add_item("%s  [%s, ilvl %d]" % [it.display_name(), Item.slot_name(it.slot), it.item_level])
		bag_list.set_item_custom_fg_color(idx, it.color())
		if it == selected:
			bag_list.select(idx)
	bag_title.text = "Bag  %d/%d     Ember Shards %d" % [inv.items.size(), Inventory.CAPACITY, inv.ember_shards]
	_refresh_character()
	_refresh_sets()
	_refresh_details()


func _refresh_character() -> void:
	var prog := GameState.progression
	var st := GameState.player_stats()
	for a in attr_buttons:
		var row: Dictionary = attr_buttons[a]
		(row["label"] as Label).text = "%s  %d" % [a.capitalize(), int(st[a])]
		(row["button"] as Button).disabled = prog.unspent_points <= 0
	char_label.text = "Level %d   XP %d/%d   Points %d\nHP %d   Stamina %d\nDamage %d x%.2f   Armor %d (%d%% DR)\nCrit %d%% x%.2f   Atk speed %d%%\nMagic find +%d%%   Best wave %d" % [
		prog.level, prog.xp, Progression.xp_to_next(prog.level), prog.unspent_points,
		int(st["max_hp"]), int(st["max_stamina"]),
		int(st["damage"]), float(st["damage_mult"]), int(st["armor"]), roundi(float(st["damage_reduction"]) * 100.0),
		roundi(float(st["crit_chance"]) * 100.0), float(st["crit_mult"]), roundi(float(st["attack_speed"]) * 100.0),
		roundi(float(st["magic_find"]) * 100.0), GameState.best_wave,
	]


func _refresh_sets() -> void:
	var counts := ItemSets.count_pieces(GameState.inventory.equipped)
	var lines: Array[String] = []
	for set_id in ItemSets.ids():
		var worn := int(counts.get(set_id, 0))
		var owned := worn
		for it in GameState.inventory.items:
			if it.set_id == set_id:
				owned += 1
		if owned == 0:
			continue
		for l in ItemSets.describe(set_id, worn):
			lines.append(l)
	sets_label.text = "\n".join(lines) if not lines.is_empty() else "[color=gray]No set items yet. Elites and bosses drop them.[/color]"


func _refresh_details() -> void:
	var inv := GameState.inventory
	if selected == null:
		details.text = "[color=gray]Select an item.[/color]"
		equip_btn.disabled = true
		upgrade_btn.disabled = true
		salvage_btn.disabled = true
		return
	var it := selected
	var lines: Array[String] = []
	lines.append("[color=#%s][b]%s[/b][/color]" % [it.color().to_html(false), it.display_name()])
	lines.append("%s %s   Item level %d" % [Rarity.name_of(it.rarity), Item.slot_name(it.slot), it.item_level])
	if it.set_id != "":
		lines.append("[color=#%s]Set: %s[/color]" % [Rarity.color_of(Rarity.Tier.SET).to_html(false), ItemSets.display_name(it.set_id)])
	var totals := it.total_stats()
	for k in totals:
		lines.append(Item.format_stat(k, float(totals[k])))
	lines.append("Upgrade %d/%d" % [it.upgrade_level, it.max_upgrade()])
	var equipped_now: Item = inv.equipped.get(it.slot)
	if equipped_now and equipped_now != it:
		var diff := it.power_score() - equipped_now.power_score()
		var col := "66ff66" if diff >= 0.0 else "ff6666"
		lines.append("[color=#%s]Power %+d vs %s[/color]" % [col, roundi(diff), equipped_now.display_name()])
	details.text = "\n".join(lines)
	var in_bag := inv.items.has(it)
	equip_btn.disabled = not in_bag
	equip_btn.text = "Equip" if in_bag else "Equipped"
	salvage_btn.disabled = not in_bag
	upgrade_btn.disabled = not it.can_upgrade() or inv.ember_shards < it.upgrade_cost()
	upgrade_btn.text = "Upgrade (%d)" % it.upgrade_cost() if it.can_upgrade() else "Max"


# ------------------------------------------------------------------ actions

func _select_bag(idx: int) -> void:
	if idx >= 0 and idx < _bag_items.size():
		selected = _bag_items[idx]
		_refresh_details()


func _select_equipped(slot: int) -> void:
	selected = GameState.inventory.equipped.get(slot)
	bag_list.deselect_all()
	_refresh_details()


func _on_equip() -> void:
	if selected:
		GameState.inventory.equip(selected)
		Events.stats_changed.emit()


func _on_upgrade() -> void:
	if selected and GameState.inventory.upgrade(selected):
		Events.stats_changed.emit()


func _on_salvage() -> void:
	if selected:
		GameState.inventory.salvage(selected)
		selected = null
		_refresh()


func _salvage_all(max_rarity: int) -> void:
	GameState.inventory.salvage_up_to(max_rarity)
	if selected and not GameState.inventory.items.has(selected) and not GameState.inventory.is_equipped(selected):
		selected = null
	_refresh()


func _spend(attr: String) -> void:
	if GameState.progression.spend_point(attr):
		Events.stats_changed.emit()
		_refresh()


func _on_reset() -> void:
	if not _reset_armed:
		_reset_armed = true
		reset_btn.text = "Tap again to reset"
		return
	GameState.delete_save()
	GameState.new_game()
	GameState.inventory.changed.connect(_refresh)
	close()
	get_tree().reload_current_scene()

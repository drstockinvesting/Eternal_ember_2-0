class_name Hud
extends CanvasLayer
## In-game HUD: health, stamina, XP, wave, style rank, combo counter,
## lock-on reticle, toasts and the death screen. Built in code.

signal respawn_requested
signal menu_requested

var player: Node3D = null
var camera: Camera3D = null

var hp_bar: ProgressBar
var stamina_bar: ProgressBar
var xp_bar: ProgressBar
var level_label: Label
var wave_label: Label
var style_rank: Label
var style_title: Label
var style_bar: ProgressBar
var combo_label: Label
var skill_label: Label
var hint_label: Label
var toast_box: VBoxContainer
var reticle: Control
var death_panel: Control
var death_label: Label
var _hint_time := 18.0
var _last_rank := 0


func _ready() -> void:
	layer = 5
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	# Top-left vitals
	var vitals := VBoxContainer.new()
	vitals.position = Vector2(24, 20)
	vitals.custom_minimum_size = Vector2(340, 0)
	vitals.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(vitals)
	level_label = _label("Lv 1", 22)
	vitals.add_child(level_label)
	hp_bar = _bar(Color(0.8, 0.12, 0.1), Vector2(340, 22))
	vitals.add_child(hp_bar)
	stamina_bar = _bar(Color(0.25, 0.75, 0.3), Vector2(280, 12))
	vitals.add_child(stamina_bar)
	skill_label = _label("", 18)
	vitals.add_child(skill_label)

	# Top-center wave
	wave_label = _label("", 28)
	wave_label.set_anchors_preset(Control.PRESET_CENTER_TOP)
	wave_label.position = Vector2(-150, 18)
	wave_label.custom_minimum_size = Vector2(300, 0)
	wave_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	root.add_child(wave_label)

	# Toasts under the wave label
	toast_box = VBoxContainer.new()
	toast_box.set_anchors_preset(Control.PRESET_CENTER_TOP)
	toast_box.position = Vector2(-300, 64)
	toast_box.custom_minimum_size = Vector2(600, 0)
	toast_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(toast_box)

	# Right side style meter
	var style_box := VBoxContainer.new()
	style_box.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	style_box.position = Vector2(-230, 110)
	style_box.custom_minimum_size = Vector2(200, 0)
	style_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(style_box)
	style_rank = _label("D", 64)
	style_rank.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	style_box.add_child(style_rank)
	style_title = _label("", 18)
	style_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	style_box.add_child(style_title)
	style_bar = _bar(Color(1, 0.55, 0.1), Vector2(200, 8))
	style_box.add_child(style_bar)
	combo_label = _label("", 30)
	combo_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	style_box.add_child(combo_label)

	# Menu button (top right) for touch and mouse
	var menu_btn := Button.new()
	menu_btn.text = "Bag"
	menu_btn.custom_minimum_size = Vector2(110, 56)
	menu_btn.add_theme_font_size_override("font_size", 22)
	menu_btn.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	menu_btn.position = Vector2(-134, 20)
	menu_btn.focus_mode = Control.FOCUS_NONE
	menu_btn.pressed.connect(func() -> void: menu_requested.emit())
	root.add_child(menu_btn)

	# Bottom XP bar
	xp_bar = _bar(Color(0.6, 0.35, 1.0), Vector2(0, 6))
	xp_bar.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	xp_bar.offset_top = -6
	root.add_child(xp_bar)

	# Controls hint
	hint_label = _label("WASD move   Mouse look   LMB light   RMB heavy   Space dodge   Shift block/parry   F lock-on   E skill   I bag", 16)
	hint_label.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	hint_label.position = Vector2(24, -40)
	hint_label.modulate = Color(1, 1, 1, 0.7)
	if DisplayServer.is_touchscreen_available() or OS.has_feature("mobile"):
		hint_label.visible = false
	root.add_child(hint_label)

	# Lock-on reticle
	reticle = Reticle.new()
	reticle.visible = false
	root.add_child(reticle)

	# Death screen
	death_panel = ColorRect.new()
	(death_panel as ColorRect).color = Color(0, 0, 0, 0.6)
	death_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	death_panel.visible = false
	root.add_child(death_panel)
	var dv := VBoxContainer.new()
	dv.set_anchors_preset(Control.PRESET_CENTER)
	dv.position = Vector2(-220, -100)
	dv.custom_minimum_size = Vector2(440, 0)
	death_panel.add_child(dv)
	death_label = _label("YOU DIED", 72)
	death_label.add_theme_color_override("font_color", Color(0.8, 0.1, 0.1))
	death_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	dv.add_child(death_label)
	var sub := _label("Your Ember Shards stay where you fell. Reclaim them.", 18)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.autowrap_mode = TextServer.AUTOWRAP_WORD
	dv.add_child(sub)
	var rise := Button.new()
	rise.text = "Rise Again"
	rise.custom_minimum_size = Vector2(0, 64)
	rise.add_theme_font_size_override("font_size", 28)
	rise.pressed.connect(func() -> void:
		death_panel.visible = false
		respawn_requested.emit())
	dv.add_child(rise)

	Events.message.connect(show_toast)
	Events.wave_started.connect(func(w: int) -> void:
		show_toast("Wave %d%s" % [w, "  BOSS" if EnemyArchetypes.is_boss_wave(w) else ""], Color(1, 0.5, 0.2)))
	Events.wave_cleared.connect(func(w: int) -> void: show_toast("Wave %d cleared" % w, Color(0.6, 1, 0.6)))
	Events.level_up.connect(func(l: int) -> void: show_toast("Level %d! Open the Bag to spend points" % l, Color(0.75, 0.5, 1.0)))
	Events.parry_success.connect(func() -> void: show_toast("PARRY", Color(1, 0.85, 0.2)))
	Events.perfect_dodge.connect(func() -> void: show_toast("Perfect dodge", Color(0.5, 0.9, 1.0)))
	Events.loot_picked.connect(func(it: Item) -> void: show_toast("+ " + it.display_name(), it.color()))
	Events.player_died.connect(func() -> void:
		await get_tree().create_timer(1.2).timeout
		death_panel.visible = true)


func _label(text: String, size: int) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_outline_color", Color.BLACK)
	l.add_theme_constant_override("outline_size", 6)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


func _bar(color: Color, size: Vector2) -> ProgressBar:
	var b := ProgressBar.new()
	b.custom_minimum_size = size
	b.show_percentage = false
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0, 0, 0, 0.55)
	bg.set_corner_radius_all(3)
	var fg := StyleBoxFlat.new()
	fg.bg_color = color
	fg.set_corner_radius_all(3)
	b.add_theme_stylebox_override("background", bg)
	b.add_theme_stylebox_override("fill", fg)
	return b


func show_toast(text: String, color: Color = Color.WHITE) -> void:
	var l := _label(text, 24)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_color_override("font_color", color)
	toast_box.add_child(l)
	while toast_box.get_child_count() > 5:
		toast_box.get_child(0).queue_free()
		toast_box.remove_child(toast_box.get_child(0))
	var t := l.create_tween()
	t.tween_interval(2.0)
	t.tween_property(l, "modulate:a", 0.0, 0.6)
	t.tween_callback(l.queue_free)


func _process(delta: float) -> void:
	if player == null:
		return
	hp_bar.max_value = player.max_hp()
	hp_bar.value = player.hp
	stamina_bar.max_value = player.max_stamina()
	stamina_bar.value = player.stamina
	var prog := GameState.progression
	xp_bar.max_value = Progression.xp_to_next(prog.level)
	xp_bar.value = prog.xp
	var pts := "   +%d points" % prog.unspent_points if prog.unspent_points > 0 else ""
	level_label.text = "Lv %d   Shards %d%s" % [prog.level, GameState.inventory.ember_shards, pts]
	skill_label.text = "Ember Nova ready" if player.skill_cooldown <= 0.0 else "Ember Nova %.1fs" % player.skill_cooldown
	var w := GameState.current_wave
	wave_label.text = ("Wave %d   Foes %d" % [w, get_tree().get_nodes_in_group("enemies").size()]) if w > 0 else "Prepare yourself"
	var style := GameState.style
	var r := style.rank()
	style_rank.text = style.rank_name()
	style_title.text = style.rank_title() if style.points > 1.0 else ""
	style_bar.value = style.rank_progress() * 100.0
	style_rank.modulate = Color(1, 1, 1, clampf(0.35 + style.points / 200.0, 0.35, 1.0))
	if r > _last_rank:
		var t := style_rank.create_tween()
		style_rank.pivot_offset = style_rank.size * 0.5
		style_rank.scale = Vector2(1.5, 1.5)
		t.tween_property(style_rank, "scale", Vector2.ONE, 0.25)
	_last_rank = r
	combo_label.text = "%d HITS" % player.combo_count if player.combo_count >= 3 else ""
	_hint_time -= delta
	if _hint_time < 0.0 and hint_label.visible:
		hint_label.modulate.a = maxf(0.0, hint_label.modulate.a - delta)
	_update_reticle()


func _update_reticle() -> void:
	var lt = player.get("lock_target")
	if lt == null or not is_instance_valid(lt) or camera == null:
		reticle.visible = false
		return
	var p: Vector3 = (lt as Node3D).global_position + Vector3(0, 1.2, 0)
	if camera.is_position_behind(p):
		reticle.visible = false
		return
	reticle.visible = true
	reticle.position = camera.unproject_position(p) - reticle.size * 0.5


class Reticle:
	extends Control

	func _init() -> void:
		size = Vector2(48, 48)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _process(_d: float) -> void:
		queue_redraw()

	func _draw() -> void:
		var c := size * 0.5
		var r := 18.0 + sin(Time.get_ticks_msec() * 0.008) * 3.0
		draw_arc(c, r, 0.0, TAU, 32, Color(1, 0.4, 0.1), 3.0)
		draw_circle(c, 3.0, Color(1, 0.6, 0.2))

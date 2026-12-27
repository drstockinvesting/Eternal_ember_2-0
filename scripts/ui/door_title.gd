class_name DoorTitle
extends Control
## Title screen and main menu: a sealed stone door with the ember shard set in it and the name cut into the lintel.
## Opens on "Tap to start"; a tap wakes the seal, the door parts, and the menu stands in the doorway.
## Menus owns it: it is made when the title opens and freed when play starts, so its art leaves memory.

signal menu_opened

const DIR := "res://assets/title/"
const FACE := preload("res://assets/fonts/cinzel-latin-600-normal.woff2")
const RISE := 3.3            ## seconds from the tap to the open door
const SHOW := 0.86           ## how far through that the menu starts to appear
const HALF_NAME := 0.955     ## half the width the carved name needs, in screen heights
const TEXT := Color("eadfcd")
const LIT := Color("ffe2b4")
const GLOW := Color(1.0, 0.48, 0.12, 0.30)

var quiet := false:          ## true while Settings or How to fight is open over the door
	set(v):
		quiet = v
		_menu.visible = _m > SHOW and not quiet
var entries: Array = []      ## [text, small text, Callable, text that asks for a second tap]

var _view := SubViewport.new()
var _pic := ColorRect.new()
var _mat := ShaderMaterial.new()
var _show := TextureRect.new()
var _tap := Label.new()
var _menu := Control.new()
var _items: Array[Entry] = []
var _open := false
var _m := 0.0
var _t := 12.0
var _fit := 1.0
var _scale := 1.0
var _slow := 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_STOP
	_mat.shader = load("res://shaders/door_title.gdshader")
	for n: String in ["leaf.jpg", "frame.jpg", "hall.jpg", "mask.png"]:
		_mat.set_shader_parameter(n.get_basename() + "_tex", _art(n))
	# drawn into its own picture so slower phones can draw it smaller; the text stays sharp
	_pic.material = _mat
	_pic.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_view.disable_3d = true
	_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_view.add_child(_pic)
	add_child(_view)
	_show.texture = _view.get_texture()
	_show.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_show.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_show.stretch_mode = TextureRect.STRETCH_SCALE
	_show.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_show)
	_tap.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_tap.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_tap.mouse_filter = MOUSE_FILTER_IGNORE
	_tap.modulate.a = 0.0
	add_child(_tap)
	_menu.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_menu.mouse_filter = MOUSE_FILTER_IGNORE
	_menu.visible = false
	_menu.modulate.a = 0.0
	add_child(_menu)
	get_tree().root.disable_3d = true       # nothing of the world shows behind the door
	resized.connect(_layout)
	Controls.device_changed.connect(_layout)
	_layout()


func _exit_tree() -> void:
	get_tree().root.disable_3d = false


## The art is kept as the original small files: lossy import formats would smear the packed light channels.
static func _art(n: String) -> ImageTexture:
	var b := FileAccess.get_file_as_bytes(DIR + n)
	var im := Image.new()
	var err := im.load_png_from_buffer(b) if n.ends_with(".png") else im.load_jpg_from_buffer(b)
	if err != OK:
		push_error("Title art missing: " + n)
		im = Image.create(4, 4, false, Image.FORMAT_RGBA8)
	im.generate_mipmaps()
	return ImageTexture.create_from_image(im)


# --- text -----------------------------------------------------------------------------------
static func _style(l: Label, px: float, spacing: float, color: Color) -> void:
	var f := FontVariation.new()
	f.base_font = FACE
	f.spacing_glyph = int(round(px * spacing))
	l.add_theme_font_override("font", f)
	l.add_theme_font_size_override("font_size", int(round(px)))
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.55))
	l.add_theme_constant_override("shadow_offset_x", 0)
	l.add_theme_constant_override("shadow_offset_y", int(round(px * 0.06)))
	l.add_theme_constant_override("shadow_outline_size", int(round(px * 0.28)))


func _layout() -> void:
	if size.y < 1.0: return
	var u := size.y / 100.0                 # one hundredth of the screen height
	var safe := Ui.safe_margins(size)
	_fit = minf(1.0, size.x / size.y * 0.5 / HALF_NAME)
	_mat.set_shader_parameter("fit", _fit)
	_tap.text = "Tap to start" if Controls.touch else "Press any button"
	_style(_tap, 4.7 * u, 0.16, TEXT)
	_tap.position = Vector2(0, size.y - maxf(12.0 * u, safe.w + 7.5 * u))
	_tap.size = Vector2(size.x, 7.0 * u)
	_build(u, safe)
	_resize_view()


func _build(u: float, safe: Vector4) -> void:
	var had := _items.find_custom(func(e: Entry) -> bool: return e.has_focus())
	for c in _menu.get_children():
		_menu.remove_child(c)
		c.queue_free()
	_items.clear()
	# one column in the doorway, closer together when there are more entries or less room
	var top := (50.0 - 11.0 * _fit) * u
	var room := size.y - maxf(4.0 * u, safe.w + 1.0 * u) - top
	var k := minf(1.0, room / ((17.0 + 12.2 * (entries.size() - 1)) * u))
	for i in entries.size():
		var e := Entry.new()
		e.setup(entries[i], u, i == 0, (17.0 if i == 0 else 12.2) * u * k)
		_menu.add_child(e)
		e.resized_words.connect(func() -> void: e.position.x = (size.x - e.size.x) * 0.5)
		e.position = Vector2((size.x - e.size.x) * 0.5, top)
		top += e.size.y
		_items.append(e)
	if _items.is_empty(): return
	for i in _items.size():                 # a stick or arrow keys go round the entries in order
		var e := _items[i]
		var prev := e.get_path_to(_items[wrapi(i - 1, 0, _items.size())])
		var next := e.get_path_to(_items[(i + 1) % _items.size()])
		e.focus_neighbor_left = prev
		e.focus_neighbor_top = prev
		e.focus_neighbor_right = next
		e.focus_neighbor_bottom = next
	_mark(maxi(had, 0))
	if had >= 0 or (_open and not Controls.touch): _items[maxi(had, 0)].grab_focus.call_deferred()


func _mark(i: int) -> void:
	for k in _items.size(): _items[k].lit = k == i


## Entries changed (a save was erased, or the title is opened again).
func set_entries(a: Array) -> void:
	entries = a
	if is_inside_tree(): _layout()


# --- flow -----------------------------------------------------------------------------------
func open_menu(at_once := false) -> void:
	if _open: return
	_open = true
	if at_once: _m = 1.0
	else: Sfx.play("ignite", -8.0)
	if not Controls.touch and not _items.is_empty(): _items[0].grab_focus.call_deferred()
	menu_opened.emit()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and not _open:
		accept_event()
		open_menu()


func _unhandled_input(event: InputEvent) -> void:
	if _open or not is_visible_in_tree(): return
	if (event is InputEventKey or event is InputEventJoypadButton) and event.is_pressed() and not event.is_echo():
		get_viewport().set_input_as_handled()
		open_menu()


func _process(dt: float) -> void:
	_t += dt
	_m = clampf(_m + (dt / RISE if _open else 0.0), 0.0, 1.0)
	_mat.set_shader_parameter("time_s", _t)
	_mat.set_shader_parameter("menu", _m)
	_mat.set_shader_parameter("pulse", 1.0 + 0.13 * sin(_t * 1.25) + 0.05 * sin(_t * 3.7 + 1.0) + (0.5 * sin(PI * _m) if _m < 1.0 else 0.0))
	# the prompt breathes: 3.4 seconds from dark to dark
	_tap.modulate.a = move_toward(_tap.modulate.a, 0.0, dt * 4.0) if _open else (0.5 - 0.5 * cos((_t - 12.0) * TAU / 3.4)) * 0.92
	_menu.modulate.a = smoothstep(SHOW, 1.0, _m)
	_menu.visible = _m > SHOW and not quiet
	_pace(dt)


# --- drawing size: full on fast devices, smaller steps when frames run late --------------------
func _resize_view() -> void:
	var px := Vector2(get_window().size) * size / get_viewport_rect().size
	var cap: float = [1100.0, 1700.0, 2130.0][int(Game.setting("quality"))]
	var k := minf(1.0, cap / maxf(px.x, 1.0)) * _scale
	_view.size = Vector2i((px * k).round()).max(Vector2i(16, 16))
	_mat.set_shader_parameter("res", Vector2(_view.size))


func _pace(dt: float) -> void:
	_slow = clampf(_slow + (1.0 if dt > 0.022 else -0.5), 0.0, 40.0)
	if _slow >= 40.0 and _scale > 0.45 and _t > 14.0:
		_slow = 0.0
		_scale *= 0.82
		_resize_view()


## A menu entry with no box: the lit one glows and has a sliver of the shard on each side.
class Entry extends Button:
	signal resized_words

	var lit := false:
		set(v):
			lit = v
			_shown = clampf(_shown, 0.0, 1.0)
			set_process(true)
	var _shown := 0.0
	var _l := Label.new()
	var _s := Label.new()
	var _u := 1.0
	var _tall := 1.0
	var _ask := ""
	var _asked := 0.0
	var _fn: Callable

	func setup(d: Array, u: float, main: bool, tall: float) -> void:
		_u = u
		_tall = tall
		_fn = d[2]
		_ask = d[3] if d.size() > 3 else ""
		text = d[0]                                     # kept for screen readers and focus; drawn by the labels
		for k: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]: add_theme_color_override(k, Color.TRANSPARENT)
		for k: String in ["normal", "hover", "pressed", "focus"]: add_theme_stylebox_override(k, StyleBoxEmpty.new())
		add_theme_font_size_override("font_size", 1)
		var px := (6.4 if main else 4.8) * u
		for l: Label in [_l, _s]:
			l.mouse_filter = Control.MOUSE_FILTER_IGNORE
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			add_child(l)
		DoorTitle._style(_l, px, 0.05, DoorTitle.TEXT)
		DoorTitle._style(_s, 3.7 * u, 0.10, DoorTitle.TEXT)
		_l.text = d[0]
		_s.text = d[1]
		_s.visible = d[1] != ""
		_fit(main)
		pressed.connect(_press)
		mouse_entered.connect(_take)
		focus_entered.connect(_take)
		button_down.connect(_take)

	static func _wide(l: Label) -> float:
		return l.get_theme_font("font").get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, l.get_theme_font_size("font_size")).x

	func _fit(main: bool) -> void:
		size = Vector2(maxf(_wide(_l), _wide(_s) if _s.visible else 0.0) + (14.0 if main else 9.0) * _u, _tall)
		_l.size = Vector2(size.x, size.y * (0.66 if _s.visible else 1.0))
		_s.position = Vector2(0, size.y * 0.62)
		_s.size = Vector2(size.x, size.y * 0.30)

	func _take() -> void:
		for e in get_parent().get_children(): if e is Entry: e.lit = e == self

	func _press() -> void:
		Sfx.play("ui")
		if _ask != "" and _asked <= 0.0:
			_say(_ask)
			_asked = 3.0
			set_process(true)
			return
		_fn.call()

	func _say(t: String) -> void:
		_l.text = t
		_fit(false)
		resized_words.emit()

	func _process(dt: float) -> void:
		if _asked > 0.0:
			_asked -= dt
			if _asked <= 0.0: _say(text)
		_shown = move_toward(_shown, 1.0 if lit else 0.0, dt * 4.5)
		modulate.a = lerpf(0.86, 1.0, _shown)
		var c := DoorTitle.TEXT.lerp(DoorTitle.LIT, _shown)
		var g := Color(0, 0, 0, 0.55).lerp(DoorTitle.GLOW, _shown)
		for l: Label in [_l, _s]:
			l.add_theme_color_override("font_color", c)
			l.add_theme_color_override("font_shadow_color", g)
		queue_redraw()
		if _asked <= 0.0 and is_equal_approx(_shown, 1.0 if lit else 0.0): set_process(false)

	func _draw() -> void:
		if _shown <= 0.0: return
		for side: float in [-1.0, 1.0]:
			var at := Vector2(size.x * 0.5 + side * (size.x * 0.5 - (1.4 - 1.6 * (1.0 - _shown)) * _u), size.y * 0.5)
			var q := func(x: float, y: float) -> Vector2: return at + Vector2((x - 0.5) * 2.1, (y - 0.5) * 5.6) * _u
			var a := _shown
			draw_circle(at, 4.6 * _u, Color(1.0, 0.45, 0.1, 0.07 * a))
			draw_circle(at, 2.8 * _u, Color(1.0, 0.45, 0.1, 0.09 * a))
			var top: Vector2 = q.call(0.45, 0.0)
			var tip: Vector2 = q.call(0.50, 1.0)
			var mid: Vector2 = q.call(0.52, 0.34)
			draw_colored_polygon(PackedVector2Array([top, mid, tip, q.call(0.08, 0.66), q.call(0.0, 0.26)]), Color(1.0, 0.72, 0.34, a))
			draw_colored_polygon(PackedVector2Array([top, q.call(1.0, 0.30), mid]), Color(1.0, 0.55, 0.16, a))
			draw_colored_polygon(PackedVector2Array([mid, q.call(1.0, 0.30), q.call(0.82, 0.74), tip]), Color(0.78, 0.22, 0.04, a))

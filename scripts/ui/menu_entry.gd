class_name MenuEntry
extends Button
## A menu entry with no box: the lit one glows and has a sliver of the ember shard on each side.
## Used by the title menu and by the short in-game menus. `u` is one hundredth of the screen height.

const FACE := preload("res://assets/fonts/cinzel-latin-600-normal.woff2")
const TEXT := Color("eadfcd")
const LIT := Color("ffe2b4")
const GLOW := Color(1.0, 0.48, 0.12, 0.30)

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
var _px := 1.0
var max_width := INF        ## longer text is drawn smaller to stay inside this


static func style(l: Label, px: float, spacing: float, color: Color) -> void:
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


func setup(d: Array, u: float, main: bool, tall: float) -> void:
	_u = u
	_tall = tall
	_fn = d[2]
	_ask = d[3] if d.size() > 3 else ""
	text = d[0]                                     # kept for screen readers and focus; drawn by the labels
	for k: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]: add_theme_color_override(k, Color.TRANSPARENT)
	for k: String in ["normal", "hover", "pressed", "focus"]: add_theme_stylebox_override(k, StyleBoxEmpty.new())
	add_theme_font_size_override("font_size", 1)
	_px = (6.4 if main else 4.8) * u
	for l: Label in [_l, _s]:
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		add_child(l)
	style(_l, _px, 0.05, TEXT)
	style(_s, 3.7 * u, 0.10, TEXT)
	_l.text = d[0]
	_s.text = d[1]
	_s.visible = d[1] != ""
	_fit(main)
	pressed.connect(_press)
	mouse_entered.connect(_take)
	focus_entered.connect(_take)
	button_down.connect(_take)


static func wide(l: Label) -> float:
	return l.get_theme_font("font").get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, l.get_theme_font_size("font_size")).x


func _fit(main: bool) -> void:
	var sides := (14.0 if main else 9.0) * _u
	_l.add_theme_font_size_override("font_size", int(_px))
	_l.add_theme_font_size_override("font_size", int(_px * minf(1.0, (max_width - sides) / wide(_l))))
	size = Vector2(maxf(wide(_l), wide(_s) if _s.visible else 0.0) + sides, _tall)
	_l.size = Vector2(size.x, size.y * (0.66 if _s.visible else 1.0))
	_s.position = Vector2(0, size.y * 0.62)
	_s.size = Vector2(size.x, size.y * 0.30)


func _take() -> void:
	for e in get_parent().get_children(): if e is MenuEntry: e.lit = e == self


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
	var c := TEXT.lerp(LIT, _shown)
	var g := Color(0, 0, 0, 0.55).lerp(GLOW, _shown)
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


## A stick or arrow keys go round the entries in order.
static func ring(items: Array[MenuEntry]) -> void:
	for i in items.size():
		var e := items[i]
		var prev := e.get_path_to(items[wrapi(i - 1, 0, items.size())])
		var next := e.get_path_to(items[(i + 1) % items.size()])
		e.focus_neighbor_left = prev
		e.focus_neighbor_top = prev
		e.focus_neighbor_right = next
		e.focus_neighbor_bottom = next

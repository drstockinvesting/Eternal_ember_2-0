class_name Ui
extends RefCounted
## Shared look: palette, fonts, styled widget factories.

const INK := Color("0d0a10")
const PANEL := Color(0.07, 0.055, 0.08, 0.96)
const LINE := Color("4a3626")
const EMBER := Color("ff8a2b")
const TEXT := Color("e9dfcf")
const DIM := Color("9b8f80")

static var title_font: Font = load("res://assets/fonts/cinzel-latin-700-normal.woff2")
static var body: Font = load("res://assets/fonts/alegreya-sans-latin-400-normal.woff2")
static var bold: Font = load("res://assets/fonts/alegreya-sans-latin-700-normal.woff2")
static var _theme: Theme


static func sb(bg: Color, border := Color.TRANSPARENT, w := 1, radius := 6, pad := 10) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(w if border.a > 0.0 else 0)
	s.set_corner_radius_all(radius)
	s.set_content_margin_all(pad)
	return s


static func theme() -> Theme:
	if _theme: return _theme
	var t := Theme.new()
	t.default_font = body
	t.default_font_size = 20
	t.set_color("font_color", "Label", TEXT)
	t.set_font("font", "Button", bold)
	t.set_color("font_color", "Button", TEXT)
	t.set_color("font_hover_color", "Button", Color.WHITE)
	t.set_color("font_pressed_color", "Button", EMBER)
	t.set_color("font_disabled_color", "Button", Color(DIM, 0.6))
	t.set_stylebox("normal", "Button", sb(Color("1d1620"), LINE))
	t.set_stylebox("hover", "Button", sb(Color("2b1f28"), EMBER))
	t.set_stylebox("pressed", "Button", sb(Color("3a2416"), EMBER))
	t.set_stylebox("disabled", "Button", sb(Color("131016"), Color(LINE, 0.4)))
	t.set_stylebox("focus", "Button", sb(Color.TRANSPARENT, Color(EMBER, 0.8), 2))
	t.set_stylebox("panel", "PanelContainer", sb(PANEL, LINE, 1, 10, 16))
	t.set_stylebox("background", "ProgressBar", sb(Color("1a141b"), LINE, 1, 4, 0))
	t.set_stylebox("fill", "ProgressBar", sb(EMBER, Color.TRANSPARENT, 0, 4, 0))
	t.set_constant("separation", "HBoxContainer", 10)
	t.set_constant("separation", "VBoxContainer", 8)
	var grab := sb(Color("5b4331"), Color.TRANSPARENT, 0, 6, 6)
	t.set_stylebox("grabber", "VScrollBar", grab)
	t.set_stylebox("grabber_highlight", "VScrollBar", grab)
	t.set_stylebox("grabber_pressed", "VScrollBar", grab)
	t.set_stylebox("scroll", "VScrollBar", sb(Color(1, 1, 1, 0.04), Color.TRANSPARENT, 0, 6, 5))
	_theme = t
	return t


static func label(text: String, size := 20, color := TEXT, font: Font = null) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	if font: l.add_theme_font_override("font", font)
	return l


static func wrap(text: String, size := 18, color := DIM) -> Label:
	var l := label(text, size, color)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return l


static func heading(text: String, size := 28) -> Label:
	return label(text, size, Color("f3c98b"), title_font)


static func button(text: String, fn: Callable, min_size := Vector2(0, 52), enabled := true) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = min_size
	b.disabled = not enabled
	b.pressed.connect(func() -> void:
		Sfx.play("ui")
		fn.call())
	return b


static func safe_margins(vp: Vector2) -> Vector4:
	## left, top, right, bottom in viewport units (notches / rounded corners)
	if not OS.has_feature("mobile"): return Vector4.ZERO
	var win := Vector2(DisplayServer.window_get_size())
	var r := DisplayServer.get_display_safe_area()
	if win.x <= 0.0 or r.size.x <= 0: return Vector4.ZERO
	var k := vp / win
	return Vector4(maxf(0, r.position.x) * k.x, maxf(0, r.position.y) * k.y, maxf(0, win.x - r.end.x) * k.x, maxf(0, win.y - r.end.y) * k.y)

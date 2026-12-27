class_name Ui
extends RefCounted
## Shared look: palette, fonts, styled widget factories. Menus are made of the title screen's stone and embers.

const INK := Color("0d0a10")
const LINE := Color("4a3626")
const EMBER := Color("ff8a2b")
const TEXT := Color("e9dfcf")
const DIM := Color("a8998a")
const LIT := Color("ffe2b4")
const GOLD := Color("ffd98c")        ## carved names, full of light
const SEAM := Color(1.0, 0.58, 0.26, 0.16)   ## thin lines and edges inside a doorway

static var title_font: Font = load("res://assets/fonts/cinzel-latin-700-normal.woff2")
static var face: Font = load("res://assets/fonts/cinzel-latin-600-normal.woff2")
static var body: Font = load("res://assets/fonts/alegreya-sans-latin-400-normal.woff2")
static var bold: Font = load("res://assets/fonts/alegreya-sans-latin-700-normal.woff2")
static var _theme: Theme
static var _stone := {}


static func sb(bg: Color, border := Color.TRANSPARENT, w := 1, radius := 6, pad := 10) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(w if border.a > 0.0 else 0)
	s.set_corner_radius_all(radius)
	s.set_content_margin_all(pad)
	return s


## Sunken panel inside a doorway.
static func slab(edge := SEAM, pad := 12) -> StyleBoxFlat:
	return sb(Color(0.0, 0.0, 0.0, 0.36), edge, 1, 3, pad)


## Stone button. The art has two texels per unit; the middle repeats.
static func _tablet(file: String, tint := Color.WHITE) -> StyleBoxTexture:
	if not _stone.has(file):
		var t := DoorTitle.picture("res://assets/menu/" + file)
		t.set_size_override(t.get_size() * 0.5)
		_stone[file] = t
	var s := StyleBoxTexture.new()
	s.texture = _stone[file]
	s.set_texture_margin_all(14)
	s.set_content_margin_all(10)
	s.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_TILE_FIT
	s.modulate_color = tint
	return s


static func theme() -> Theme:
	if _theme: return _theme
	var t := Theme.new()
	t.default_font = body
	t.default_font_size = 20
	t.set_color("font_color", "Label", TEXT)
	t.set_font("font", "Button", face)
	t.set_font_size("font_size", "Button", 18)
	t.set_color("font_color", "Button", TEXT)
	for k in ["font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]: t.set_color(k, "Button", LIT)
	t.set_color("font_disabled_color", "Button", Color(DIM, 0.55))
	t.set_color("font_outline_color", "Button", Color(0, 0, 0, 0.45))
	t.set_constant("outline_size", "Button", 4)
	t.set_stylebox("normal", "Button", _tablet("tablet.png"))
	t.set_stylebox("hover", "Button", _tablet("tablet_lit.png"))
	t.set_stylebox("pressed", "Button", _tablet("tablet_lit.png", Color(0.72, 0.68, 0.66)))
	t.set_stylebox("disabled", "Button", _tablet("tablet.png", Color(0.62, 0.6, 0.6, 0.5)))
	var focus := sb(Color.TRANSPARENT, Color("ffb45a"), 2, 4)
	focus.draw_center = false
	focus.shadow_color = Color(1.0, 0.45, 0.1, 0.30)
	focus.shadow_size = 7
	t.set_stylebox("focus", "Button", focus)
	t.set_stylebox("panel", "PanelContainer", slab())
	t.set_constant("separation", "HBoxContainer", 10)
	t.set_constant("separation", "VBoxContainer", 8)
	var line := StyleBoxLine.new()
	line.color = SEAM
	t.set_stylebox("separator", "HSeparator", line)
	for k in ["grabber", "grabber_highlight", "grabber_pressed"]:
		t.set_stylebox(k, "VScrollBar", sb(Color("8a4a1e") if k == "grabber" else Color("d07a2c"), Color.TRANSPARENT, 0, 3, 4))
	t.set_stylebox("scroll", "VScrollBar", sb(Color(0, 0, 0, 0.35), Color.TRANSPARENT, 0, 3, 4))
	# a groove cut in the stone, filled with embers up to a sliver of the shard
	var groove := sb(Color(0, 0, 0, 0.55), SEAM, 1, 3, 3)
	t.set_stylebox("slider", "HSlider", groove)
	var fill := sb(Color("c9601a"), Color("ff9d45"), 1, 3, 3)
	fill.shadow_color = Color(1.0, 0.42, 0.08, 0.22)
	fill.shadow_size = 5
	t.set_stylebox("grabber_area", "HSlider", fill)
	t.set_stylebox("grabber_area_highlight", "HSlider", fill)
	t.set_stylebox("focus", "HSlider", focus)
	for k in ["grabber", "grabber_highlight", "grabber_disabled"]: t.set_icon(k, "HSlider", _sliver(k == "grabber_highlight"))
	_theme = t
	return t


## The shard from the title menu as a slider handle.
static func _sliver(bright: bool) -> ImageTexture:
	const W := 30
	const H := 68
	var q := func(x: float, y: float) -> Vector2: return Vector2(x * (W - 4) + 2, y * (H - 4) + 2)
	var top: Vector2 = q.call(0.45, 0.0)
	var tip: Vector2 = q.call(0.50, 1.0)
	var mid: Vector2 = q.call(0.52, 0.34)
	var faces := [[PackedVector2Array([top, mid, tip, q.call(0.08, 0.66), q.call(0.0, 0.26)]), Color(1.0, 0.72, 0.34)],
		[PackedVector2Array([top, q.call(1.0, 0.30), mid]), Color(1.0, 0.55, 0.16)],
		[PackedVector2Array([mid, q.call(1.0, 0.30), q.call(0.82, 0.74), tip]), Color(0.78, 0.22, 0.04)]]
	var im := Image.create(W, H, false, Image.FORMAT_RGBA8)
	for y in H:
		for x in W:
			var c := Color(1.0, 0.5, 0.15, 0.0)
			for sub in 4:
				var p := Vector2(x + 0.25 + 0.5 * (sub % 2), y + 0.25 + 0.5 * (sub >> 1))
				for f: Array in faces:
					if Geometry2D.is_point_in_polygon(p, f[0]):
						var d: Color = f[1].lightened(0.25 if bright else 0.0)
						c = Color(d, c.a + 0.25) if c.a == 0.0 else Color(c.lerp(d, 0.25 / (c.a + 0.25)), c.a + 0.25)
						break
			im.set_pixel(x, y, c)
	var t := ImageTexture.create_from_image(im)
	t.set_size_override(Vector2i(W, H) / 2)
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


## A name cut into stone with the ember's light behind it, like the one on the title screen.
static func carved(text: String, size := 30) -> Label:
	var s := LabelSettings.new()
	var f := FontVariation.new()
	f.base_font = title_font
	f.spacing_glyph = int(round(size * 0.05))
	s.font = f
	s.font_size = size
	s.font_color = GOLD
	s.outline_size = maxi(2, int(size * 0.09))
	s.outline_color = Color("b4500f")
	s.shadow_size = int(size * 0.5)
	s.shadow_color = Color(1.0, 0.40, 0.08, 0.20)
	s.shadow_offset = Vector2.ZERO
	var l := Label.new()
	l.text = text
	l.label_settings = s
	return l


static func heading(text: String, size := 20, color := LIT) -> Label:
	return label(text, size, color, face)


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

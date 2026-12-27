extends SceneTree
## Cuts the in-game menu art out of the title plates, so the menus are made of the same stone as the door.
## Run after changing assets/title: godot --headless --path . -s tools/make_menu_art.gd, then godot --headless --import
##
##   assets/menu/stone.jpg       r cool light, g ember light (square-root encoded, evened out), b cracks
##   assets/menu/hall.jpg        the hall behind the door, small, for behind the menu text
##   assets/menu/tablet*.png     stone button, plain and lit by embers (two texels per unit)

const FROM := "res://assets/title/"
const TO := "res://assets/menu/"
const S := 512
const PLAIN := Rect2i(0, 0, 416, 416)          ## door stone with nothing cut into it
const CRACKS := Rect2i(60, 450, 270, 480)
const COOL := Vector3(.27, .41, .66)           ## the same two lights as shaders/door_title.gdshader
const EMB := Vector3(1.9, .60, .15)
const TW := 576
const TH := 192
const BEVEL := 7.0


func _init() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(TO))
	var leaf := _load("leaf.jpg")
	var plain := leaf.get_region(PLAIN)
	plain.resize(S, S, Image.INTERPOLATE_CUBIC)
	var soft := _blur(plain, 6)
	var cr := leaf.get_region(CRACKS)
	cr.rotate_90(CLOCKWISE)
	cr.resize(S, 288, Image.INTERPOLATE_CUBIC)
	var cr_soft := _blur(cr, 24)
	var stone := Image.create(S, S, false, Image.FORMAT_RGB8)
	for y in S:
		for x in S:
			var c := plain.get_pixel(x, y)
			var a := soft.get_pixel(x, y)
			var k := 0.0
			var cy := y - (S - 288) / 2
			if cy >= 2 and cy < 286 and x > 1 and x < S - 2:
				k = smoothstep(0.26, 0.6, 1.0 - cr.get_pixel(x, cy).r / maxf(cr_soft.get_pixel(x, cy).r, 0.05))
			stone.set_pixel(x, y, Color(clampf(0.62 * pow(c.r / maxf(a.r, 0.05), 0.8), 0, 1), clampf(0.40 * lerpf(1.0, c.g / maxf(a.g, 0.05), 0.22), 0, 1), k))
	stone.save_jpg(TO + "stone.jpg", 0.9)
	var hall := _load("hall.jpg")
	hall.resize(368, 170, Image.INTERPOLATE_LANCZOS)
	hall.save_jpg(TO + "hall.jpg", 0.9)
	_tablet(stone, false).save_png(TO + "tablet.png")
	_tablet(stone, true).save_png(TO + "tablet_lit.png")
	print("menu art written to ", TO)
	quit()


func _load(n: String) -> Image:
	var im := Image.new()
	im.load_jpg_from_buffer(FileAccess.get_file_as_bytes(FROM + n))
	im.convert(Image.FORMAT_RGB8)
	return im


func _blur(im: Image, to: int) -> Image:
	var b: Image = im.duplicate()
	b.resize(to, to, Image.INTERPOLATE_LANCZOS)
	b.resize(im.get_width(), im.get_height(), Image.INTERPOLATE_CUBIC)
	return b


## One stone tablet with a worn bevel. The middle repeats, so a button can be any width.
func _tablet(stone: Image, lit: bool) -> Image:
	var im := Image.create(TW, TH, false, Image.FORMAT_RGBA8)
	for y in TH:
		for x in TW:
			var s := stone.get_pixel(int(pingpong(x * 0.88, S - 1)), int(pingpong(y * 0.88 + 90, S - 1)))
			var r := s.r * s.r
			var g := s.g * s.g
			var wear := (s.r - 0.62) * 9.0
			var l := x + 0.5
			var t := y + 0.5
			var rr := TW - l
			var b := TH - t
			var d := minf(minf(l, rr), minf(t, b))
			# corners knocked off
			d = minf(d, (minf(l, rr) + minf(t, b)) * 0.7071 - 5.0) - 1.5
			var e := d + clampf(wear, -2.5, 2.5) * smoothstep(9.0, 2.0, d)
			var cool := 0.13
			var warm := 0.045
			if e < BEVEL:
				var m := 1.0 - e / BEVEL * 0.4
				if t == minf(t, minf(b, minf(l, rr))): cool += 0.42 * m
				elif b == minf(b, minf(l, rr)):
					cool *= 0.35
					warm += (3.4 if lit else 0.9) * m
				else: cool += 0.10 * m
			elif e < BEVEL + 3.0:
				cool *= 0.45
				warm *= 0.45
			if lit: warm += 0.95 * exp(-maxf(d, 0.0) / 22.0) + 0.20
			var c := COOL * r * cool + EMB * g * warm
			im.set_pixel(x, y, Color(_tone(c.x), _tone(c.y), _tone(c.z), clampf(e * 0.6 + 0.3, 0.0, 1.0)))
	return im


func _tone(c: float) -> float:
	c *= 1.35
	return pow(clampf((c * (2.51 * c + .03)) / (c * (2.43 * c + .59) + .14), 0.0, 1.0), 1.0 / 2.2)

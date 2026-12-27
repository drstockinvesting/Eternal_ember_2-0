class_name Glyph
extends RefCounted
## Tiny vector icon set (resolution independent, zero texture memory).

static func _poly(ci: CanvasItem, c: Vector2, r: float, col: Color, pts: Array, rot := 0.0) -> void:
	var a := PackedVector2Array()
	for p: Vector2 in pts: a.append(c + p.rotated(rot) * r)
	ci.draw_colored_polygon(a, col)


static func _line(ci: CanvasItem, c: Vector2, r: float, col: Color, pts: Array, w := 0.16, rot := 0.0) -> void:
	var a := PackedVector2Array()
	for p: Vector2 in pts: a.append(c + p.rotated(rot) * r)
	ci.draw_polyline(a, col, maxf(2.0, r * w), true)


static func _sword(ci: CanvasItem, c: Vector2, r: float, col: Color, rot: float, wide := 1.0) -> void:
	_poly(ci, c, r, col, [Vector2(0, -1.1), Vector2(0.16 * wide, -0.85), Vector2(0.13 * wide, 0.35), Vector2(-0.13 * wide, 0.35), Vector2(-0.16 * wide, -0.85)], rot)
	_line(ci, c, r, col, [Vector2(-0.42, 0.42), Vector2(0.42, 0.42)], 0.16, rot)
	_line(ci, c, r, col, [Vector2(0, 0.42), Vector2(0, 1.0)], 0.18, rot)


static func _arc(ci: CanvasItem, c: Vector2, r: float, col: Color, a: float, b: float, w := 0.16) -> void:
	ci.draw_arc(c, r, a, b, 20, col, maxf(2.0, r * w), true)


static func draw(ci: CanvasItem, id: String, c: Vector2, r: float, col: Color) -> void:
	match id:
		"light", "sword": _sword(ci, c, r, col, 0.7)
		"heavy", "great": _sword(ci, c, r, col, 0.7, 2.2)
		"twin":
			_sword(ci, c, r * 0.95, col, 0.7, 0.8)
			_sword(ci, c, r * 0.95, col, -0.7, 0.8)
		"dodge":
			for k in 2: _line(ci, c + Vector2((k - 0.5) * r * 0.7, 0), r, col, [Vector2(-0.35, -0.7), Vector2(0.35, 0), Vector2(-0.35, 0.7)], 0.22)
		"jump": _line(ci, c, r, col, [Vector2(-0.7, 0.2), Vector2(0, -0.6), Vector2(0.7, 0.2)], 0.24)
		"guard", "warded": _poly(ci, c, r, col, [Vector2(0, -0.95), Vector2(0.8, -0.65), Vector2(0.72, 0.25), Vector2(0, 1.0), Vector2(-0.72, 0.25), Vector2(-0.8, -0.65)])
		"swap":
			_line(ci, c, r, col, [Vector2(-0.8, -0.35), Vector2(0.75, -0.35), Vector2(0.35, -0.75)], 0.2)
			_line(ci, c, r, col, [Vector2(0.8, 0.35), Vector2(-0.75, 0.35), Vector2(-0.35, 0.75)], 0.2)
		"lock":
			_arc(ci, c, r * 0.7, col, 0, TAU, 0.2)
			ci.draw_circle(c, r * 0.2, col)
		"menu", "bag":
			_poly(ci, c, r, col, [Vector2(-0.75, -0.35), Vector2(0.75, -0.35), Vector2(0.9, 0.85), Vector2(-0.9, 0.85)])
			_arc(ci, c + Vector2(0, -r * 0.35), r * 0.42, col, PI, TAU, 0.3)
		"pause":
			for x in [-0.35, 0.35]: _line(ci, c, r, col, [Vector2(x, -0.7), Vector2(x, 0.7)], 0.3)
		"flask":
			ci.draw_circle(c + Vector2(0, r * 0.3), r * 0.68, col, true, -1.0, true)
			_line(ci, c, r, col, [Vector2(0, -0.2), Vector2(0, -0.95)], 0.42)
		"ember", "nova":
			_poly(ci, c, r, col, [Vector2(0, -1.1), Vector2(0.35, -0.35), Vector2(0.72, 0.2), Vector2(0.5, 0.85), Vector2(0, 1.05), Vector2(-0.5, 0.85), Vector2(-0.72, 0.2), Vector2(-0.3, -0.1)])
			if id == "nova": _arc(ci, c, r * 1.25, col, 0, TAU, 0.08)
		"shard": _poly(ci, c, r, col, [Vector2(-0.05, -1.1), Vector2(0.55, -0.45), Vector2(0.36, 0.5), Vector2(0, 1.1), Vector2(-0.46, 0.35), Vector2(-0.55, -0.5)])
		"wave":
			for k in 3: _arc(ci, c + Vector2(-r * 0.7, 0), r * (0.6 + 0.4 * k), col, -0.9, 0.9, 0.18)
		"hook":
			_line(ci, c, r, col, [Vector2(-0.9, 0.9), Vector2(0.2, -0.2)], 0.18)
			_arc(ci, c + Vector2(r * 0.25, -r * 0.3), r * 0.5, col, -2.6, 1.2, 0.36)
		"storm":
			for k in 3: _arc(ci, c, r * (0.35 + 0.3 * k), col, k * 1.4, k * 1.4 + 4.2, 0.2)
		"meteor":
			ci.draw_circle(c + Vector2(-r * 0.3, r * 0.35), r * 0.48, col, true, -1.0, true)
			for k in 3: _line(ci, c, r, col, [Vector2(-0.1 + k * 0.25, 0.0 - (2 - k) * 0.25), Vector2(0.45 + k * 0.25, -0.55 - (2 - k) * 0.25)], 0.14)
		"blink":
			_line(ci, c, r, col, [Vector2(0.15, -1.0), Vector2(-0.45, 0.1), Vector2(0.1, 0.1), Vector2(-0.15, 1.0), Vector2(0.5, -0.15), Vector2(-0.02, -0.15), Vector2(0.15, -1.0)], 0.16)
		"helm":
			_poly(ci, c, r, col, [Vector2(-0.7, 0.8), Vector2(-0.75, -0.2), Vector2(-0.4, -0.8), Vector2(0.4, -0.8), Vector2(0.75, -0.2), Vector2(0.7, 0.8), Vector2(0.2, 0.8), Vector2(0.15, 0.1), Vector2(-0.15, 0.1), Vector2(-0.2, 0.8)])
		"chest":
			_poly(ci, c, r, col, [Vector2(-0.4, -0.8), Vector2(-0.15, -0.55), Vector2(0.15, -0.55), Vector2(0.4, -0.8), Vector2(0.95, -0.5), Vector2(0.7, -0.05), Vector2(0.55, 0.85), Vector2(-0.55, 0.85), Vector2(-0.7, -0.05), Vector2(-0.95, -0.5)])
		"gloves":
			_poly(ci, c, r, col, [Vector2(-0.5, 0.9), Vector2(-0.5, -0.1), Vector2(-0.35, -0.85), Vector2(0.35, -0.85), Vector2(0.45, -0.1), Vector2(0.85, -0.3), Vector2(0.75, 0.2), Vector2(0.45, 0.45), Vector2(0.4, 0.9)])
		"boots":
			_poly(ci, c, r, col, [Vector2(-0.45, -0.9), Vector2(0.2, -0.9), Vector2(0.2, 0.2), Vector2(0.85, 0.45), Vector2(0.85, 0.85), Vector2(-0.5, 0.85)])
		"amulet":
			_arc(ci, c + Vector2(0, -r * 0.35), r * 0.6, col, 2.4, 7.0, 0.16)
			_poly(ci, c, r, col, [Vector2(0, 0.0), Vector2(0.38, 0.45), Vector2(0, 1.0), Vector2(-0.38, 0.45)])
		"ring":
			_arc(ci, c + Vector2(0, r * 0.25), r * 0.6, col, 0, TAU, 0.3)
			_poly(ci, c, r, col, [Vector2(0, -1.0), Vector2(0.35, -0.65), Vector2(0, -0.25), Vector2(-0.35, -0.65)])
		_: ci.draw_circle(c, r * 0.5, col, true, -1.0, true)

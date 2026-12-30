extends "res://tools/bake_looks.gd"
## What the story opening needs and the dungeon does not: trees, houses, the castle, and the beasts of the mountain.
## Run through tools/bake_art.gd ("-- story" for only these). Everything here is drawn in code; there are no source models.

const LEAF := Color(0.55, 0.63, 0.42)        # these two lie on the "dirt" surface, whose speckle passes for leaves
const NEEDLE := Color(0.42, 0.5, 0.41)
const BLADE := Color(0.33, 0.39, 0.22)
const PLASTER := Color(0.63, 0.59, 0.52)
const THATCH := Color(0.47, 0.42, 0.33)
const SLATE := Color(0.37, 0.38, 0.41)
const CUT := Color(0.47, 0.46, 0.44)

var skel: Skeleton3D                 # of the beast being built


func bake(baker: SceneTree) -> void:
	b = baker
	nature()
	village()
	fortress()
	camp()
	worn_and_held()
	beast("Wolf", {"fur": Color(0.41, 0.39, 0.37), "belly": Color(0.58, 0.54, 0.48), "leg": 0.72, "girth": 1.12, "snout": 0.8, "ear": 0.17, "tail": 0.115, "tail_len": 1.05, "mane": 44})
	beast("Rat", {"fur": Color(0.4, 0.35, 0.3), "belly": Color(0.57, 0.51, 0.44), "leg": 0.36, "girth": 1.3, "snout": 0.72, "ear": 0.1, "tail": 0.026, "tail_len": 1.5, "mane": 0})
	clips()


# --- the hunting camp -----------------------------------------------------------------------------
func camp() -> void:
	make("tent", func(s: Bake.Soup) -> void:               # open toward +Z, 3 m deep
		var hide := Color(0.44, 0.35, 0.25)
		for k: float in [-1.0, 1.0]:
			slab(s, k)
			for z: float in [-1.5, 1.5]: tube(s, [Vector3(k * 1.35, 0, z), Vector3(-k * 0.16, 2.2, z)], [0.05, 0.04], 6, Bake.WOOD, DARKWOOD * 1.3, 1)
		tube(s, [Vector3(0, 2.0, -1.75), Vector3(0, 2.0, 1.75)], [0.05, 0.05], 6, Bake.WOOD, DARKWOOD * 1.2, 1)
		box(s, Vector3(1.5, 0.1, 2.5), at(Vector3(0, 0.06, 0.1)), Bake.CLOTH, Color(0.36, 0.15, 0.11))
		tube(s, [Vector3(-0.6, 0.2, -1.0), Vector3(0.6, 0.2, -1.0)], [0.15, 0.15], 8, Bake.CLOTH, hide * 1.2, 1), 0.8)
	make("camp", func(s: Bake.Soup) -> void:               # a ring of stones, the wood in it, and two logs to sit on
		for i in 10:
			var a := i * TAU / 10.0
			_stone(s, Vector3(sin(a) * 0.78, 0.08, cos(a) * 0.78), Vector3(0.2, 0.16, 0.2) * rng.randf_range(0.85, 1.2), 7, 5)
		for i in 5:
			var a := i * TAU / 5.0
			tube(s, [Vector3(sin(a) * 0.55, 0.06, cos(a) * 0.55), Vector3(-sin(a) * 0.08, 0.5, -cos(a) * 0.08)], [0.07, 0.05], 6, Bake.WOOD, DARKWOOD * 0.6, 1)
		for e: Array in [[Vector3(2.3, 0.2, 0.7), 1.3], [Vector3(-1.9, 0.2, -1.5), 0.6]]:
			var d := Vector3(sin(e[1]), 0, cos(e[1])) * 0.95
			tube(s, [e[0] - d, e[0] + d], [0.24, 0.21], 9, Bake.BARK, Color(0.34, 0.27, 0.2), 1), 0.7)


## One side of the tent: hide stretched from the ridge to the ground.
func slab(s: Bake.Soup, k: float) -> void:
	hull(s, 10, 4, func(u: float, v: float) -> Vector3:
		var w := sin(u * PI * 2.0)
		var z := absf(1.0 - 2.0 * u) * 3.2 - 1.6
		var skin := 0.05 if u < 0.5 else 0.0
		return Vector3(k * lerpf(1.45, 0.0, v) + k * skin - k * 0.12 * sin(v * PI), lerpf(0.02, 2.06, v) + skin * 0.6, z + 0.03 * w), Bake.LEATHER,
		func(_u: float, v: float) -> Color: return Color(0.47, 0.38, 0.27) * lerpf(0.75, 1.15, v))


# --- outdoors ------------------------------------------------------------------------------------
func nature() -> void:
	for k: String in ["a", "b"]:
		make("pine_" + k, func(s: Bake.Soup) -> void:
			var h := 7.5 if k == "a" else 5.4
			tube(s, [Vector3(0, -0.4, 0), Vector3(0.05, h * 0.5, 0.03), Vector3(0, h * 0.94, 0)], [0.24, 0.15, 0.03], 7, Bake.BARK, STONE, 2)
			var n := 6 if k == "a" else 5
			for i in n:
				var t := float(i) / n
				var y := lerpf(h * 0.2, h * 0.86, t)
				var r := lerpf(h * 0.26, h * 0.07, t) * rng.randf_range(0.92, 1.08)
				var xf := at(Vector3(0, y, 0), Vector3(rng.randf_range(-0.06, 0.06), rng.randf() * TAU, rng.randf_range(-0.06, 0.06)))
				lathe(s, [[0.12, 0.1], [-0.16 * r, r * 0.6], [-0.3 * r, r], [0.12 * r, r * 0.55], [h * 0.2, 0.02]], 16, Bake.DIRT,
					func(u: float, v: float) -> Color: return NEEDLE * (lerpf(0.75, 1.25, t) * lerpf(0.75, 1.12, v) * (1.0 + 0.12 * sin(u * 40.0))), xf, 0.3), 1.2)
		make("oak_" + k, func(s: Bake.Soup) -> void:
			var h := 3.0 if k == "a" else 2.4
			tube(s, [Vector3(0, -0.4, 0), Vector3(0.1, h * 0.5, 0), Vector3(-0.05, h, 0.1)], [0.36, 0.24, 0.17], 8, Bake.BARK, STONE, 3, 0.06)
			for i in 4:
				var a := i * 1.6 + 0.4
				tube(s, [Vector3(0, h * 0.8, 0), Vector3(sin(a) * 1.0, h + 0.7, cos(a) * 1.0)], [0.14, 0.05], 5, Bake.BARK, STONE, 2)
			for i in 8:
				var a := i * 2.4
				var d := 0.0 if i == 0 else 1.25
				var y := h + (2.0 if i == 0 else rng.randf_range(0.6, 1.5))
				_foliage(s, Vector3(sin(a) * d, y, cos(a) * d), rng.randf_range(0.95, 1.35), LEAF), 1.2)
		make("bush_" + k, func(s: Bake.Soup) -> void:
			for i in 4: _foliage(s, Vector3(sin(i * 2.1) * 0.42, 0.32 + 0.12 * (i % 2), cos(i * 2.1) * 0.42), rng.randf_range(0.4, 0.58), LEAF * (0.85 if k == "a" else 1.05), 8, 5))
		make("boulder_" + k, func(s: Bake.Soup) -> void:
			for i in (3 if k == "a" else 2): _stone(s, Vector3(sin(i * 2.4) * 0.6 * mini(i, 1), 0.3, cos(i * 2.4) * 0.6 * mini(i, 1)), Vector3(1.0, 0.75, 0.85) * (1.0 if i == 0 else 0.5)))
		make("crag_" + k, func(s: Bake.Soup) -> void:
			for i in 4:
				var up := 3.4 - i * 0.5
				_stone(s, Vector3(sin(i * 2.4) * 1.5 * mini(i, 1), up * 0.42, cos(i * 2.4) * 1.5 * mini(i, 1)), Vector3(1.7, up, 1.6), 11, 8), 1.4)
	make("grass", func(s: Bake.Soup) -> void:
		for i in 9:
			var a := i * 2.4
			var p := Vector3(sin(a), 0, cos(a)) * 0.05 * i
			var lean := Vector3(sin(a * 1.7), 0, cos(a * 1.7)) * rng.randf_range(0.05, 0.17)
			var side := lean.cross(Vector3.UP).normalized() * 0.022
			var h := rng.randf_range(0.2, 0.42)
			var c := _c(BLADE * rng.randf_range(0.85, 1.25), Bake.CLOTH)
			var tip := _c(Color(0.46, 0.49, 0.29), Bake.CLOTH)
			var n := Vector3.UP
			s.tri([p - side, p + Vector3.UP * h + lean, p + side], [n, n, n], [c, tip, c]), 0.3, false)       # one side only: the grass shader shows both
	make("flowers", func(s: Bake.Soup) -> void:
		for i in 6:
			var p := Vector3(sin(i * 2.4), 0, cos(i * 2.4)) * 0.09 * i
			var h := rng.randf_range(0.16, 0.3)
			tube(s, [p, p + Vector3(0.02, h, 0)], [0.008, 0.006], 4, Bake.CLOTH, BLADE, 1)
			ball(s, p + Vector3(0.02, h, 0), Vector3(0.045, 0.022, 0.045), 6, 3, Bake.BONE, [Color(0.85, 0.82, 0.72), Color(0.8, 0.66, 0.2), Color(0.45, 0.42, 0.75)][i % 3]), 0.3, false)
	make("mushrooms", func(s: Bake.Soup) -> void:
		for i in 6:
			var p := Vector3(sin(i * 2.4), 0, cos(i * 2.4)) * 0.075 * i
			var r := rng.randf_range(0.05, 0.1)
			tube(s, [p, p + Vector3(0.01, r * 1.7, 0)], [r * 0.34, r * 0.26], 6, Bake.BONE, Color(0.75, 0.68, 0.56), 1)
			lathe(s, [[-0.1 * r, r * 0.2], [-0.05 * r, r], [0.45 * r, r * 0.75], [0.7 * r, 0.0]], 9, Bake.BONE, Color(0.55, 0.33, 0.19), at(p + Vector3(0.01, r * 1.7, 0))), 0.3)
	make("stalagmite", func(s: Bake.Soup) -> void:
		for i in 4:
			var h := 2.2 if i == 0 else rng.randf_range(0.6, 1.3)
			var p := Vector3(sin(i * 2.2), 0, cos(i * 2.2)) * 0.62 * mini(i, 1)
			tube(s, [p + Vector3.DOWN * 0.2, p + Vector3(0.03, h * 0.5, 0), p + Vector3(0, h, 0.04)], [0.42 * sqrt(h / 2.2), 0.2 * sqrt(h / 2.2), 0.02], 8, Bake.ROCK, STONE, 3, 0.14))


## Leafy lump. Its normals point out of the whole crown, which keeps the light on it soft.
func _foliage(s: Bake.Soup, p: Vector3, r: float, c: Color, nu := 12, nv := 7) -> void:
	var w := []
	for i in (nu + 1) * (nv + 1): w.append(rng.randf_range(0.72, 1.2))
	hull(s, nu, nv, func(u: float, v: float) -> Vector3:
		var e := v * PI
		var k: float = w[(roundi(u * nu) % nu) + roundi(v * nv) * nu] if v > 0.0 and v < 1.0 else 1.0
		return p + Vector3(sin(u * TAU) * sin(e), -cos(e) * 0.82, cos(u * TAU) * sin(e)) * r * k, Bake.DIRT,
		func(u: float, v: float) -> Color: return c * lerpf(0.62, 1.25, v) * (1.0 + 0.1 * sin(u * 31.0 + p.x * 5.0)))


## Weathered stone, smooth enough to stand among grass.
func _stone(s: Bake.Soup, p: Vector3, size: Vector3, nu := 9, nv := 6) -> void:
	var w := []
	for i in (nu + 1) * (nv + 1): w.append(rng.randf_range(0.74, 1.12))
	var turn := Basis(Vector3.UP, rng.randf() * TAU)
	hull(s, nu, nv, func(u: float, v: float) -> Vector3:
		var e := v * PI
		var k: float = w[(roundi(u * nu) % nu) + roundi(v * nv) * nu] if v > 0.0 and v < 1.0 else 0.9
		return p + turn * (Vector3(sin(u * TAU) * sqrt(sin(e)), -cos(e), cos(u * TAU) * sqrt(sin(e))) * size * k), Bake.BONE, func(_u: float, v: float) -> Color: return CUT * lerpf(0.8, 1.06, v))


# --- village ---------------------------------------------------------------------------------------
func village() -> void:
	make("hut_a", func(s: Bake.Soup) -> void: _house(s, Vector3(5.0, 2.5, 4.2), 2.3, THATCH, Bake.CLOTH, 1), 1.0)
	make("hut_b", func(s: Bake.Soup) -> void: _house(s, Vector3(6.4, 2.6, 4.6), 2.6, THATCH * 0.86, Bake.CLOTH, 2), 1.0)
	make("house_a", func(s: Bake.Soup) -> void: _house(s, Vector3(6.0, 5.2, 5.2), 3.0, SLATE, Bake.WOOD, 2, true), 1.0)
	make("house_b", func(s: Bake.Soup) -> void: _house(s, Vector3(7.6, 5.4, 5.6), 3.4, Color(0.4, 0.34, 0.31), Bake.WOOD, 3, true), 1.0)
	make("well", func(s: Bake.Soup) -> void:
		for i in 12:
			var a := i * TAU / 12.0
			for j in 3: box(s, Vector3(0.52, 0.27, 0.3), at(Vector3(sin(a + j * 0.26) * 0.95, 0.14 + j * 0.28, cos(a + j * 0.26) * 0.95), Vector3(0, a + j * 0.26, 0)), Bake.ROCK, CUT * rng.randf_range(0.85, 1.1))
		lathe(s, [[0.3, 0.0], [0.3, 0.85]], 12, Bake.GLASS, Color(0.1, 0.13, 0.16))
		for k: float in [-1.0, 1.0]: box(s, Vector3(0.16, 2.3, 0.16), at(Vector3(k * 1.0, 1.15, 0)), Bake.WOOD, DARKWOOD)
		tube(s, [Vector3(-1.05, 1.85, 0), Vector3(1.05, 1.85, 0)], [0.09, 0.09], 7, Bake.WOOD, DARKWOOD * 1.2, 1)
		tube(s, [Vector3(0.1, 1.8, 0), Vector3(0.1, 1.05, 0)], [0.02, 0.02], 4, Bake.CLOTH, WAX, 1)
		lathe(s, [[0.75, 0.0], [0.76, 0.15], [1.05, 0.19]], 9, Bake.WOOD, DARKWOOD * 1.4, at(Vector3(0.1, 0, 0)))
		_roof(s, Vector3(2.6, 0, 1.9), 2.25, 0.75, THATCH, Bake.CLOTH, 2), 0.8)
	make("fence", func(s: Bake.Soup) -> void:              # 4 m along X
		for i in 3: box(s, Vector3(0.13, 1.15, 0.13), at(Vector3(-2.0 + i * 2.0, 0.5, 0), Vector3(rng.randf_range(-0.05, 0.05), 0, rng.randf_range(-0.05, 0.05))), Bake.WOOD, DARKWOOD * 1.25)
		for y: float in [0.42, 0.85]: box(s, Vector3(4.1, 0.11, 0.06), at(Vector3(0, y, 0.07), Vector3(0, 0, rng.randf_range(-0.02, 0.02))), Bake.WOOD, DARKWOOD * 1.4))
	make("cart", func(s: Bake.Soup) -> void:
		box(s, Vector3(1.4, 0.12, 2.3), at(Vector3(0, 0.75, 0)), Bake.WOOD, DARKWOOD * 1.4)
		for k: float in [-1.0, 1.0]:
			box(s, Vector3(0.08, 0.42, 2.3), at(Vector3(k * 0.72, 1.0, 0), Vector3(0, 0, -k * 0.16)), Bake.WOOD, DARKWOOD * 1.3)
			box(s, Vector3(0.08, 0.08, 1.7), at(Vector3(k * 0.45, 0.62, 1.8), Vector3(0.14, 0, 0)), Bake.WOOD, DARKWOOD)
			ring(s, at(Vector3(k * 0.9, 0.56, -0.2), Vector3(0, PI / 2, 0)), 0.52, 0.055, Bake.WOOD, DARKWOOD, 0.0, TAU, 14)
			for i in 4: box(s, Vector3(0.05, 1.02, 0.06), at(Vector3(k * 0.9, 0.56, -0.2), Vector3(i * PI / 4, 0, 0)), Bake.WOOD, DARKWOOD * 1.2)
		for i in 6: ball(s, Vector3(sin(i * 2.4) * 0.35, 1.0 + 0.05 * i, cos(i * 2.4) * 0.6), Vector3(0.42, 0.26, 0.42), 8, 5, Bake.CLOTH, THATCH * rng.randf_range(0.85, 1.15)))
	make("stall", func(s: Bake.Soup) -> void:
		for x: float in [-1.4, 1.4]:
			for z: float in [-0.8, 0.8]: box(s, Vector3(0.11, 2.4 if z < 0.0 else 2.1, 0.11), at(Vector3(x, 1.15, z)), Bake.WOOD, DARKWOOD * 1.2)
		box(s, Vector3(3.0, 0.1, 1.1), at(Vector3(0, 0.95, 0.3)), Bake.WOOD, DARKWOOD * 1.5)
		box(s, Vector3(2.9, 0.8, 0.06), at(Vector3(0, 0.5, 0.8)), Bake.WOOD, DARKWOOD)
		for i in 8: box(s, Vector3(0.42, 0.05, 2.1), at(Vector3(-1.47 + i * 0.42, 2.34, 0), Vector3(0.15, 0, 0)), Bake.CLOTH, Color(0.5, 0.17, 0.13) if i % 2 else Color(0.7, 0.64, 0.52))
		for i in 9: ball(s, Vector3(-1.1 + (i % 5) * 0.5, 1.08, 0.12 + (i / 5) * 0.4), Vector3.ONE * 0.13, 7, 5, Bake.BONE, [Color(0.6, 0.2, 0.12), Color(0.6, 0.5, 0.2), Color(0.3, 0.42, 0.18)][i % 3]))
	make("barricade", func(s: Bake.Soup) -> void:          # 4 m along X
		for i in 9:
			var x := -1.9 + i * 0.475
			var tilt := rng.randf_range(-0.12, 0.12)
			tube(s, [Vector3(x, -0.1, -0.5), Vector3(x + tilt, 1.0, 0.25), Vector3(x + tilt * 1.6, 1.7, 0.75)], [0.09, 0.08, 0.005], 6, Bake.WOOD, DARKWOOD * rng.randf_range(1.0, 1.4), 1)
		for y: float in [0.45, 0.95]: tube(s, [Vector3(-2.1, y, -0.12 + y * 0.35), Vector3(2.1, y + 0.1, -0.12 + y * 0.35)], [0.08, 0.07], 6, Bake.WOOD, DARKWOOD * 1.1, 1))
	make("plinth", func(s: Bake.Soup) -> void:             # where the ember rests once it is home
		for i in 3: lathe(s, [[i * 0.26, 0.0], [i * 0.26, 1.7 - i * 0.45], [i * 0.26 + 0.24, 1.66 - i * 0.45], [i * 0.26 + 0.26, 0.0]], 12, Bake.ASHLAR, STONE)
		for i in 6:
			var a := i * TAU / 6.0
			gem(s, Vector3(sin(a) * 0.55, 0.7, cos(a) * 0.55), Vector3(sin(a) * 0.35, 1, cos(a) * 0.35), 0.14, 0.75, Bake.ROCK, CUT, 5))


## Pitched roof in overlapping courses. size.x along the ridge.
func _roof(s: Bake.Soup, size: Vector3, y: float, h: float, c: Color, layer: int, courses: int) -> void:
	var half := size.z * 0.5
	var up := Vector3(0, half, h).normalized()
	for k: float in [-1.0, 1.0]:
		var face := Vector3(0, up.y, up.z * k)
		var at0 := func(u: float, v: float, lift: float) -> Vector3: return Vector3((u - 0.5) * size.x, y + h * v, k * half * (1.0 - v)) + face * lift
		for i in courses:
			var tone := _c(c * rng.randf_range(0.9, 1.1), layer)
			for e: Array in [[float(i) / courses, 0.2, float(i + 1) / courses, 0.09], [float(i) / courses, 0.04 if i else -0.08, float(i) / courses, 0.2]]:      # the course, and the step below it
				for j in 6:
					var q := [at0.call(j / 6.0, e[0], e[1]), at0.call((j + 1) / 6.0, e[0], e[1]), at0.call((j + 1) / 6.0, e[2], e[3]), at0.call(j / 6.0, e[2], e[3])]
					var under: Vector3 = (q[0] + q[2]) * 0.5 - face - Vector3(0, 0, k * 0.5)
					tri(s, q[0], q[1], q[2], under, tone)
					tri(s, q[0], q[2], q[3], under, tone)
		for x: float in [0.0, 1.0]:                   # edges at the gables, and the underside
			var q := [at0.call(x, 0.0, -0.1), at0.call(x, 0.0, 0.18), at0.call(x, 1.0, 0.18), at0.call(x, 1.0, -0.1)]
			for e: Array in [[0, 1, 2], [0, 2, 3]]: tri(s, q[e[0]], q[e[1]], q[e[2]], Vector3(0, y, 0), _c(c * 0.75, layer))
		var q := [at0.call(0.0, 0.0, -0.09), at0.call(1.0, 0.0, -0.09), at0.call(1.0, 1.0, -0.09), at0.call(0.0, 1.0, -0.09)]
		for e: Array in [[0, 1, 2], [0, 2, 3]]: tri(s, q[e[0]], q[e[1]], q[e[2]], (q[0] + q[2]) * 0.5 + face, _c(c * 0.5, layer))
	tube(s, [Vector3(-size.x * 0.505, y + h + 0.08, 0), Vector3(size.x * 0.505, y + h + 0.08, 0)], [0.17, 0.17], 6, layer, c * 0.8, 1)


## Timber-framed house, door on +Z. size: width, wall height, depth.
func _house(s: Bake.Soup, size: Vector3, roof_h: float, roof: Color, layer: int, windows: int, floors := false) -> void:
	var w := size.x
	var h := size.y
	var d := size.z
	box(s, Vector3(w + 0.3, 0.7, d + 0.3), at(Vector3(0, 0.1, 0)), Bake.ROCK, CUT * 0.9)
	var over := 0.35 if floors else 0.0            # the upper floor juts out over the street
	if floors:
		box(s, Vector3(w, h * 0.5, d), at(Vector3(0, h * 0.25, 0)), Bake.ASHLAR, STONE)
		box(s, Vector3(w + over, h * 0.5, d + over * 2), at(Vector3(0, h * 0.75, 0)), Bake.BONE, PLASTER)
	else: box(s, Vector3(w, h, d), at(Vector3(0, h * 0.5, 0)), Bake.BONE, PLASTER)
	var base := h * 0.5 if floors else 0.3
	var fz := d * 0.5 + over
	var fx := (w + over) * 0.5
	for k: float in [-1.0, 1.0]:
		for x: float in [-1.0, -0.34, 0.34, 1.0]: box(s, Vector3(0.2, h - base, 0.12), at(Vector3(x * (fx - 0.08), (h + base) * 0.5, k * fz)), Bake.WOOD, DARKWOOD)
		for y: float in [base + 0.08, h - 0.08]:
			box(s, Vector3(w + over + 0.1, 0.2, 0.14), at(Vector3(0, y, k * fz)), Bake.WOOD, DARKWOOD)
			box(s, Vector3(0.14, 0.2, d + over * 2), at(Vector3(k * fx, y, 0)), Bake.WOOD, DARKWOOD)
		for z: float in [-1.0, 0.0, 1.0]: box(s, Vector3(0.12, h - base, 0.2), at(Vector3(k * fx, (h + base) * 0.5, z * (fz - 0.08))), Bake.WOOD, DARKWOOD)
		for x: float in [-0.67, 0.67]: box(s, Vector3(0.14, (h - base) * 1.12, 0.09), at(Vector3(x * fx, (h + base) * 0.5, k * fz), Vector3(0, 0, signf(x) * 0.42)), Bake.WOOD, DARKWOOD * 1.1)
		var out := Vector3(k * fx, 0, 0)            # gables
		tri(s, Vector3(k * fx, h, -fz), Vector3(k * fx, h, fz), Vector3(k * fx, h + roof_h * 0.98, 0), out * 0.5 + Vector3.UP * h, _c(PLASTER * 0.94, Bake.BONE))
		box(s, Vector3(0.14, roof_h, 0.18), at(Vector3(k * fx, h + roof_h * 0.45, 0)), Bake.WOOD, DARKWOOD)
	_roof(s, Vector3(w + over + 0.9, 0, (fz + 0.5) * 2.0), h - roof_h * 0.5 / (fz + 0.5), roof_h * (fz + 0.5) / fz, roof, layer, 4)
	box(s, Vector3(1.15, 2.05, 0.16), at(Vector3(0, 1.1, d * 0.5 + 0.02)), Bake.WOOD, DARKWOOD * 1.5)
	box(s, Vector3(1.45, 0.18, 0.24), at(Vector3(0, 2.2, d * 0.5 + 0.02)), Bake.WOOD, DARKWOOD)
	for k: float in [-1.0, 1.0]: box(s, Vector3(0.16, 2.2, 0.24), at(Vector3(k * 0.65, 1.1, d * 0.5 + 0.02)), Bake.WOOD, DARKWOOD)
	ball(s, Vector3(0.38, 1.1, d * 0.5 + 0.13), Vector3.ONE * 0.05, 6, 4, Bake.METAL, IRON)
	var wy := h * 0.78 if floors else h * 0.58
	for i in windows + 1:
		var x := lerpf(-0.67, 0.67, float(i) / windows) * fx
		if not floors and absf(x) < 1.0: continue
		s.glow = 0.7
		box(s, Vector3(0.62, 0.72, 0.1), at(Vector3(x, wy, fz + 0.02)), Bake.BONE, Color(0.85, 0.55, 0.25))
		s.glow = 0.0
		for e: Array in [[Vector3(0.8, 0.09, 0.18), Vector3(0, 0.38, 0)], [Vector3(0.8, 0.09, 0.22), Vector3(0, -0.4, 0)], [Vector3(0.06, 0.72, 0.16), Vector3.ZERO], [Vector3(0.09, 0.8, 0.18), Vector3(0.36, 0, 0)], [Vector3(0.09, 0.8, 0.18), Vector3(-0.36, 0, 0)]]:
			box(s, e[0], at(Vector3(x, wy, fz + 0.03) + e[1]), Bake.WOOD, DARKWOOD)
	box(s, Vector3(0.8, roof_h + 1.0, 0.8), at(Vector3(w * 0.3, h + roof_h * 0.62, -d * 0.2)), Bake.ROCK, CUT * 0.9)


# --- fortress ----------------------------------------------------------------------------------------
func fortress() -> void:
	make("rampart", func(s: Bake.Soup) -> void: _rampart(s, 8.0, 7.0), 1.6)                 # 8 m along X, outside is +Z
	make("palisade", func(s: Bake.Soup) -> void:                                            # the small kingdom's first wall, 8 m along X
		_rampart(s, 8.0, 3.2, 1.2), 1.2)
	make("wall_tower", func(s: Bake.Soup) -> void: _tower(s, 2.7, 10.5, 12, SLATE), 1.6)
	make("gatehouse", func(s: Bake.Soup) -> void:                                          # opening 5 m wide, through along Z
		_arch(s, 5.0, 4.2, 9.5, 11.0, 4.4)
		for k: float in [-1.0, 1.0]:
			var at0 := s.v.size()
			_tower(s, 2.6, 12.5, 12, SLATE)
			for i in range(at0, s.v.size()): s.v[i] += Vector3(k * 5.9, 0, 0.7)
		for i in 7: box(s, Vector3(0.14, 1.5, 0.14), at(Vector3(-2.1 + i * 0.7, 5.5, 0.9)), Bake.METAL, IRON)      # raised portcullis
		box(s, Vector3(5.0, 0.16, 0.18), at(Vector3(0, 5.1, 0.9)), Bake.METAL, IRON), 1.8)
	make("keep", _castle, 6.0)
	make("keep_door", func(s: Bake.Soup) -> void:                                           # one leaf, hinge at the origin, 1.8 m along +X
		for i in 6: box(s, Vector3(0.29, 4.7 - 0.1 * (5 - i) * (1.0 if i < 5 else 0.0), 0.16), at(Vector3(0.15 + i * 0.3, 2.3, 0)), Bake.WOOD, DARKWOOD * rng.randf_range(1.1, 1.4))
		for y: float in [0.7, 2.3, 3.7]: box(s, Vector3(1.75, 0.16, 0.22), at(Vector3(0.88, y, 0)), Bake.METAL, IRON)
		ring(s, at(Vector3(1.55, 1.6, 0.16)), 0.16, 0.03, Bake.METAL, IRON, 0.0, TAU, 12), 0.6)
	make("great_tower", _great_tower, 7.0)
	make("tower_lantern", func(s: Bake.Soup) -> void: _lantern(s, at(Vector3.UP * TOP)), 7.0)
	make("tower_broken", func(s: Bake.Soup) -> void:
		var up := at(Vector3.UP * TOP)
		_ruin(s, up)
		for j in 8:
			for k in 8:
				if j in [0, 7] and k % 3 != 0: continue            # the south side is blown clean out
				_sill(s, up * _side(j) * at(Vector3((k - 3.5) * SIDE / 8.0, 0, 0)), (j * 5 + k * 3) % 3)
			rock(s, up * (_side(j) * Vector3(rng.randf_range(-5, 5), 0.4, 3.0)), Vector3(1.8, 1.1, 1.5) * rng.randf_range(0.7, 1.3), Bake.ASHLAR, STONE), 5.0)
	_tower_top()


## The castle: the whole north side of the town, three tiers and some 145 m high to its tallest spires, so that the houses before it look like toys.
## The doorway (9.4 m wide) is at the origin, front is +Z.
func _castle(s: Bake.Soup) -> void:
	var n := s.v.size()
	_arch(s, 9.4, 8.5, 26.0, 46.0, 8.0)
	_shift(s, n, Vector3(0, 0, -1.0))
	for k: float in [-1.0, 1.0]:
		_mass(s, Vector3(43.0, 34.0, 20.0), Vector3(k * 34.0, 0, -9.0))
		_spire(s, 5.0, 60.0, 14, Vector3(k * 15.5, 0, 1.5))              # beside the door
		_spire(s, 9.5, 50.0, 18, Vector3(k * 55.0, 0, -4.0))             # the corners
		_spire(s, 6.5, 58.0, 14, Vector3(k * 40.0, 28.0, -24.0))
		_spire(s, 4.2, 66.0, 12, Vector3(k * 17.0, 30.0, -20.0))
		_spire(s, 5.2, 60.0, 14, Vector3(k * 24.0, 62.0, -40.0))
		for i in 5:                                                       # buttresses, and tall windows between them
			var x := k * (22.0 + i * 6.6)
			if i < 4 and i != 1: _window(s, Vector3(x + k * 3.3, 23.0, 1.1), Vector2(1.7, 7.0))
			if i == 1 or i == 2: continue
			box(s, Vector3(1.8, 27.0, 3.0), at(Vector3(x, 13.5, 1.6)), Bake.ASHLAR, STONE)
			box(s, Vector3(2.4, 1.4, 3.8), at(Vector3(x, 27.2, 1.6)), Bake.ASHLAR, STONE * 0.8)
		# A side arch: the way to the royal quarters is on the left
		box(s, Vector3(7.0, 8.0, 0.5), at(Vector3(k * 31.9, 4.0, 0.95)), Bake.WOOD, Color(0.03, 0.028, 0.03))
		for i in 9:
			var a := (i + 0.5) * PI / 9.0
			box(s, Vector3(1.0, 1.35, 1.2), at(Vector3(k * 31.9 - cos(a) * 3.9, 8.0 + sin(a) * 3.9, 1.3), Vector3(0, 0, PI / 2 - a)), Bake.ASHLAR, STONE * 1.15)
			box(s, Vector3(6.6 * sin(a), 0.5, 0.45), at(Vector3(k * 31.9, 8.0 + i * 0.4, 0.95)), Bake.WOOD, Color(0.03, 0.028, 0.03))
		for y: float in [24.0, 34.0]: _window(s, Vector3(k * 7.0, y, 3.1), Vector2(1.6, 5.5))
		for i in 6: _window(s, Vector3(k * (5.0 + i * 5.6), 51.0, -19.9), Vector2(1.7, 8.0))
		for i in 3: _window(s, Vector3(k * (4.0 + i * 6.0), 82.0, -34.9), Vector2(1.8, 10.0))
		n = s.v.size()
		drape(s, 5.0, 43.0, 21.0, 0.0, Color(0.42, 0.1, 0.07), 0.3, Color(0.7, 0.5, 0.2))
		_shift(s, n, Vector3(k * 10.4, 0, 3.3))
	_window(s, Vector3(0, 27.0, 3.1), Vector2(4.2, 13.0))
	_mass(s, Vector3(82.0, 32.0, 26.0), Vector3(0, 32.0, -33.0))
	_mass(s, Vector3(48.0, 34.0, 24.0), Vector3(0, 62.0, -47.0))
	n = s.v.size()
	_roof(s, Vector3(46.0, 0, 24.0), 96.0, 17.0, SLATE, Bake.WOOD, 5)
	_shift(s, n, Vector3(0, 0, -47.0))


# --- the room at the top of the great tower ------------------------------------------------------------
# Eight-sided like a lighthouse's lantern, 36 m from side to side: as wide as the room the last battle is fought in (tower_top.gd),
# which is this one after the ember burst. A side is centred on 0 degrees (+Z), 45, 90 ... and a pier stands at each corner between.
const TOP := 251.0                 ## its floor, above the foot of the tower
const HALF := 18.0                 ## from the middle to a side
const SIDE := 14.912               ## length of a side
const CORNER := 19.483             ## from the middle to a corner
const ROOM := 52.0                 ## height of the windows' heads
const LEFT: Array[float] = [5.0, 15.0, 33.0, 50.0, 43.0, 24.0, 11.0, 4.0]      ## what is left of each pier: least in the south


## Middle of side j on the floor, +Z looking into the room.
static func _side(j: int) -> Transform3D:
	var a := j * TAU / 8.0
	return Transform3D(Basis(Vector3.UP, a + PI), Vector3(sin(a), 0, cos(a)) * HALF)


static func _corner(i: int) -> Vector3:
	var a := (i + 0.5) * TAU / 8.0
	return Vector3(sin(a), 0, cos(a)) * CORNER


func _pier(s: Bake.Soup, foot: Transform3D, h: float, broken: bool) -> void:
	var prof := [[-0.4, 2.0], [1.3, 2.0], [1.7, 1.45]]
	var y := 1.7
	while y + 9.0 < h - 1.0:
		prof.append_array([[y + 8.0, 1.4], [y + 8.2, 1.75], [y + 8.9, 1.75], [y + 9.1, 1.4]])
		y += 9.1
	prof.append_array([[h, 1.38], [h + 0.05, 0.0]])
	lathe(s, prof, 10, Bake.ASHLAR, STONE, foot)
	if not broken: return
	for i in 4:
		var a := rng.randf() * TAU
		rock(s, foot * Vector3(sin(a) * 0.6, h + 0.2 + i * 0.35, cos(a) * 0.6), Vector3(1.0, 1.5, 0.9) * (1.1 - i * 0.18), Bake.ASHLAR, STONE)


## A stretch of the low wall under the windows, an eighth of a side long. kind 0 to 2: how much of it still stands.
func _sill(s: Bake.Soup, xf: Transform3D, kind: int) -> void:
	var w := SIDE / 8.0
	var h: float = [0.7, 1.3, 2.1][kind]
	box(s, Vector3(w, h, 1.1), xf * at(Vector3(0, h * 0.5, 0)), Bake.ASHLAR, STONE)
	for k: float in [-0.5, 0.5]:
		var e: float = [0.35, 0.6, 0.9][kind] * rng.randf_range(0.5, 1.3)
		box(s, Vector3(w * 0.44, e, rng.randf_range(0.7, 1.0)), xf * at(Vector3(k * w * 0.5, h + e * 0.4, rng.randf_range(-0.1, 0.1)), Vector3(rng.randf_range(-0.12, 0.12), rng.randf_range(-0.2, 0.2), rng.randf_range(-0.16, 0.16))), Bake.ASHLAR, STONE * rng.randf_range(0.85, 1.05))


## The room as it was: high windows all round, and a steep roof.
func _lantern(s: Bake.Soup, up: Transform3D) -> void:
	for i in 8: _pier(s, up * at(_corner(i)), ROOM + 1.0, false)
	for j in 8:
		var m := up * _side(j)
		box(s, Vector3(SIDE, 2.2, 1.1), m * at(Vector3(0, 1.1, 0)), Bake.ASHLAR, STONE)
		box(s, Vector3(SIDE, 0.5, 1.7), m * at(Vector3(0, 2.4, 0)), Bake.ASHLAR, STONE * 0.86)
		for k: float in [-1.0, 1.0]: box(s, Vector3(0.6, ROOM - 2.0, 0.7), m * at(Vector3(k * SIDE / 6.0, ROOM * 0.5 + 1.0, 0)), Bake.ASHLAR, STONE * 0.9)
		for y: float in [18.0, 35.0]: box(s, Vector3(SIDE, 0.6, 0.6), m * at(Vector3(0, y, 0)), Bake.ASHLAR, STONE * 0.9)
		box(s, Vector3(SIDE + 1.4, 3.4, 2.4), m * at(Vector3(0, ROOM + 1.7, 0)), Bake.ASHLAR, STONE)
		box(s, Vector3(SIDE + 2.4, 0.9, 3.6), m * at(Vector3(0, ROOM + 3.6, 0)), Bake.ASHLAR, STONE * 0.84)
	var turn := up * at(Vector3.ZERO, Vector3(0, PI / 8.0, 0))
	var roof := [[ROOM + 4.0, 0.0], [ROOM + 4.0, 21.8], [ROOM + 5.0, 21.8], [ROOM + 12.0, 15.0], [ROOM + 20.0, 8.4], [ROOM + 28.0, 3.4], [ROOM + 32.0, 1.6], [ROOM + 32.2, 0.0]]
	lathe(s, roof, 8, Bake.WOOD, SLATE, turn)
	for i in 8:
		var o := _corner(i) / CORNER
		tube(s, range(2, 7).map(func(k: int) -> Vector3: return up * (o * roof[k][1] + Vector3.UP * roof[k][0])), [0.75, 0.65, 0.55, 0.45, 0.35], 6, Bake.ASHLAR, STONE * 0.9, 2)
	lathe(s, [[ROOM + 31.0, 1.9], [ROOM + 33.0, 2.1], [ROOM + 33.4, 0.9], [ROOM + 36.0, 0.6], [ROOM + 44.0, 0.0]], 8, Bake.ASHLAR, STONE, turn)


## What the blast left standing above the low walls: piers snapped off, a scrap of the windows and of the roof in the north.
func _ruin(s: Bake.Soup, up: Transform3D) -> void:
	for i in 8: _pier(s, up * at(_corner(i)), LEFT[i], true)
	for e: Array in [[3, 18.0, 0.0, 1.0], [3, 35.0, 0.45, 0.55], [4, 18.0, 0.0, 1.0], [4, 35.0, -0.2, 0.6], [5, 18.0, 0.32, 0.35]]:      # transoms: side, height, middle and length as shares of the side
		box(s, Vector3(SIDE * e[3], 0.6, 0.6), up * _side(e[0]) * at(Vector3(e[2] * SIDE * 0.5, e[1], 0), Vector3(0, 0, 0.0 if e[3] == 1.0 else 0.07)), Bake.ASHLAR, STONE * 0.9)
	for e: Array in [[3, -1.0, 21.0], [3, 1.0, 37.0], [4, -1.0, 36.0], [4, 1.0, 26.0], [2, 1.0, 9.0], [5, -1.0, 12.0], [5, 1.0, 19.0], [6, -1.0, 6.0]]:      # mullions
		box(s, Vector3(0.6, e[2], 0.7), up * _side(e[0]) * at(Vector3(e[1] * SIDE / 6.0, e[2] * 0.5, 0)), Bake.ASHLAR, STONE * 0.9)
	var p := _corner(3)
	box(s, Vector3(5.5, 3.2, 2.4), up * _side(3) * at(Vector3(SIDE * 0.5 - 2.4 if (_side(3) * Vector3(7, 0, 0)).distance_to(p) < 5.0 else 2.4 - SIDE * 0.5, 50.6, 0), Vector3(0, 0, 0.05)), Bake.ASHLAR, STONE)
	tube(s, [up * (p + Vector3.UP * 51.0), up * (p * 0.86 + Vector3.UP * 57.0), up * (p * 0.6 + Vector3.UP * 63.0)], [0.9, 0.75, 0.4], 6, Bake.ASHLAR, STONE, 3)


## The same room to stand in, in pieces, since doors and stairs are elsewhere on every visit. y = 0 is its floor.
func _tower_top() -> void:
	make("top_ruin", func(s: Bake.Soup) -> void: _ruin(s, Transform3D.IDENTITY), 2.5)
	for kind in 3: make("top_sill%d" % (kind + 1), func(s: Bake.Soup) -> void: _sill(s, Transform3D.IDENTITY, kind), 1.2)
	make("top_ledge", func(s: Bake.Soup) -> void:             # the gallery outside one side, and the drop beyond it
		var edge := func(u: float, r: float) -> Vector3:
			var a := (u - 0.5) * TAU / 8.0
			return Vector3(sin(a) * r, 0, HALF - cos(a) * r)
		b.patch(s, 8, 3, func(u: float, v: float) -> Vector3: return Vector3((0.5 - u) * SIDE, 0, 0).lerp(edge.call(1.0 - u, 22.6), v) + Vector3.DOWN * 0.04, Bake.FLAG)
		b.patch(s, 8, 4, func(u: float, v: float) -> Vector3: return edge.call(u, 22.6 - (1.0 - v) * 4.0) + Vector3.DOWN * (0.04 + (1.0 - v) * 12.0), Bake.ASHLAR)
		for i in 5:
			if i == 3: continue
			var a := ((i + 0.5) / 5.0 - 0.5) * TAU / 8.0
			box(s, Vector3(2.2, 1.1, 0.8), at(Vector3(sin(a) * 22.0, 0.5, HALF - cos(a) * 22.0), Vector3(0, -a, 0)), Bake.ASHLAR, STONE), 1.5, false)
	make("top_gate", func(s: Bake.Soup) -> void:              # round an opening 8 m wide
		for k: float in [-1.0, 1.0]:
			box(s, Vector3(1.5, 5.4, 1.8), at(Vector3(k * 4.75, 2.7, 0)), Bake.ASHLAR, STONE)
			box(s, Vector3(1.9, 0.6, 2.2), at(Vector3(k * 4.75, 0.3, 0)), Bake.ASHLAR, STONE * 0.86)
			box(s, Vector3(1.9, 0.5, 2.2), at(Vector3(k * 4.75, 5.2, 0)), Bake.ASHLAR, STONE * 0.86), 1.2)
	make("top_arch", func(s: Bake.Soup) -> void:              # over it
		for i in 7: box(s, Vector3(1.62, 1.2 + 0.25 * (i % 2), 1.7), at(Vector3((i - 3) * 1.6, 5.95 + rng.randf_range(-0.05, 0.05), 0), Vector3(0, 0, rng.randf_range(-0.03, 0.03))), Bake.ASHLAR, STONE * rng.randf_range(0.88, 1.04)), 1.2)
	make("top_house", func(s: Bake.Soup) -> void:             # over the head of a stair, seen from inside the room only
		for k: float in [-1.0, 1.0]:
			box(s, Vector3(0.9, 5.4, 6.0), at(Vector3(k * 5.0, 2.7, -3.7)), Bake.ASHLAR, STONE)
			box(s, Vector3(6.6, 0.35, 7.0), at(Vector3(k * 2.8, 6.9, -3.8), Vector3(0, 0, -k * 0.5)), Bake.WOOD, SLATE)
		for i in 5: box(s, Vector3(10.0 - i * 2.0, 0.65, 0.8), at(Vector3(0, 5.5 + i * 0.6, -1.0)), Bake.ASHLAR, STONE), 1.5)


## 251 m to the floor of the room at its top (_lantern), and 80 across at the foot. Made to be looked up at.
func _great_tower(s: Bake.Soup) -> void:
	var prof := [[-1.0, 40.0], [6.0, 39.0], [8.0, 36.0], [84.0, 32.0], [89.0, 36.5], [97.0, 36.5], [99.0, 29.0], [148.0, 25.5], [153.0, 29.5], [160.0, 29.5], [162.0, 23.0], [203.0, 20.5], [207.0, 24.0], [213.0, 24.0], [215.0, 18.5], [240.0, 17.5], [247.0, 22.0], [TOP - 0.1, 22.6], [TOP, 22.6], [TOP + 0.05, 0.0]]
	var fine := []                           # enough rings for the shade to have something to lie on
	for i in prof.size() - 1:
		var m := maxi(1, int((prof[i + 1][0] - prof[i][0]) / 9.0))
		for k in m: fine.append([lerpf(prof[i][0], prof[i + 1][0], float(k) / m), lerpf(prof[i][1], prof[i + 1][1], float(k) / m)])
	fine.append(prof[-1])
	lathe(s, fine, 28, Bake.ASHLAR, STONE)
	var wide := func(y: float) -> float:
		for i in prof.size() - 1:
			if y <= prof[i + 1][0]: return lerpf(prof[i][1], prof[i + 1][1], (y - prof[i][0]) / (prof[i + 1][0] - prof[i][0]))
		return 0.0
	for i in 8:
		var a := i * TAU / 8.0
		var o := Vector3(sin(a), 0, cos(a))
		for e: Array in [[8.0, 74.0, 4.8], [99.0, 46.0, 3.8], [162.0, 38.0, 3.0]]:      # ribs that climb each stage
			var lean := atan2(wide.call(e[0]) - wide.call(e[0] + e[1]), e[1])
			box(s, Vector3(e[2], e[1], e[2] * 1.3), at(o * wide.call(e[0] + e[1] * 0.5) + Vector3.UP * (e[0] + e[1] * 0.5), Vector3(-lean, a, 0)), Bake.ASHLAR, STONE * 0.94)
			gem(s, o * (wide.call(e[0] + e[1]) + 0.6) + Vector3.UP * (e[0] + e[1]), Vector3.UP, e[2] * 0.8, e[2] * 3.0, Bake.WOOD, SLATE, 4)
		var b2 := a + PI / 8.0
		var w := Vector3(sin(b2), 0, cos(b2))
		for y: float in [24.0, 44.0, 64.0, 108.0, 122.0, 136.0, 171.0, 183.0, 195.0, 222.0, 233.0]:
			s.glow = 0.9
			box(s, Vector3(2.2, 6.0, 0.9), at(w * (wide.call(y) * 0.985) + Vector3.UP * y, Vector3(0, b2, 0)), Bake.BONE, Color(0.85, 0.5, 0.22))
			s.glow = 0.0
			box(s, Vector3(3.6, 0.8, 1.9), at(w * wide.call(y) + Vector3.UP * (y - 3.4), Vector3(0, b2, 0)), Bake.ASHLAR, STONE * 0.8)
			box(s, Vector3(3.6, 0.8, 1.9), at(w * wide.call(y) + Vector3.UP * (y + 3.4), Vector3(0, b2, 0)), Bake.ASHLAR, STONE * 0.8)
		if i % 2 == 0:                       # turrets that hang on its shoulders
			_spire(s, 5.0, 40.0, 12, w * 34.0 + Vector3.UP * 88.0)
			_spire(s, 4.0, 34.0, 10, w * 27.4 + Vector3.UP * 152.0)
	for e: Array in [[97.0, 36.0, 40], [160.0, 29.0, 32], [213.0, 23.5, 26]]:
		for i in int(e[2]):
			var a: float = (i + 0.5) * TAU / e[2]
			box(s, Vector3(2.9, 2.8, 1.2), at(Vector3(sin(a) * e[1], e[0] + 1.2, cos(a) * e[1]), Vector3(0, a, 0)), Bake.ASHLAR, STONE)
	for i in 40:                              # the gallery's rail, low: the room behind it must be seen from the street
		var a := (i + 0.5) * TAU / 40.0
		box(s, Vector3(2.2, 1.1, 0.8), at(Vector3(sin(a) * 22.0, TOP + 0.5, cos(a) * 22.0), Vector3(0, a, 0)), Bake.ASHLAR, STONE)


func _shift(s: Bake.Soup, from: int, by: Vector3) -> void:
	for i in range(from, s.v.size()): s.v[i] += by


## A lit window with its sill and lintel, on a wall that faces +Z.
func _window(s: Bake.Soup, p: Vector3, size: Vector2) -> void:
	s.glow = 0.8
	box(s, Vector3(size.x, size.y, 0.2), at(p), Bake.BONE, Color(0.85, 0.5, 0.22))
	s.glow = 0.0
	box(s, Vector3(0.22, size.y, 0.4), at(p), Bake.ASHLAR, STONE * 0.7)
	for y: float in [-0.5, 0.5]: box(s, Vector3(size.x * 1.45, 0.6, 0.9), at(p + Vector3.UP * y * (size.y + 0.6)), Bake.ASHLAR, STONE * 0.8)


## A great block of masonry with courses and battlements in keeping with its size. Stands on `foot`, front +Z.
func _mass(s: Bake.Soup, size: Vector3, foot: Vector3) -> void:
	for k: float in [1.0, -1.0]:
		b.patch(s, int(size.x / 4.5), int(size.y / 4.5), func(u: float, v: float) -> Vector3:
			return foot + Vector3((u - 0.5) * size.x * k, v * size.y, size.z * 0.5 * k), Bake.ASHLAR)
		b.patch(s, 4, int(size.y / 4.5), func(u: float, v: float) -> Vector3:
			return foot + Vector3(size.x * 0.5 * k, v * size.y, (0.5 - u) * size.z * k), Bake.ASHLAR)
	box(s, Vector3(size.x, 0.2, size.z), at(foot + Vector3.UP * (size.y - 0.1)), Bake.FLAG, STONE)
	for e: Array in [[0.5, 1.6, 1.4], [size.y * 0.5, 0.8, 0.9], [size.y - 2.2, 1.6, 1.6]]:
		box(s, Vector3(size.x + e[2], e[1], size.z + e[2]), at(foot + Vector3.UP * e[0]), Bake.ASHLAR, STONE * 0.84)
	var n := int(size.x / 3.4)
	for i in n: box(s, Vector3(1.9, 2.2, 1.0), at(foot + Vector3((i + 0.5) * size.x / n - size.x * 0.5, size.y + 1.0, size.z * 0.5 + 0.1)), Bake.ASHLAR, STONE)


## A tall round tower with lit slits and a steep roof. h = to its battlements.
func _spire(s: Bake.Soup, r: float, h: float, sides: int, foot: Vector3) -> void:
	var n := s.v.size()
	var prof := [[-0.5, r * 1.12], [2.0, r * 1.08], [2.6, r]]
	for i in 5: prof.append([lerpf(2.6, h * 0.86, (i + 1) / 5.0), r * lerpf(1.0, 0.95, (i + 1) / 5.0)])
	prof.append_array([[h * 0.86 + r * 0.5, r * 1.16], [h, r * 1.18], [h + 0.05, 0.0]])
	lathe(s, prof, sides, Bake.ASHLAR, STONE)
	for i in sides:
		var a := (i + 0.5) * TAU / sides
		box(s, Vector3(r * 0.26, r * 0.32, r * 0.16), at(Vector3(sin(a) * r * 1.1, h + r * 0.14, cos(a) * r * 1.1), Vector3(0, a, 0)), Bake.ASHLAR, STONE)
	lathe(s, [[h + 0.2, 0.0], [h + 0.2, r * 1.0], [h + r * 1.2, r * 0.66], [h + r * 2.6, r * 0.3], [h + r * 4.2, 0.0]], sides, Bake.WOOD, SLATE)
	for i in 3:
		for a: float in [-0.5, 0.5]:
			s.glow = 0.8
			box(s, Vector3(r * 0.16, r * 0.62, 0.3), at(Vector3(sin(a) * r, h * (0.36 + 0.17 * i), cos(a) * r) * Vector3(0.99, 1, 0.99), Vector3(0, a, 0)), Bake.BONE, Color(0.85, 0.5, 0.22))
			s.glow = 0.0
	_shift(s, n, foot)


func _rampart(s: Bake.Soup, w: float, h: float, thick := 2.2) -> void:
	_wall_block(s, Vector3(w, h, thick), Vector3.ZERO)
	var n := int(w / 2.0)
	for i in n:
		for k: float in [-1.0, 1.0]: box(s, Vector3(1.1, 0.95, 0.42), at(Vector3((i + 0.5) * w / n - w * 0.5, h + 0.45, k * (thick * 0.5 - 0.1))), Bake.ASHLAR, STONE)
	box(s, Vector3(w, 0.28, thick + 0.45), at(Vector3(0, h - 0.5, 0)), Bake.ASHLAR, STONE * 0.85)
	box(s, Vector3(w, 0.9, thick + 0.5), at(Vector3(0, 0.2, 0)), Bake.ASHLAR, STONE * 0.85)


## Masonry with enough points in it to take shade. Stands on `foot`, front +Z.
func _wall_block(s: Bake.Soup, size: Vector3, foot: Vector3) -> void:
	for k: float in [1.0, -1.0]:
		b.patch(s, maxi(2, int(size.x / 2.0)), maxi(2, int(size.y / 1.6)), func(u: float, v: float) -> Vector3:
			return foot + Vector3((u - 0.5) * size.x * k, v * size.y, size.z * 0.5 * k), Bake.ASHLAR)
		b.patch(s, 2, maxi(2, int(size.y / 1.6)), func(u: float, v: float) -> Vector3:
			return foot + Vector3(size.x * 0.5 * k, v * size.y, (0.5 - u) * size.z * k), Bake.ASHLAR)
	box(s, Vector3(size.x, 0.1, size.z), at(foot + Vector3.UP * (size.y - 0.04)), Bake.FLAG, STONE)


## Round tower with a jutting crown and a pointed roof.
func _tower(s: Bake.Soup, r: float, h: float, sides: int, roof: Color) -> void:
	lathe(s, [[-0.3, r * 1.18], [1.2, r * 1.1], [1.5, r], [h * 0.5, r * 0.98], [h * 0.8, r * 0.97], [h * 0.86, r * 1.16], [h, r * 1.18], [h + 0.02, 0.0]], sides, Bake.ASHLAR, STONE)
	for i in sides:
		var a := (i + 0.5) * TAU / sides
		box(s, Vector3(r * 0.34, 0.8, 0.34), at(Vector3(sin(a) * r * 1.08, h + 0.4, cos(a) * r * 1.08), Vector3(0, a, 0)), Bake.ASHLAR, STONE)
	lathe(s, [[h + 0.3, 0.0], [h + 0.3, r * 1.02], [h + r * 1.3, r * 0.5], [h + r * 2.5, 0.0]], sides, Bake.WOOD, roof)


## Block with an arched way through it along Z. w = opening, spring = where the arch begins.
func _arch(s: Bake.Soup, w: float, spring: float, width: float, h: float, thick: float) -> void:
	var r := w * 0.5
	var side := (width - w) * 0.5
	for k: float in [-1.0, 1.0]: _wall_block(s, Vector3(side, h, thick), Vector3(k * (r + side * 0.5), 0, 0))
	const N := 10
	for k: float in [-1.0, 1.0]:
		for i in N:
			var a := PI * i / N
			var c := PI * (i + 1) / N
			var p := Vector3(-cos(a) * r, spring + sin(a) * r, thick * 0.5 * k)
			var q := Vector3(-cos(c) * r, spring + sin(c) * r, thick * 0.5 * k)
			var top := Vector3(q.x, h, q.z)
			var top0 := Vector3(p.x, h, p.z)
			var stone := _c(STONE, Bake.ASHLAR)
			var back := Vector3(0, h * 0.7, 0)
			tri(s, p, q, top, back, stone)
			tri(s, p, top, top0, back, stone)
			if k > 0.0:                              # underside of the vault, seen from below
				var p2 := Vector3(p.x, p.y, -p.z)
				var q2 := Vector3(q.x, q.y, -q.z)
				var above := (p + q2) * 0.5 + Vector3(-cos((a + c) * 0.5), sin((a + c) * 0.5), 0)
				tri(s, p, q, q2, above, stone)
				tri(s, p, q2, p2, above, stone)
			var m := (a + c) * 0.5
			box(s, Vector3(r * 0.3, 0.5, 0.35), at(Vector3(-cos(m) * (r + 0.22), spring + sin(m) * (r + 0.22), k * thick * 0.5), Vector3(0, 0, PI / 2 - m if true else 0.0)), Bake.ASHLAR, STONE * 1.15)
	box(s, Vector3(w + 0.2, 0.1, thick), at(Vector3(0, h - 0.04, 0)), Bake.FLAG, STONE)
	for i in int(width / 2.0):
		for k: float in [-1.0, 1.0]: box(s, Vector3(1.1, 0.95, 0.42), at(Vector3((i + 0.5) * width / int(width / 2.0) - width * 0.5, h + 0.45, k * (thick * 0.5 - 0.1))), Bake.ASHLAR, STONE)


# --- worn and held --------------------------------------------------------------------------------------
func worn_and_held() -> void:
	make("stick", func(s: Bake.Soup) -> void:
		tube(s, [Vector3(0, -0.22, 0), Vector3(0.02, 0.35, 0.01), Vector3(-0.02, 0.8, 0), Vector3(0.03, 1.15, 0.02)], [0.028, 0.034, 0.03, 0.016], 6, Bake.BARK, STONE * 1.3, 2, 0.08)
		tube(s, [Vector3(-0.01, 0.72, 0), Vector3(0.1, 0.9, 0.03)], [0.016, 0.006], 5, Bake.BARK, STONE * 1.3, 1), 0.3, false)
	make("basket", func(s: Bake.Soup) -> void:
		lathe(s, [[-0.42, 0.0], [-0.42, 0.13], [-0.3, 0.19], [-0.2, 0.21], [-0.2, 0.17], [-0.28, 0.0]], 12, Bake.CLOTH, THATCH * 0.9, Transform3D.IDENTITY, 0.06)
		ring(s, at(Vector3(0, -0.2, 0)), 0.19, 0.014, Bake.CLOTH, THATCH * 0.8, 0.0, PI, 10)
		for i in 5: ball(s, Vector3(sin(i * 2.4) * 0.09, -0.2, cos(i * 2.4) * 0.09), Vector3(0.06, 0.035, 0.06), 7, 4, Bake.BONE, Color(0.55, 0.33, 0.19)), 0.3, false)
	for e: Array in [["skirt_ochre", Color(0.56, 0.4, 0.16)], ["skirt_blue", Color(0.2, 0.28, 0.4)]]:
		make(e[0], func(s: Bake.Soup) -> void:            # around the hips of a standing figure
			lathe(s, [[0.98, 0.27], [0.86, 0.31], [0.6, 0.37], [0.34, 0.43], [0.34, 0.4], [0.8, 0.28]], 16, Bake.CLOTH, func(u: float, v: float) -> Color: return (e[1] as Color) * (0.9 + 0.16 * sin(u * TAU * 8.0)), Transform3D.IDENTITY, 0.07), 0.4, false)
	make("braid", func(s: Bake.Soup) -> void:              # over the right shoulder of a standing figure
		for i in 6: ball(s, Vector3(0.2 - 0.004 * i, 1.6 - i * 0.075, 0.2 + 0.012 * i), Vector3(0.05, 0.055, 0.05) * (1.0 - i * 0.05), 7, 4, Bake.CLOTH, Color(0.42, 0.24, 0.11))
		ball(s, Vector3(0.175, 1.14, 0.27), Vector3(0.03, 0.05, 0.03), 6, 4, Bake.CLOTH, Color(0.6, 0.2, 0.12)), 0.3, false)
	make("the_ember", func(s: Bake.Soup) -> void:          # small enough to follow a boy home
		s.glow = 5.0
		gem(s, Vector3.ZERO, Vector3(0.05, 1, 0), 0.16, 0.42, Bake.BONE, Color(1.0, 0.45, 0.12), 6)
		gem(s, Vector3.ZERO, Vector3(-0.04, -1, 0.03), 0.16, 0.3, Bake.BONE, Color(1.0, 0.38, 0.08), 6)
		s.glow = 0.0, 0.3, false)


# --- beasts ------------------------------------------------------------------------------------------------
## Four-legged body on a rig of its own. Every bone's rest is a plain offset, so a pose is just a turn about each joint.
## Bones named "handslot" sit at the muzzle: that is where foe.gd shows the glint before a bite.
func beast(id: String, o: Dictionary) -> void:
	rng.seed = hash(id)
	var up: float = o.leg                     # height of the shoulder joint
	var g: float = o.girth
	var sn: float = o.snout
	skel = Skeleton3D.new()
	skel.name = "Skeleton3D"
	var j := {}                               # joint -> [parent, place]
	j["root"] = ["", Vector3.ZERO]
	j["hips"] = ["root", Vector3(0, up + 0.04, -0.42)]
	j["chest"] = ["hips", Vector3(0, up + 0.06, 0.2)]
	j["neck"] = ["chest", Vector3(0, up + 0.16, 0.46)]
	j["head"] = ["neck", Vector3(0, up + 0.34, 0.68)]
	j["jaw"] = ["head", Vector3(0, up + 0.29, 0.76)]
	j["handslot.r"] = ["head", Vector3(0, up + 0.28, 0.8 + 0.28 * sn)]
	j["handslot.l"] = ["head", Vector3(0, up + 0.28, 0.8 + 0.28 * sn)]
	j["tail1"] = ["hips", Vector3(0, up + 0.09, -0.64)]
	j["tail2"] = ["tail1", Vector3(0, up - 0.04, -0.64 - 0.24 * o.tail_len)]
	for e: Array in [["l", 1.0], ["r", -1.0]]:
		var x: float = 0.13 * g * e[1]
		j["fore1." + e[0]] = ["chest", Vector3(x, up, 0.28)]
		j["fore2." + e[0]] = ["fore1." + e[0], Vector3(x, up * 0.54, 0.22)]
		j["fore3." + e[0]] = ["fore2." + e[0], Vector3(x, up * 0.13, 0.25)]
		j["hind1." + e[0]] = ["hips", Vector3(x, up, -0.46)]
		j["hind2." + e[0]] = ["hind1." + e[0], Vector3(x * 1.08, up * 0.58, -0.36)]
		j["hind3." + e[0]] = ["hind2." + e[0], Vector3(x * 1.08, up * 0.34, -0.58)]
		j["hind4." + e[0]] = ["hind3." + e[0], Vector3(x * 1.08, up * 0.08, -0.53)]
	for n: String in j:
		var i := skel.add_bone(n)
		var par: String = j[n][0]
		if par != "":
			skel.set_bone_parent(i, skel.find_bone(par))
			skel.set_bone_rest(i, Transform3D(Basis.IDENTITY, j[n][1] - j[par][1]))
	skel.reset_bone_poses()
	var fur: Color = o.fur
	var pale: Color = o.belly
	var coat := func(u: float, _v: float) -> Color:      # u = 0 faces up in _loft
		return fur.lerp(pale, smoothstep(0.62, 0.95, 0.5 - 0.5 * cos(u * TAU))) * (0.94 + 0.12 * sin(u * 57.0))
	var s := Bake.Soup.new()
	# Body and neck: [z, y, half width, half height]
	_loft(s, [[-0.7, 0.05, 0.02, 0.02], [-0.64, 0.05, 0.11, 0.13], [-0.46, 0.05, 0.16, 0.2], [-0.2, 0.02, 0.15, 0.18], [0.05, 0.0, 0.17, 0.23], [0.26, 0.02, 0.18, 0.26], [0.4, 0.1, 0.18, 0.26], [0.52, 0.2, 0.165, 0.215], [0.64, 0.29, 0.14, 0.165], [0.74, 0.34, 0.1, 0.11]].map(func(e: Array) -> Array:
		return [Vector3(0, up + e[1], e[0]), e[2] * g, e[3] * lerpf(1.0, g, 0.5)]), 12, coat, 0.07)
	_skin(s, 0, func(p: Vector3) -> Array:
		if p.z < 0.14: return ["hips", "chest", smoothstep(-0.34, 0.08, p.z)]
		if p.z < 0.52: return ["chest", "neck", smoothstep(0.3, 0.52, p.z)]
		return ["neck", "head", smoothstep(0.6, 0.72, p.z)])
	var n0 := s.v.size()
	_loft(s, [[0.62, 0.34, 0.05, 0.05], [0.67, 0.36, 0.125, 0.12], [0.78, 0.37, 0.12, 0.115], [0.86, 0.345, 0.085, 0.085], [0.9, 0.325, 0.058, 0.058], [1.03, 0.3, 0.046, 0.044], [1.08, 0.295, 0.03, 0.03], [1.09, 0.295, 0.004, 0.004]].map(func(e: Array) -> Array:
		return [Vector3(0, up + e[1], 0.62 + (e[0] - 0.62) * (sn if e[0] > 0.8 else 1.0)), e[2] * lerpf(1.0, g, 0.6), e[3] * lerpf(1.0, g, 0.6)]), 12, coat, 0.03)
	ball(s, Vector3(0, up + 0.315, 0.62 + 0.465 * sn), Vector3(0.028, 0.022, 0.022), 7, 5, Bake.LEATHER, Color(0.1, 0.09, 0.09))
	for k: float in [-1.0, 1.0]:
		var foot := Vector3(k * 0.075 * lerpf(1.0, g, 0.6), up + 0.44, 0.7)
		if o.mane:                                         # pointed ears, or round ones
			var tip := foot + Vector3(k * 0.035, o.ear, -0.03)
			for q: Array in [[Vector3(-0.045, 0, 0.0), Vector3(0.05, -0.02, 0.0)], [Vector3(0.05, -0.02, 0.0), Vector3(0.0, 0.0, -0.06)], [Vector3(0.0, 0.0, -0.06), Vector3(-0.045, 0, 0.0)]]: tri(s, foot + q[0], foot + q[1], tip, foot + Vector3(0, 0.03, -0.02), _c(fur * 0.75, Bake.CLOTH))
		else: ball(s, foot + Vector3(k * 0.05, 0.02, -0.02), Vector3(o.ear, o.ear, 0.02), 9, 6, Bake.LEATHER, Color(0.62, 0.42, 0.36))
	_skin(s, n0, func(_p: Vector3) -> Array: return ["head", "head", 0.0])
	n0 = s.v.size()
	_loft(s, [[0.74, 0.29, 0.05, 0.02], [0.86, 0.272, 0.05, 0.028], [1.0, 0.255, 0.034, 0.02], [1.05, 0.26, 0.004, 0.004]].map(func(e: Array) -> Array:
		return [Vector3(0, up + e[1], 0.62 + (e[0] - 0.62) * (sn if e[0] > 0.8 else 1.0)), e[2], e[3]]), 8, pale * 0.9, 0.0)
	for k: float in [-1.0, 1.0]: gem(s, Vector3(k * 0.024, up + 0.27, 0.62 + 0.4 * sn), Vector3(0, 1, 0.1), 0.008, 0.04, Bake.BONE, WAX, 4)
	_skin(s, n0, func(_p: Vector3) -> Array: return ["jaw", "jaw", 0.0])
	n0 = s.v.size()
	for k: float in [-1.0, 1.0]: gem(s, Vector3(k * 0.03, up + 0.29, 0.62 + 0.42 * sn), Vector3(0, -1, 0.1), 0.01, 0.055, Bake.BONE, WAX, 4)
	_skin(s, n0, func(_p: Vector3) -> Array: return ["head", "head", 0.0])
	n0 = s.v.size()
	for i in int(o.mane):                                 # ruff and ridge of longer fur, lying backward
		var z := lerpf(0.6, -0.1, float(i) / o.mane)
		var side := rng.randf_range(-1.0, 1.0) * smoothstep(-0.2, 0.4, z)
		var y := up + lerpf(0.2, 0.44, smoothstep(0.0, 0.62, z)) - absf(side) * 0.2
		gem(s, Vector3(side * 0.15, y, z), Vector3(side * 0.7, 0.42, -1.0), 0.05, rng.randf_range(0.16, 0.28), Bake.CLOTH, fur * rng.randf_range(0.7, 0.95), 4)
	_skin(s, n0, func(p: Vector3) -> Array: return ["chest", "neck", smoothstep(0.2, 0.5, p.z)])
	n0 = s.v.size()
	var tl: float = o.tail_len
	var tr: float = o.tail
	tube(s, [Vector3(0, up + 0.1, -0.6), Vector3(0, up + 0.02, -0.64 - 0.14 * tl), Vector3(0, up - 0.12, -0.64 - 0.3 * tl), Vector3(0, up - 0.3, -0.64 - 0.42 * tl)], [tr * 0.6, tr, tr * 0.95, 0.008], 8, Bake.CLOTH if o.mane else Bake.LEATHER, fur * 0.9 if o.mane else Color(0.6, 0.42, 0.36), 2, 0.1 if o.mane else 0.0)
	_skin(s, n0, func(p: Vector3) -> Array: return ["tail1", "tail2", smoothstep(-0.64 - 0.1 * tl, -0.64 - 0.3 * tl, p.z)])
	for e: String in ["l", "r"]:
		var spot := func(n: String) -> Vector3: return j[n + "." + e][1]
		var k := lerpf(1.0, g, 0.4)
		n0 = s.v.size()
		var f1: Vector3 = spot.call("fore1")
		tube(s, [f1 + Vector3(0, 0.08, 0), f1 + Vector3(0, -0.08, -0.01), spot.call("fore2"), spot.call("fore3"), Vector3(f1.x, 0.03, 0.28)], [0.075 * k, 0.09 * k, 0.05 * k, 0.034 * k, 0.04 * k], 7, Bake.CLOTH, fur * 0.92, 2)
		ball(s, Vector3(f1.x, 0.035, 0.31), Vector3(0.052, 0.036, 0.075) * k, 8, 5, Bake.CLOTH, fur * 0.7)
		_skin(s, n0, func(p: Vector3) -> Array:
			if p.y > up * 0.36: return ["fore2." + e, "fore1." + e, smoothstep(up * 0.46, up * 0.64, p.y)]
			return ["fore3." + e, "fore2." + e, smoothstep(up * 0.08, up * 0.2, p.y)])
		n0 = s.v.size()
		var h1: Vector3 = spot.call("hind1")
		tube(s, [h1 + Vector3(0, 0.1, 0.0), h1 + Vector3(0, -0.06, 0.04), spot.call("hind2"), spot.call("hind3"), spot.call("hind4"), Vector3(h1.x * 1.08, 0.03, -0.5)], [0.08 * k, 0.12 * k, 0.07 * k, 0.038 * k, 0.034 * k, 0.04 * k], 7, Bake.CLOTH, fur * 0.92, 2)
		ball(s, Vector3(h1.x * 1.08, 0.035, -0.47), Vector3(0.052, 0.036, 0.075) * k, 8, 5, Bake.CLOTH, fur * 0.7)
		_skin(s, n0, func(p: Vector3) -> Array:
			if p.y > up * 0.48: return ["hind2." + e, "hind1." + e, smoothstep(up * 0.52, up * 0.7, p.y)]
			if p.y > up * 0.2: return ["hind3." + e, "hind2." + e, smoothstep(up * 0.3, up * 0.42, p.y)]
			return ["hind4." + e, "hind3." + e, smoothstep(up * 0.05, up * 0.16, p.y)])
	var eyes := Bake.Soup.new()
	for k: float in [-1.0, 1.0]: ball(eyes, Vector3(k * 0.074 * lerpf(1.0, g, 0.6), up + 0.385, 0.815), Vector3(0.014, 0.017, 0.022), 6, 4, Bake.BONE, FIRE if o.mane else Color(0.06, 0.05, 0.05))
	_skin(eyes, 0, func(_p: Vector3) -> Array: return ["head", "head", 0.0])
	var mesh := ArrayMesh.new()
	b.emit(mesh, s, b.occluder([s]), 0.4, false)
	mesh.surface_set_name(0, "body")
	b.emit(mesh, eyes, null, 0.4, false)
	mesh.surface_set_name(1, "glow" if o.mane else "eyes")
	b.save(mesh, id)
	var root := Node3D.new()
	root.name = id
	root.add_child(skel)
	var mi := MeshInstance3D.new()
	mi.name = "Body"
	mi.mesh = load(Bake.OUT + id + ".res")
	var skin := Skin.new()
	for i in skel.get_bone_count(): skin.add_bind(i, skel.get_bone_global_rest(i).affine_inverse())
	mi.skin = skin
	skel.add_child(mi)
	mi.skeleton = NodePath("..")
	b.own(root, root)
	var ps := PackedScene.new()
	ps.pack(root)
	ResourceSaver.save(ps, Bake.OUT + id + ".scn", ResourceSaver.FLAG_COMPRESS)
	print("%-18s %d tris" % [id, s.v.size() / 3.0])
	root.free()


## Tube with an oval cross-section along Z. rows = [[centre, half width, half height], ...]. shag = how ragged the fur is.
func _loft(s: Bake.Soup, rows: Array, sides: int, c: Variant, shag: float) -> void:
	var w := []
	for i in rows.size() * sides: w.append(1.0 + rng.randf_range(-shag, shag))
	hull(s, sides, rows.size() - 1, func(u: float, v: float) -> Vector3:
		var i := roundi(v * (rows.size() - 1))
		var k: float = w[i * sides + roundi(u * sides) % sides]
		return rows[i][0] + Vector3(-sin(u * TAU) * rows[i][1], cos(u * TAU) * rows[i][2], 0) * k, Bake.CLOTH, c)


## Ties every corner added since `from` to bones: fn(point) -> [bone, other bone, share of the other].
func _skin(s: Bake.Soup, from: int, fn: Callable) -> void:
	for i in range(from, s.v.size()):
		var e: Array = fn.call(s.v[i])
		s.b.append([PackedInt32Array([skel.find_bone(e[0]), skel.find_bone(e[1]), 0, 0]), PackedFloat32Array([1.0 - e[2], e[2], 0, 0])])


# --- how beasts move -------------------------------------------------------------------------------------------
## Clip names match those of the two-legged foes, so foe.gd needs no special cases.
func clips() -> void:
	var lib := AnimationLibrary.new()
	for e: Array in [["Idle", 2.4, true], ["Idle_Combat", 1.6, true], ["Walking_A", 0.9, true], ["Walking_Backwards", 0.9, true], ["Running_A", 0.5, true], ["Running_C", 0.5, true],
			["Hit_A", 0.5, false], ["Hit_B", 0.8, false], ["Death_A", 0.8, false], ["Bite", 0.9, false], ["Pounce", 1.2, false], ["Howl", 2.6, false], ["Cower", 1.2, true]]:
		var a := Animation.new()
		a.length = e[1]
		a.loop_mode = Animation.LOOP_LINEAR if e[2] else Animation.LOOP_NONE
		var n := ceili(e[1] * 24.0)
		var tracks := {}
		for i in n + 1:
			var t := float(i) / n
			var p := _pose(e[0], t)
			for bone: String in ["root", "hips", "chest", "neck", "head", "jaw", "tail1", "tail2", "fore1.l", "fore1.r", "fore2.l", "fore2.r", "fore3.l", "fore3.r", "hind1.l", "hind1.r", "hind2.l", "hind2.r", "hind3.l", "hind3.r", "hind4.l", "hind4.r"]:
				if not tracks.has(bone):
					tracks[bone] = a.add_track(Animation.TYPE_ROTATION_3D)
					a.track_set_path(tracks[bone], NodePath("Skeleton3D:" + bone))
				a.rotation_track_insert_key(tracks[bone], t * e[1], Quaternion.from_euler(p.get(bone, Vector3.ZERO)))
			if not tracks.has("move"):
				tracks["move"] = a.add_track(Animation.TYPE_POSITION_3D)
				a.track_set_path(tracks["move"], NodePath("Skeleton3D:root"))
			a.position_track_insert_key(tracks["move"], t * e[1], p.get("move", Vector3.ZERO))
		lib.add_animation(e[0], a)
	ResourceSaver.save(lib, Bake.OUT + "animations_beast.res", ResourceSaver.FLAG_COMPRESS)


## Turns about X: positive tips the front down and swings a leg back.
func _pose(clip: String, t: float) -> Dictionary:
	var p := {}
	var w := t * TAU
	var x := func(n: String, a: float) -> void: p[n] = (p.get(n, Vector3.ZERO) as Vector3) + Vector3(a, 0, 0)
	var legs := func(n: String, a: float) -> void:
		for e: String in ["l", "r"]: x.call(n + "." + e, a)
	var crouch := func(k: float) -> void:                 # sinks with the paws still under the body
		p["move"] = (p.get("move", Vector3.ZERO) as Vector3) + Vector3(0, -0.16 * k, 0)
		legs.call("fore1", 0.55 * k)
		legs.call("fore2", -1.0 * k)
		legs.call("fore3", 0.45 * k)
		legs.call("hind1", -0.5 * k)
		legs.call("hind2", 0.95 * k)
		legs.call("hind3", -0.9 * k)
		legs.call("hind4", 0.45 * k)
	match clip:
		"Idle":
			x.call("chest", 0.02 * sin(w))
			x.call("neck", 0.05 + 0.04 * sin(w + 0.6))
			p["head"] = Vector3(0.03 * sin(w), 0.16 * sin(w), 0)
			p["tail1"] = Vector3(0, 0.14 * sin(w * 2.0), 0)
			p["tail2"] = Vector3(0, 0.18 * sin(w * 2.0 - 0.7), 0)
		"Idle_Combat", "Cower":
			var low := 1.0 if clip == "Cower" else 0.45
			crouch.call(low + 0.06 * sin(w))
			x.call("neck", 0.5 * low + 0.2)
			x.call("head", -0.3 * low - 0.1)
			x.call("jaw", 0.0 if clip == "Cower" else 0.16 + 0.06 * sin(w * 3.0))
			x.call("tail1", 0.55 if clip == "Cower" else -0.25)
			p["tail2"] = Vector3(0.1, 0.12 * sin(w), 0)
			if clip == "Cower": p["move"] += Vector3(0.008 * sin(w * 9.0), 0, 0)
		"Walking_A", "Walking_Backwards":
			var d := 1.0 if clip == "Walking_A" else -1.0
			for e: Array in [["fore", "l", 0.0], ["fore", "r", 0.5], ["hind", "r", 0.12], ["hind", "l", 0.62]]: _step(x, e[0], e[1], d * w + e[2] * TAU, 0.42, 0.55, d)
			p["move"] = Vector3(0, -0.02 + 0.015 * cos(w * 2.0), 0)
			x.call("neck", 0.18 + 0.04 * sin(w * 2.0))
			p["tail1"] = Vector3(-0.05, 0.12 * sin(w), 0)
			p["hips"] = Vector3(0, 0.05 * sin(w), 0.03 * sin(w))
		"Running_A", "Running_C":                         # gallop: fore pair and hind pair apart, the back bending between them
			for e: Array in [["fore", "l", 0.0], ["fore", "r", 0.12], ["hind", "l", 0.52], ["hind", "r", 0.62]]: _step(x, e[0], e[1], w + e[2] * TAU, 0.85, 1.1, 1.0)
			p["move"] = Vector3(0, 0.06 * sin(w + 0.9), 0)
			x.call("root", 0.07 * sin(w))
			x.call("chest", 0.2 * sin(w + 1.2))
			x.call("neck", 0.25 - 0.16 * sin(w + 1.2))
			x.call("head", -0.12)
			x.call("tail1", -0.75 + 0.15 * sin(w))
			x.call("tail2", 0.25 * sin(w - 0.8))
		"Hit_A", "Hit_B":
			var k := sin(minf(t * 3.2, 1.0) * PI * 0.5) * (1.0 - smoothstep(0.45, 1.0, t)) * (1.0 if clip == "Hit_A" else 1.5)
			crouch.call(0.5 * k)
			p["neck"] = Vector3(-0.35 * k, 0.5 * k, 0)
			p["head"] = Vector3(-0.2 * k, 0.3 * k, 0.25 * k)
			p["hips"] = Vector3(0, -0.2 * k, 0.12 * k)
			x.call("jaw", 0.4 * k)
			p["move"] += Vector3(0, 0, -0.12 * k)
		"Death_A":
			var k := smoothstep(0.0, 0.75, t)
			crouch.call(0.7 * sin(k * PI) + 0.25 * k)
			p["root"] = Vector3(0, 0, 1.45 * k)            # over onto its side
			p["move"] = Vector3(-0.3 * k, 0.12 * k + 0.1 * sin(k * PI), 0)
			x.call("neck", -0.3 * k)
			x.call("head", 0.25 * k)
			x.call("jaw", 0.3 * k)
			x.call("tail1", 0.4 * k)
		"Bite":                                            # coils until 0.36 s, snaps at 0.45 s
			var coil := smoothstep(0.0, 0.34, t) * (1.0 - smoothstep(0.4, 0.5, t))
			var snap := smoothstep(0.4, 0.5, t) * (1.0 - smoothstep(0.6, 1.0, t))
			crouch.call(0.9 * coil + 0.2 * snap)
			p["move"] += Vector3(0, 0, -0.16 * coil + 0.24 * snap)
			x.call("neck", -0.35 * coil + 0.35 * snap)
			x.call("head", 0.1 * coil - 0.2 * snap)
			x.call("jaw", 0.75 * coil + 0.05 * snap)
			p["chest"] = Vector3(-0.1 * snap, 0, 0)
			x.call("tail1", -0.5 * coil)
		"Pounce":                                          # coils, flies from 0.45 s, lands at 0.72 s
			var coil := smoothstep(0.0, 0.3, t) * (1.0 - smoothstep(0.36, 0.44, t))
			var fly := smoothstep(0.36, 0.46, t) * (1.0 - smoothstep(0.55, 0.63, t))
			var land := smoothstep(0.56, 0.64, t) * (1.0 - smoothstep(0.7, 1.0, t))
			crouch.call(1.15 * coil + 0.85 * land)
			p["move"] += Vector3(0, 0.12 * fly, -0.18 * coil)
			x.call("root", -0.3 * fly + 0.12 * land)
			legs.call("fore1", -1.1 * fly)
			legs.call("fore2", 0.35 * fly)
			legs.call("hind1", 0.95 * fly)
			legs.call("hind2", -0.3 * fly)
			x.call("neck", 0.15 * fly + 0.3 * land - 0.2 * coil)
			x.call("jaw", 0.6 * coil + 0.7 * fly)
			x.call("tail1", -0.8 * fly - 0.3 * coil)
		"Howl":
			var k := smoothstep(0.0, 0.2, t) * (1.0 - smoothstep(0.82, 1.0, t))
			x.call("neck", -0.75 * k)
			x.call("head", -0.55 * k)
			x.call("jaw", (0.42 + 0.06 * sin(w * 5.0)) * k)
			x.call("chest", -0.12 * k)
			x.call("tail1", -0.2 * k)
	return p


## One leg of a gait. The paw is on the ground for the backward half of the swing and folded for the forward half.
func _step(x: Callable, leg: String, side: String, w: float, swing: float, fold: float, dirn: float) -> void:
	var s := sin(w)
	var lift := maxf(0.0, -cos(w) * dirn) * fold
	x.call(leg + "1." + side, s * swing)
	if leg == "fore":
		x.call("fore2." + side, lift * 1.0)
		x.call("fore1." + side, -lift * 0.35)
		x.call("fore3." + side, lift * 0.6)
	else:
		x.call("hind2." + side, lift * 0.75)
		x.call("hind1." + side, -lift * 0.45)
		x.call("hind3." + side, -lift * 0.6)
		x.call("hind4." + side, lift * 0.5)

extends RefCounted
## Everything that sets one look apart from another: walls, pillars, floors, breakables, landmarks and what lies about.
## scripts/data/looks.gd says which look uses what. Run through tools/bake_art.gd ("-- looks" for only these).

const Bake := preload("res://tools/bake_art.gd")
const GOLD := Color(0.74, 0.62, 0.34)
const IRON := Color(0.33, 0.32, 0.33)
const IVORY := Color(0.56, 0.52, 0.45)
const ICE := Color(0.47, 0.6, 0.72)
const STONE := Color(0.5, 0.5, 0.5)
const DARKWOOD := Color(0.36, 0.27, 0.2)
const AMBER := Color(0.95, 0.6, 0.2)
const WAX := Color(0.75, 0.68, 0.55)
const FIRE := Color(1.0, 0.62, 0.25)
const SHELF := 4.0 / 6.0            # distance between boards, as drawn in the "books" surface

var b                       # the running tools/bake_art.gd
var rng := RandomNumberGenerator.new()


func bake(baker: SceneTree) -> void:
	b = baker
	walls()
	pillars()
	floors()
	fixtures()
	breakables()
	landmarks()
	scatter()


## Builds one mesh: fn adds to the soup. ground = the floor darkens its foot.
func make(id: String, fn: Callable, reach := 0.6, ground := true) -> void:
	rng.seed = hash(id)
	var s := Bake.Soup.new()
	fn.call(s)
	var out := ArrayMesh.new()
	b.emit(out, s, b.occluder([s]), reach, ground)
	b.save(out, id)
	if s.v.size() / 3 > 2200: print("%-18s %d tris" % [id, s.v.size() / 3])


# --- shapes ----------------------------------------------------------------------------------
func _c(c: Color, layer: int) -> Color:
	return Color(c.r, c.g, c.b, layer)


## Flat triangle that faces away from `inside`.
func tri(s: Bake.Soup, p: Vector3, q: Vector3, r: Vector3, inside: Vector3, c: Color) -> void:
	var n := (r - p).cross(q - p)
	if n.length_squared() < 1e-12: return
	if n.dot((p + q + r) / 3.0 - inside) < 0.0:
		var t := q
		q = r
		r = t
		n = -n
	n = n.normalized()
	s.tri([p, q, r], [n, n, n], [c, c, c])


## Smooth closed surface: fn(turn 0..1, up 0..1) -> point, seen from outside. paint(turn, up) -> colour, or one colour.
func hull(s: Bake.Soup, nu: int, nv: int, fn: Callable, layer: int, paint: Variant) -> void:
	var p := []
	var c := []
	for j in nv + 1:
		for i in nu:
			p.append(fn.call(float(i) / nu, float(j) / nv))
			c.append(_c(paint.call(float(i) / nu, float(j) / nv) if paint is Callable else paint, layer))
	var nm := []
	for j in nv + 1:
		for i in nu:
			var dx: Vector3 = p[j * nu + (i + 1) % nu] - p[j * nu + (i + nu - 1) % nu]
			var dy: Vector3 = p[mini(j + 1, nv) * nu + i] - p[maxi(j - 1, 0) * nu + i]
			var n := dx.cross(dy)
			nm.append(n.normalized() if n.length_squared() > 1e-14 else Vector3.ZERO)
	for j: int in [0, nv]:                      # poles have no width to take a normal from
		for i in nu:
			if nm[j * nu + i] == Vector3.ZERO: nm[j * nu + i] = (p[j * nu + i] - p[(1 if j == 0 else nv - 1) * nu + i]).normalized()
	for j in nv:
		for i in nu:
			var k := (i + 1) % nu
			var q := [(j + 1) * nu + i, (j + 1) * nu + k, j * nu + k, j * nu + i]
			for t: Array in [[q[0], q[1], q[2]], [q[0], q[2], q[3]]]:
				if p[t[0]].is_equal_approx(p[t[1]]) or p[t[1]].is_equal_approx(p[t[2]]) or p[t[0]].is_equal_approx(p[t[2]]): continue
				s.tri([p[t[0]], p[t[1]], p[t[2]]], [nm[t[0]], nm[t[1]], nm[t[2]]], [c[t[0]], c[t[1]], c[t[2]]])


## Turned shape. prof = [[height, radius], ...] from the foot up.
func lathe(s: Bake.Soup, prof: Array, sides: int, layer: int, c: Variant, xf := Transform3D.IDENTITY, flutes := 0.0) -> void:
	hull(s, sides, prof.size() - 1, func(u: float, v: float) -> Vector3:
		var e: Array = prof[roundi(v * (prof.size() - 1))]
		var r: float = e[1] * (1.0 - flutes * (roundi(u * sides) % 2))
		return xf * Vector3(sin(u * TAU) * r, e[0], cos(u * TAU) * r), layer, c)


## Smooth hose through the points.
func tube(s: Bake.Soup, pts: Array, radii: Array, sides: int, layer: int, c: Variant, steps := 3, lumps := 0.0) -> void:
	var line: Array[Vector3] = []
	var rad: Array[float] = []
	for i in pts.size() - 1:
		for k in steps:
			var t := float(k) / steps
			line.append((pts[i] as Vector3).cubic_interpolate(pts[i + 1], pts[maxi(i - 1, 0)], pts[mini(i + 2, pts.size() - 1)], t))
			rad.append(lerpf(radii[i], radii[i + 1], t))
	line.append(pts[-1])
	rad.append(radii[-1])
	var frames: Array[Basis] = []
	var x := Vector3.ZERO
	for i in line.size():
		var y := (line[mini(i + 1, line.size() - 1)] - line[maxi(i - 1, 0)]).normalized()
		if i == 0: x = y.cross(Vector3.RIGHT if absf(y.x) < 0.8 else Vector3.BACK).normalized()
		x = (x - y * x.dot(y)).normalized()
		frames.append(Basis(x, y, x.cross(y)))
	var warts := []
	for i in line.size() * sides: warts.append(1.0 + rng.randf_range(-lumps, lumps))
	hull(s, sides, line.size() - 1, func(u: float, v: float) -> Vector3:
		var i := roundi(v * (line.size() - 1))
		var a := u * TAU
		return line[i] + frames[i] * Vector3(sin(a), 0, cos(a)) * rad[i] * warts[i * sides + roundi(u * sides) % sides], layer, c)


func ring(s: Bake.Soup, xf: Transform3D, r: float, thick: float, layer: int, c: Color, from := 0.0, to := TAU, n := 20) -> void:
	var pts := []
	var rad := []
	for i in n + 1:
		var a := lerpf(from, to, float(i) / n)
		pts.append(xf * Vector3(cos(a) * r, sin(a) * r, 0))
		rad.append(thick)
	tube(s, pts, rad, 6, layer, c, 1)


## Ball squashed by `size`.
func ball(s: Bake.Soup, at: Vector3, size: Vector3, nu: int, nv: int, layer: int, c: Variant) -> void:
	hull(s, nu, nv, func(u: float, v: float) -> Vector3:
		var e := v * PI
		return at + Vector3(sin(u * TAU) * sin(e), -cos(e), cos(u * TAU) * sin(e)) * size, layer, c)


## Six-sided shard standing on `at`, leaning along `up`.
func gem(s: Bake.Soup, at: Vector3, up: Vector3, r: float, h: float, layer: int, c: Color, sides := 6) -> void:
	up = up.normalized()
	var x := up.cross(Vector3.RIGHT if absf(up.x) < 0.8 else Vector3.BACK).normalized()
	var z := x.cross(up)
	var tip := at + up * h + (x * rng.randf_range(-0.25, 0.25) + z * rng.randf_range(-0.25, 0.25)) * r
	var rings := [[], []]
	s.block = true
	var turn := rng.randf() * TAU
	for i in sides:
		var a := turn + (i + rng.randf_range(-0.22, 0.22)) * TAU / sides
		var d := (x * sin(a) + z * cos(a)) * r * rng.randf_range(0.82, 1.12)
		rings[0].append(at + d * 0.84)
		rings[1].append(at + d + up * h * rng.randf_range(0.6, 0.76))
	for i in sides:
		var j := (i + 1) % sides
		var mid := at + up * h * 0.4
		var tone := c * rng.randf_range(0.82, 1.14)
		tone.a = c.a
		tone = _c(tone, layer)
		tri(s, rings[0][i], rings[0][j], rings[1][j], mid, tone)
		tri(s, rings[0][i], rings[1][j], rings[1][i], mid, tone)
		tri(s, rings[1][i], rings[1][j], tip, mid, tone)
	s.block = false


func box(s: Bake.Soup, size: Vector3, xf: Transform3D, layer: int, c: Color) -> void:
	for axis in 3:
		for k: float in [-1.0, 1.0]:
			var n := Vector3.ZERO
			n[axis] = k
			var p := Vector3.ZERO
			p[(axis + 1) % 3] = 1.0
			var q := n.cross(p) * k
			var e := [n - p - q, n + p - q, n + p + q, n - p + q].map(func(v: Vector3) -> Vector3: return xf * (v * size * 0.5))
			tri(s, e[0], e[1], e[2], xf.origin, _c(c, layer))
			tri(s, e[0], e[2], e[3], xf.origin, _c(c, layer))


## Rough lump of stone or coal.
func rock(s: Bake.Soup, at: Vector3, size: Vector3, layer: int, c: Color) -> void:
	s.block = true
	var turn := Basis(Vector3(rng.randf() - 0.5, 1, rng.randf() - 0.5).normalized(), rng.randf() * TAU)
	var p := []
	for e: Vector3 in [Vector3(0, 1, 0), Vector3(0, -1, 0), Vector3(1, 0.25, 0), Vector3(0.3, -0.2, 1), Vector3(-0.85, 0.2, 0.5), Vector3(-0.8, -0.2, -0.6), Vector3(0.35, 0.2, -1)]:
		p.append(at + turn * (e * rng.randf_range(0.75, 1.1)) * size)
	for i in 5:
		var j := (i + 1) % 5
		var tone := _c(c * rng.randf_range(0.8, 1.15), layer)
		tri(s, p[0], p[2 + i], p[2 + j], at, tone)
		tri(s, p[1], p[2 + i], p[2 + j], at, tone)
	s.block = false


## A skull of radius r at the origin of xf, looking along +Z.
func skull(s: Bake.Soup, xf: Transform3D, r: float, c := IVORY) -> void:
	var pit := func(d: Vector3) -> float:
		var e := 0.0
		for k: float in [-1.0, 1.0]: e = maxf(e, 1.0 - smoothstep(0.2, 0.36, d.distance_to(Vector3(k * 0.38, -0.02, 0.92).normalized())))
		return maxf(e, 0.8 * (1.0 - smoothstep(0.08, 0.2, d.distance_to(Vector3(0, -0.34, 0.94).normalized()))))
	var dir := func(u: float, v: float) -> Vector3:
		var e := v * PI
		return Vector3(sin(u * TAU) * sin(e), -cos(e), cos(u * TAU) * sin(e))
	hull(s, 14, 10, func(u: float, v: float) -> Vector3:
		var d: Vector3 = dir.call(u, v)
		var q: Vector3 = d * (1.0 - 0.3 * pit.call(d))
		if d.y < -0.25: q.x *= 0.72
		if d.y < -0.25 and d.z < 0.1: q.y *= 0.6
		q.z *= 1.12
		return xf * (q * r), Bake.BONE, func(u: float, v: float) -> Color: return c * (1.0 - 0.85 * pit.call(dir.call(u, v))))


func bone(s: Bake.Soup, p: Vector3, q: Vector3, r: float, c := IVORY) -> void:
	tube(s, [p, p.lerp(q, 0.14), p.lerp(q, 0.5), p.lerp(q, 0.86), q], [r * 1.5, r * 0.95, r * 0.75, r * 0.95, r * 1.5], 6, Bake.BONE, c, 1)
	for e: Vector3 in [p, q]: ball(s, e, Vector3.ONE * r * 1.7, 6, 4, Bake.BONE, c)


func candle(s: Bake.Soup, at: Vector3, h: float, r := 0.06) -> void:
	lathe(s, [[0.0, r * 1.5], [0.03, r * 1.25], [h * 0.6, r * 1.05], [h, r], [h + 0.005, 0.0]], 7, Bake.BONE, WAX, Transform3D(Basis.IDENTITY, at))
	s.glow = 6.0
	lathe(s, [[0.0, 0.01], [0.05, r * 0.42], [0.1, r * 0.34], [0.2, 0.0]], 6, Bake.BONE, FIRE, Transform3D(Basis.IDENTITY, at + Vector3.UP * (h + 0.02)))
	s.glow = 0.0


func book(s: Bake.Soup, xf: Transform3D, size: Vector3) -> void:
	var dye: Color = [Color(0.4, 0.15, 0.12), Color(0.16, 0.26, 0.19), Color(0.15, 0.2, 0.34), Color(0.42, 0.3, 0.18), Color(0.27, 0.19, 0.15)][rng.randi() % 5]
	box(s, size, xf, Bake.LEATHER, dye)
	box(s, Vector3(size.x * 0.94, size.y * 0.72, size.z * 1.02), xf * Transform3D(Basis.IDENTITY, Vector3(size.x * 0.05, 0, 0)), Bake.BONE, WAX * 0.85)


## Toadstool with glowing cap.
func toadstool(s: Bake.Soup, at: Vector3, h: float, r: float, glow := 1.6) -> void:
	var lean := Vector3(rng.randf_range(-0.25, 0.25), 1, rng.randf_range(-0.25, 0.25)) * h
	tube(s, [at, at + lean * 0.5 + Vector3(lean.x, 0, lean.z) * -0.15, at + lean], [r * 0.32, r * 0.2, r * 0.18], 6 if r > 0.13 else 4, Bake.BONE, Color(0.6, 0.5, 0.36), 2 if r > 0.13 else 1)
	s.glow = glow
	lathe(s, [[-0.02, r * 0.2], [-0.08 * r, r * 0.95], [0.12 * r, r], [0.42 * r, r * 0.78], [0.62 * r, r * 0.4], [0.68 * r, 0.0]], 9 if r > 0.13 else 6, Bake.BONE, func(_u: float, v: float) -> Color: return AMBER * lerpf(1.0, 0.62, v), Transform3D(Basis.IDENTITY, at + lean))
	s.glow = 0.0


## Half-round fungus growing out of a wall or trunk along `out`.
func bracket(s: Bake.Soup, at: Vector3, out: Vector3, r: float, glow := 1.5) -> void:
	var xf := Transform3D(Basis(out.cross(Vector3.UP).normalized() * -1.0, Vector3.UP, out), at)
	s.glow = glow
	hull(s, 7, 3, func(u: float, v: float) -> Vector3:
		var e := v * PI
		var d := Vector3(sin(u * TAU) * sin(e), -cos(e) * 0.28, cos(u * TAU) * sin(e) + 0.35)
		return xf * (d * r), Bake.BONE, func(_u: float, v: float) -> Color: return AMBER * lerpf(1.05, 0.5, v))
	s.glow = 0.0


## Root wandering from p to q, thick at p.
func root(s: Bake.Soup, p: Vector3, q: Vector3, r: float, sway: float, sides := 6, keep := Vector3.ONE) -> void:
	var pts := []
	var rad := []
	var n := 5
	var thin := r < 0.1                       # thin ones need no roundness
	for i in n + 1:
		var t := float(i) / n
		var w := sway * sin(t * PI)
		pts.append(p.lerp(q, t) + Vector3(rng.randf_range(-w, w), rng.randf_range(-w, w), rng.randf_range(-w, w)) * keep)
		rad.append(r * lerpf(1.0, 0.35, t) * rng.randf_range(0.88, 1.12))
	tube(s, pts, rad, 4 if thin else sides, Bake.BARK, STONE, 1 if thin else 2, 0.07)


## Hanging cloth with a ragged end.
func drape(s: Bake.Soup, w: float, top: float, length: float, z: float, c: Color, torn: float, trim := Color(0, 0, 0, 0)) -> void:
	const N := 16
	var ends := []
	for i in N + 1: ends.append(length * (1.0 - torn * rng.randf() * (1.3 if i % 3 == 0 else 0.6)))
	var at := func(u: float, v: float) -> Vector3:
		var l: float = ends[clampi(roundi(u * N), 0, N)]
		return Vector3((u - 0.5) * w * (1.0 - 0.06 * v), top - v * l, z + 0.05 * sin(u * 13.0) * (0.3 + v))
	for face: float in [1.0, -1.0]:
		for i in N:
			for j in 5:
				var q := []
				var col := []
				for e: Vector2 in [Vector2(i, j), Vector2(i + 1, j), Vector2(i + 1, j + 1), Vector2(i, j + 1)]:
					q.append(at.call(e.x / N, e.y / 5.0))
					col.append(_c(c * (1.0 - 0.3 * e.y / 5.0) * (0.86 + 0.14 * sin(e.x / N * 13.0 + 1.2)), Bake.CLOTH))
				if trim.a > 0.0 and (i == 0 or i == N - 1): col = col.map(func(_x: Color) -> Color: return _c(trim, Bake.CLOTH))
				var n: Vector3 = (q[3] - q[0]).cross(q[1] - q[0]).normalized() * face
				for t: Array in ([[0, 1, 2], [0, 2, 3]] if face > 0.0 else [[0, 2, 1], [0, 3, 2]]):
					s.tri([q[t[0]], q[t[1]], q[t[2]]], [n, n, n], [col[t[0]], col[t[1]], col[t[2]]])


func at(p: Vector3, turn := Vector3.ZERO, size := 1.0) -> Transform3D:
	return Transform3D(Basis.from_euler(turn).scaled(Vector3.ONE * size), p)


# --- walls -------------------------------------------------------------------------------------
func walls() -> void:
	for kind: String in ["plain", "rib", "niche", "ruin"]:
		rng.seed = hash(kind) + 5
		b.wall("wall_ossuary_" + kind, Bake.OSSUARY, kind, {"relief": 0.16})
		b.wall("wall_roots_" + kind, Bake.ROCK, kind, {"relief": 0.2, "extra": _wall_roots.bind(kind)})
		b.wall("wall_court_" + kind, Bake.MARBLE, kind, {"relief": 0.03, "depth": _court_depth.bind(kind), "extra": _court_gold.bind(kind)})
		var jag := []
		for i in 7: jag.append(rng.randf_range(-0.9, 0.35) if kind == "ruin" else rng.randf_range(-0.25, 0.75))
		b.wall("wall_glass_" + kind, Bake.GLASS, kind, {"relief": 0.42, "extra": _wall_shards.bind(kind), "top": func(u: float) -> float:
			var k := u * 6.0
			return 4.0 + lerpf(jag[floori(minf(k, 5.99))], jag[ceili(k)], fposmod(k, 1.0)) * smoothstep(0.0, 0.15, u) * smoothstep(0.0, 0.15, 1.0 - u)})
		shelf_wall("wall_shelf_" + kind, kind)


func _wall_roots(s: Bake.Soup, kind: String) -> void:
	var flat := Vector3(1, 1, 0.35)
	match kind:
		"rib":
			root(s, Vector3(-0.5, -0.2, 0.75), Vector3(0.9, 4.1, 0.5), 0.36, 0.5, 6, flat)
			root(s, Vector3(0.6, -0.2, 0.7), Vector3(-1.2, 3.9, 0.45), 0.26, 0.5, 5, flat)
			root(s, Vector3(0.1, 1.6, 0.65), Vector3(1.9, 2.6, 0.4), 0.15, 0.2, 5, flat)
		"niche":
			for k: float in [-1.0, 1.0]: root(s, Vector3(k * 1.35, -0.2, 0.68), Vector3(-k * 0.5, 3.35, 0.5), 0.24, 0.22, 8, flat)
		"ruin":
			root(s, Vector3(-1.7, 3.9, 0.2), Vector3(1.8, 0.0, 0.7), 0.3, 0.35, 8, flat)
			root(s, Vector3(1.5, 3.7, 0.2), Vector3(0.2, 0.1, 0.65), 0.17, 0.3, 6, flat)
		_:
			root(s, Vector3(-1.5, 4.0, 0.42), Vector3(-0.6, 0.0, 0.62), 0.14, 0.45, 5, flat)
			root(s, Vector3(1.0, 4.0, 0.42), Vector3(1.6, 1.0, 0.45), 0.09, 0.3, 5, flat)


func _court_depth(x: float, y: float, kind: String) -> float:
	if kind == "rib": return 0.03 * cos(x * 34.0) * (1.0 - smoothstep(0.38, 0.42, absf(x))) * smoothstep(0.6, 0.8, y)
	if kind == "niche": return 0.0
	var px := smoothstep(1.42, 1.5, absf(x))       # a sunken panel in a raised frame
	var py := maxf(smoothstep(2.92, 3.0, y), 1.0 - smoothstep(0.92, 1.0, y))
	return 0.1 * maxf(px, py) - 0.04


func _court_gold(s: Bake.Soup, kind: String) -> void:
	s.glow = 0.22                     # gilding must shine in a dim room, where real metal would only mirror the dark
	var rail := func(y: float, z: float, h: float, l := 4.0, x := 0.0) -> void: box(s, Vector3(l, h, 0.08), at(Vector3(x, y, z)), Bake.METAL, GOLD)
	if kind == "ruin":
		rail.call(0.62, 0.47, 0.07)
		rail.call(3.3, 0.46, 0.09, 0.7, -1.65)
		s.glow = 0.0
		return
	rail.call(3.34, 0.46, 0.09)
	rail.call(0.62, 0.47, 0.07)
	if kind == "plain":
		for y: float in [1.03, 2.9]: rail.call(y, 0.38, 0.05, 2.9)
		for x: float in [-1.45, 1.45]: box(s, Vector3(0.05, 1.9, 0.08), at(Vector3(x, 1.96, 0.38)), Bake.METAL, GOLD)
	elif kind == "rib":
		for y: float in [0.72, 3.12]: box(s, Vector3(1.06, 0.14, 0.12), at(Vector3(0, y, 0.68)), Bake.METAL, GOLD)
	elif kind == "niche":
		ring(s, at(Vector3(0, 1.75, 0.5)), 1.05, 0.045, Bake.METAL, GOLD, 0.0, PI, 14)
		for k: float in [-1.0, 1.0]: tube(s, [Vector3(k * 1.05, 0.55, 0.5), Vector3(k * 1.05, 1.75, 0.5)], [0.045, 0.045], 6, Bake.METAL, GOLD, 1)
		lathe(s, [[0.0, 0.3], [0.1, 0.3], [0.16, 0.14], [0.3, 0.1], [0.42, 0.26], [0.75, 0.3], [0.95, 0.14], [1.1, 0.2], [1.12, 0.0]], 10, Bake.METAL, GOLD, at(Vector3(0, 0.6, 0.1)))
	s.glow = 0.0


func _wall_shards(s: Bake.Soup, kind: String) -> void:
	for i in {"plain": 2, "rib": 6, "niche": 3, "ruin": 4}[kind]:
		var x := rng.randf_range(-1.5, 1.5) if kind != "rib" else rng.randf_range(-0.6, 0.6)
		gem(s, Vector3(x, rng.randf_range(-0.1, 0.5), 0.35), Vector3(rng.randf_range(-0.45, 0.45), 1.0, rng.randf_range(0.05, 0.4)), rng.randf_range(0.14, 0.32), rng.randf_range(0.9, 3.4 if kind == "rib" else 1.8), Bake.GLASS, STONE, 5)


## Bookcase: the books are drawn on a back panel that steps in and out, the case around them is real.
func shelf_wall(id: String, kind: String) -> void:
	var s := Bake.Soup.new()
	var wood := DARKWOOD
	var holes := {}
	for r in 6:
		for i in 8:
			if rng.randf() < {"plain": 0.05, "rib": 0.0, "niche": 0.45, "ruin": 0.4}[kind]: holes[[r, i]] = true
	var tops := func(x: float) -> float: return 4.0 if kind != "ruin" else 4.0 - 1.15 * smoothstep(-1.4, -0.3, x) * (1.0 - smoothstep(0.7, 1.7, x))
	const N := 24
	for r in 6:
		var y0 := r * SHELF
		if y0 < 0.3: continue                      # the plinth covers the lowest shelf
		for i in 8:
			var x0 := -2.0 + i * 0.5
			if y0 + SHELF * 0.6 > tops.call(x0 + 0.25): continue
			var deep := -0.25 if holes.has([r, i]) else 0.24 + rng.randf_range(-0.03, 0.03)
			var shade := 0.2 if holes.has([r, i]) else 1.35
			b.patch(s, 2, 2, func(u: float, v: float) -> Vector3: return Vector3(x0 + u * 0.5, y0 + SHELF * (1.0 - v), deep), Bake.BOOKS, shade)
	for r in range(1, 7):
		var y := minf(r * SHELF, 3.92)
		var long := 0.5 if kind == "ruin" else 2.0  # boards end where the case is broken
		for i in roundi(4.0 / long):
			var x := -2.0 + (i + 0.5) * long
			if y < tops.call(x) + 0.05: box(s, Vector3(long, 0.055, 0.66), at(Vector3(x, y, 0.1), Vector3(0, 0, 0.0 if kind != "ruin" else rng.randf_range(-0.05, 0.05))), Bake.WOOD, wood)
	box(s, Vector3(4.0, 0.62, 0.95), at(Vector3(0, 0.31, 0.05)), Bake.WOOD, wood * 0.85)
	box(s, Vector3(4.0, 0.08, 1.02), at(Vector3(0, 0.64, 0.05)), Bake.WOOD, wood * 1.15)
	box(s, Vector3(4.0, 2.7, 0.06), at(Vector3(0, 1.35, -0.3)), Bake.WOOD, wood * 0.5)
	box(s, Vector3(4.0, 0.5, 0.1), at(Vector3(0, 0.25, -0.47)), Bake.WOOD, wood * 0.5)
	for x: float in [-1.94, 0.0, 1.94]:
		var h: float = tops.call(x)
		var wide := 0.5 if kind == "rib" and x == 0.0 else 0.12
		box(s, Vector3(wide, h - 0.6, 0.72 if wide < 0.2 else 0.95), at(Vector3(x, 0.6 + (h - 0.6) * 0.5, 0.12)), Bake.WOOD, wood)
	if kind == "rib":
		for y: float in [1.0, 2.3, 3.4]: box(s, Vector3(0.62, 0.1, 1.05), at(Vector3(0, y, 0.12)), Bake.WOOD, wood * 1.25)
		box(s, Vector3(0.3, 0.9, 0.06), at(Vector3(0, 1.65, 0.6)), Bake.WOOD, wood * 0.7)
	if kind != "ruin":
		box(s, Vector3(4.0, 0.2, 1.0), at(Vector3(0, 3.98, 0.05)), Bake.WOOD, wood * 1.1)
		box(s, Vector3(4.0, 0.1, 1.16), at(Vector3(0, 4.12, 0.05)), Bake.WOOD, wood * 1.25)
	if kind == "ruin":
		for i in 5: book(s, at(Vector3(rng.randf_range(-0.7, 1.0), 2.62 + i * 0.02, 0.2), Vector3(rng.randf_range(-0.5, 0.5), rng.randf() * 3.0, rng.randf_range(-0.6, 0.6))), Vector3(0.24, 0.07, 0.34))
	var out := ArrayMesh.new()
	b.emit(out, s, b.occluder([s]), 0.7, true)
	b.save(out, id)


# --- pillars -----------------------------------------------------------------------------------
func pillars() -> void:
	b.pier("pier_ossuary", Bake.OSSUARY, 0.62, 4.1)
	b.pier("post_ossuary", Bake.OSSUARY, 0.42, 1.3)
	b.pier("post_shelf", Bake.WOOD, 0.42, 1.3)
	b.pier("post_roots", Bake.ROCK, 0.42, 1.3, func(s: Bake.Soup) -> void:
		for i in 3:
			var a := i * 2.2
			root(s, Vector3(sin(a) * 0.75, -0.1, cos(a) * 0.75), Vector3(sin(a + 1.4) * 0.46, 1.15, cos(a + 1.4) * 0.46), 0.12, 0.08, 6))
	b.pier("post_court", Bake.MARBLE, 0.42, 1.3, func(s: Bake.Soup) -> void:
		for y: float in [0.36, 0.86]: ring(s, at(Vector3(0, y, 0), Vector3(PI / 2, 0, 0)), 0.56, 0.05, Bake.METAL, GOLD, 0.0, TAU, 12))
	b.pier("post_glass", Bake.GLASS, 0.42, 1.3)
	make("pier_shelf", _bookcase.bind(5.4))
	make("pier_roots", _trunk.bind(4.3, false))
	make("pier_court", _column.bind(4.1))
	make("pier_glass", func(s: Bake.Soup) -> void:
		gem(s, Vector3(0, -0.3, 0), Vector3(0.03, 1, -0.02), 0.74, 5.2, Bake.GLASS, STONE, 7)
		for i in 6: gem(s, Vector3(sin(i * 1.05) * 0.5, -0.2, cos(i * 1.05) * 0.5), Vector3(sin(i * 1.05) * 0.28, 1, cos(i * 1.05) * 0.28), rng.randf_range(0.2, 0.34), rng.randf_range(1.0, 3.2), Bake.GLASS, STONE, 5))
	# Second visits: snapped off, with the top in pieces around the stump
	for k: String in ["ashlar", "brick", "rock", "ossuary"]:
		make("pier_%s_broken" % k, _stump.bind(Bake.MASONRY[k][0]))
	make("pier_shelf_broken", func(s: Bake.Soup) -> void:
		_bookcase(s, 2.6)
		for i in 9: book(s, at(Vector3(rng.randf_range(-1.1, 1.1), 0.06, rng.randf_range(-1.1, 1.1)), Vector3(0, rng.randf() * 6.0, 0)), Vector3(0.26, 0.08, 0.36)))
	make("pier_roots_broken", _trunk.bind(2.3, true))
	make("pier_court_broken", func(s: Bake.Soup) -> void:
		_column(s, 2.2)
		for i in 6: rock(s, Vector3(rng.randf_range(-1.0, 1.0), 0.08, rng.randf_range(-1.0, 1.0)), Vector3.ONE * rng.randf_range(0.12, 0.26), Bake.MARBLE, Color(0.64, 0.62, 0.59)))


func _stump(s: Bake.Soup, layer: int) -> void:
	const R := 0.62
	const N := 8
	var tops := []
	for i in 4 * N: tops.append(1.7 + 0.55 * sin(i * 0.4) + rng.randf_range(-0.22, 0.22))
	var rad := func(y: float) -> float: return R * (1.42 if y < 0.32 else lerpf(1.42, 1.0, smoothstep(0.32, 0.55, y)))
	hull(s, 4 * N, 9, func(u: float, v: float) -> Vector3:
		var i := roundi(u * 4 * N) % (4 * N)
		var a := u * TAU
		var y: float = v * tops[i]
		var q: float = minf(rad.call(y) / maxf(absf(cos(a)), absf(sin(a))), rad.call(y) * 1.2)
		q += (b.height(layer, u, y / 4.0) - 0.6) * 0.07
		return Vector3(sin(a) * q, y, cos(a) * q), layer, STONE)
	for i in 4 * N:
		var j := (i + 1) % (4 * N)
		var p := func(k: int) -> Vector3:
			var a := float(k) / (4 * N) * TAU
			return Vector3(sin(a), 0, cos(a)) * minf(R / maxf(absf(cos(a)), absf(sin(a))), R * 1.2) + Vector3.UP * tops[k]
		tri(s, p.call(i), p.call(j), Vector3(0, 1.55, 0), Vector3(0, 0.5, 0), _c(STONE * 0.8, layer))
	for i in 8:
		var a := rng.randf() * TAU
		rock(s, Vector3(sin(a), 0, cos(a)) * rng.randf_range(0.8, 1.35) + Vector3.UP * 0.1, Vector3(1, 0.7, 1) * rng.randf_range(0.14, 0.34), layer, STONE)


func _bookcase(s: Bake.Soup, h: float) -> void:
	const R := 0.66
	for side in 4:
		var t := Basis(Vector3.UP, side * PI / 2)
		var y := 0.0
		while y < h - 0.2:
			var top := minf(y + SHELF, h)
			var ys := y
			b.patch(s, 2, 1, func(u: float, v: float) -> Vector3: return t * Vector3((u - 0.5) * 1.16, lerpf(top, ys, v), R - 0.07), Bake.BOOKS, 1.35)
			y += SHELF
		box(s, Vector3(0.14, h, 0.14), Transform3D(t, t * Vector3(R - 0.05, h * 0.5, R - 0.05)), Bake.WOOD, DARKWOOD)
	var y := SHELF
	while y < h:
		box(s, Vector3(R * 2.0, 0.06, R * 2.0), at(Vector3(0, y, 0)), Bake.WOOD, DARKWOOD * 1.1)
		y += SHELF
	box(s, Vector3(1.6, 0.34, 1.6), at(Vector3(0, 0.17, 0)), Bake.WOOD, DARKWOOD * 0.85)
	if h > 4.0:
		box(s, Vector3(1.62, 0.16, 1.62), at(Vector3(0, h, 0)), Bake.WOOD, DARKWOOD * 1.25)
		for i in 3: candle(s, Vector3(rng.randf_range(-0.5, 0.5), h + 0.08, rng.randf_range(-0.5, 0.5)), rng.randf_range(0.14, 0.34))
	else:
		for i in 4: box(s, Vector3(rng.randf_range(0.4, 0.8), 0.05, 0.16), at(Vector3(rng.randf_range(-0.4, 0.4), h + rng.randf_range(-0.05, 0.25), rng.randf_range(-0.4, 0.4)), Vector3(rng.randf_range(-0.7, 0.7), rng.randf() * 6.0, rng.randf_range(-0.7, 0.7))), Bake.WOOD, DARKWOOD)


func _trunk(s: Bake.Soup, h: float, broken: bool) -> void:
	for i in 4:
		var a := i * TAU / 4.0
		var pts := []
		var rad := []
		for k in 6:
			var t := k / 5.0
			var w := a + t * 2.4
			var r := lerpf(0.62, 0.3, smoothstep(0.0, 0.35, t)) + (0.35 * smoothstep(0.75, 1.0, t) if not broken else 0.0)
			pts.append(Vector3(sin(w) * r, t * h * (rng.randf_range(0.75, 1.05) if broken and k == 5 else 1.0) - 0.15, cos(w) * r))
			rad.append(lerpf(0.36, 0.27, t) if not (broken and k == 5) else 0.06)
		tube(s, pts, rad, 6, Bake.BARK, STONE, 2, 0.06)
	for i in 5:
		var a := i * 1.3 + 0.4
		root(s, Vector3(sin(a) * 0.4, 0.45, cos(a) * 0.4), Vector3(sin(a) * 1.25, -0.08, cos(a) * 1.25), 0.2, 0.12, 5)
	for i in 4:
		var a := i * 1.7
		bracket(s, Vector3(sin(a) * 0.58, 0.8 + i * 0.35, cos(a) * 0.58), Vector3(sin(a), 0, cos(a)), rng.randf_range(0.14, 0.24))


func _column(s: Bake.Soup, h: float) -> void:
	var white := Color(0.64, 0.62, 0.59)
	box(s, Vector3(1.7, 0.3, 1.7), at(Vector3(0, 0.15, 0)), Bake.MARBLE, white)
	lathe(s, [[0.3, 0.8], [0.4, 0.82], [0.5, 0.74]], 20, Bake.METAL, GOLD)
	var whole := h > 3.0
	var top := h - 0.55 if whole else h
	lathe(s, [[0.5, 0.64], [0.9, 0.62], [top * 0.5, 0.6], [top * 0.8, 0.57], [top, 0.55]], 28, Bake.MARBLE, white, Transform3D.IDENTITY, 0.07)
	if whole:
		lathe(s, [[top, 0.57], [top + 0.07, 0.66], [top + 0.14, 0.57], [top + 0.3, 0.74], [top + 0.36, 0.78]], 20, Bake.METAL, GOLD)
		box(s, Vector3(1.62, 0.2, 1.62), at(Vector3(0, h - 0.1, 0)), Bake.MARBLE, white)
	else:
		for i in 9:
			var a := i * TAU / 9.0
			tri(s, Vector3(sin(a) * 0.55, h - 0.05, cos(a) * 0.55), Vector3(sin(a + 0.7) * 0.55, h - 0.05, cos(a + 0.7) * 0.55), Vector3(0.1, h + rng.randf_range(0.1, 0.45), 0), Vector3(0, 0, 0), _c(white * 0.8, Bake.MARBLE))


# --- floors ------------------------------------------------------------------------------------
func floors() -> void:
	_floor("floor_planks", 8, 0.03, Bake.WOOD, func(x: int, z: int) -> Color: return Color(0.37, 0.31, 0.25) * (0.9 + 0.2 * float(hash([x, z]) % 97) / 97.0))
	_floor("floor_marble", 2, 0.0, Bake.MARBLE, func(x: int, z: int) -> Color: return Color(0.52, 0.5, 0.47) if (x + z) % 2 == 0 else Color(0.29, 0.275, 0.29))
	_floor("floor_glass", 8, 0.07, Bake.GLASS, func(_x: int, _z: int) -> Color: return STONE)


func _floor(id: String, n: int, amp: float, layer: int, paint: Callable) -> void:
	var s := Bake.Soup.new()
	var p := func(i: int, j: int) -> Vector3: return Vector3(i * 4.0 / n - 2.0, (b.height(layer, float(i) / n, float(j) / n) - 0.75) * amp, j * 4.0 / n - 2.0)
	for i in n:
		for j in n:
			var q := [p.call(i, j), p.call(i + 1, j), p.call(i + 1, j + 1), p.call(i, j + 1)]
			var c := _c(paint.call(i, j), layer)
			var nm := Vector3.UP
			s.tri([q[0], q[1], q[2]], [nm, nm, nm], [c, c, c])
			s.tri([q[0], q[2], q[3]], [nm, nm, nm], [c, c, c])
	var out := ArrayMesh.new()
	b.emit(out, s, null, 1.0, false)
	b.save(out, id)


# --- on the walls: origin on the wall's face, +Z into the room -------------------------------------
func fixtures() -> void:
	# Lights stand 2.1 m up with their flame 0.55 above and 0.42 in front (World.torch)
	make("sconce_candles", func(s: Bake.Soup) -> void:
		box(s, Vector3(0.7, 0.06, 0.42), at(Vector3(0, 0.12, 0.26)), Bake.WOOD, DARKWOOD * 1.2)
		for k: float in [-0.22, 0.22]: box(s, Vector3(0.05, 0.3, 0.3), at(Vector3(k, -0.04, 0.14), Vector3(0.6, 0, 0)), Bake.METAL, IRON)
		candle(s, Vector3(0, 0.15, 0.32), 0.34, 0.075)
		candle(s, Vector3(-0.2, 0.15, 0.24), 0.2, 0.065)
		candle(s, Vector3(0.19, 0.15, 0.26), 0.13, 0.07)
		candle(s, Vector3(0.05, 0.15, 0.14), 0.26, 0.05), 0.4, false)
	make("sconce_fungus", func(s: Bake.Soup) -> void:
		root(s, Vector3(-0.5, -0.9, 0.0), Vector3(0.45, 1.1, 0.05), 0.15, 0.16, 7, Vector3(1, 1, 0.4))
		for e: Array in [[-0.05, 0.55, 0.42], [-0.3, 0.2, 0.32], [0.28, 0.3, 0.26], [0.1, -0.1, 0.3], [-0.12, -0.45, 0.2]]: bracket(s, Vector3(e[0], e[1], 0.1), Vector3(e[0] * 0.5, 0, 1).normalized(), e[2], 3.0), 0.4, false)
	make("sconce_gold", func(s: Bake.Soup) -> void:
		lathe(s, [[-0.3, 0.0], [-0.26, 0.1], [0.0, 0.14], [0.26, 0.1], [0.3, 0.0]], 10, Bake.METAL, GOLD, at(Vector3(0, 0.1, 0.04)))
		for x: float in [-0.3, 0.0, 0.3]:
			tube(s, [Vector3(0, 0.0, 0.08), Vector3(x * 0.7, -0.12, 0.3), Vector3(x, 0.12, 0.42)], [0.035, 0.03, 0.03], 6, Bake.METAL, GOLD)
			lathe(s, [[0.0, 0.03], [0.05, 0.1], [0.08, 0.1]], 8, Bake.METAL, GOLD, at(Vector3(x, 0.1, 0.42)))
			candle(s, Vector3(x, 0.17, 0.42), 0.2 if x != 0.0 else 0.32, 0.05), 0.4, false)
	make("sconce_shard", func(s: Bake.Soup) -> void:
		for i in 5: gem(s, Vector3(0, 0.1, 0.0), Vector3(rng.randf_range(-0.8, 0.8), rng.randf_range(-0.2, 1.2), 0.9), 0.13, rng.randf_range(0.4, 0.75), Bake.GLASS, STONE, 5)
		s.glow = 3.5
		gem(s, Vector3(0, 0.1, 0.12), Vector3(0.1, 1, 0.55), 0.17, 0.95, Bake.BONE, Color(1.0, 0.42, 0.12), 5)
		s.glow = 0.0, 0.4, false)
	# What hangs in place of banners. Those hang with their back 0.14 m inside the tile edge, so the wall's face is at z = 0.3
	make("hang_icicles", func(s: Bake.Soup) -> void:
		for i in 15:
			var x := -1.75 + i * 0.25 + rng.randf_range(-0.08, 0.08)
			s.glow = 0.12
			gem(s, Vector3(x, 3.75, 0.42 + rng.randf_range(-0.06, 0.06)), Vector3(0, -1, 0), rng.randf_range(0.06, 0.13), rng.randf_range(0.5, 1.9) * (1.0 if i % 3 else 1.35), Bake.MARBLE, ICE, 5)
		s.glow = 0.0, 0.5, false)
	make("hang_ladder", func(s: Bake.Soup) -> void:
		var foot := Vector3(0, 0, 1.25)
		var head := Vector3(0, 3.9, 0.5)
		for k: float in [-0.3, 0.3]: tube(s, [foot + Vector3(k, 0, 0), head + Vector3(k * 0.9, 0, 0)], [0.05, 0.045], 6, Bake.WOOD, Color(0.5, 0.38, 0.26), 1)
		for i in range(1, 11):
			var p := foot.lerp(head, i / 11.0)
			tube(s, [p - Vector3(0.3, 0, 0), p + Vector3(0.3, 0, 0)], [0.028, 0.028], 5, Bake.WOOD, Color(0.5, 0.38, 0.26), 1))
	make("hang_fungi", func(s: Bake.Soup) -> void:
		for i in 9: bracket(s, Vector3(rng.randf_range(-1.3, 1.3), 0.7 + i * 0.3, 0.42), Vector3(rng.randf_range(-0.4, 0.4), 0, 1).normalized(), rng.randf_range(0.12, 0.34), 1.7)
		for i in 5:
			var x := rng.randf_range(-1.6, 1.6)
			root(s, Vector3(x, 4.0, 0.45), Vector3(x + rng.randf_range(-0.3, 0.3), rng.randf_range(1.4, 2.8), 0.6), 0.05, 0.12, 5), 0.5, false)
	make("hang_royal", func(s: Bake.Soup) -> void:
		drape(s, 1.5, 3.35, 2.6, 0.5, Color(0.62, 0.1, 0.1), 0.45, GOLD)
		tube(s, [Vector3(-0.95, 3.38, 0.52), Vector3(0.95, 3.38, 0.52)], [0.045, 0.045], 6, Bake.METAL, GOLD, 1)
		for k: float in [-0.98, 0.98]: ball(s, Vector3(k, 3.38, 0.52), Vector3.ONE * 0.09, 8, 6, Bake.METAL, GOLD), 0.5, false)
	make("hang_shards", func(s: Bake.Soup) -> void:
		for i in 7: gem(s, Vector3(rng.randf_range(-0.8, 0.8), rng.randf_range(0.6, 2.8), 0.2), Vector3(rng.randf_range(-0.5, 0.5), rng.randf_range(0.1, 0.8), 1.0), rng.randf_range(0.14, 0.26), rng.randf_range(0.8, 1.7), Bake.GLASS, STONE, 5), 0.5, false)
	for e: Array in [["blue", Color(0.13, 0.2, 0.36)], ["red", Color(0.4, 0.08, 0.06)], ["green", Color(0.12, 0.26, 0.17)], ["white", Color(0.4, 0.38, 0.42)]]:
		make("hang_torn_" + e[0], func(s: Bake.Soup) -> void:
			drape(s, 1.25, 3.3, 2.4, 0.45, e[1], 0.75)
			tube(s, [Vector3(-0.8, 3.42, 0.46), Vector3(0.75, 3.2, 0.48)], [0.04, 0.04], 6, Bake.WOOD, DARKWOOD, 1), 0.5, false)


# --- breakables: about 1.4 m wide, the hero smashes them ----------------------------------------
func _urn(s: Bake.Soup, c: Color, layer: int, h: float, r: float, xf := Transform3D.IDENTITY, band := Color(0, 0, 0, 0)) -> void:
	s.block = true
	lathe(s, [[0.0, r * 0.45], [0.05 * h, r * 0.5], [0.2 * h, r * 0.8], [0.45 * h, r], [0.68 * h, r * 0.82], [0.8 * h, r * 0.42], [0.88 * h, r * 0.4], [0.96 * h, r * 0.56], [h, r * 0.55], [0.99 * h, r * 0.38], [0.8 * h, 0.0]], 14, layer, c, xf)
	s.block = false
	if band.a > 0.0:
		for y: float in [0.3, 0.62]: ring(s, xf * at(Vector3(0, y * h, 0), Vector3(PI / 2, 0, 0)), r * (0.93 if y < 0.5 else 0.9), 0.03, Bake.METAL, band, 0.0, TAU, 14)


func breakables() -> void:
	var clay := Color(0.56, 0.4, 0.3)
	make("urn_clay", func(s: Bake.Soup) -> void:
		_urn(s, clay, Bake.BONE, 1.15, 0.42, at(Vector3(-0.3, 0, 0.1)))
		_urn(s, clay * 0.85, Bake.BONE, 0.8, 0.34, at(Vector3(0.42, 0, 0.25)))
		_urn(s, clay * 0.7, Bake.BONE, 0.95, 0.32, at(Vector3(0.25, 0.3, -0.4), Vector3(0, 0.4, 1.35))))
	make("urn_tall", func(s: Bake.Soup) -> void:
		_urn(s, Color(0.42, 0.41, 0.43), Bake.BONE, 1.7, 0.5, Transform3D.IDENTITY, IRON)
		skull(s, at(Vector3(0, 1.72, 0.02), Vector3(-0.1, 0.4, 0)), 0.2))
	make("coal_crate", func(s: Bake.Soup) -> void:
		for i in 5:
			for side in 4: box(s, Vector3(1.24, 0.2, 0.07), Transform3D(Basis(Vector3.UP, side * PI / 2), Basis(Vector3.UP, side * PI / 2) * Vector3(0, 0.14 + i * 0.22, 0.6)), Bake.WOOD if i != 1 and i != 3 else Bake.METAL, DARKWOOD if i != 1 and i != 3 else IRON)
			if i == 2: break
		for i in 26:
			var hot := rng.randf() < 0.3
			s.glow = 2.6 if hot else 0.0
			rock(s, Vector3(rng.randf_range(-0.45, 0.45), 0.55 + rng.randf() * 0.3, rng.randf_range(-0.45, 0.45)), Vector3.ONE * rng.randf_range(0.13, 0.22), Bake.BONE, Color(1.0, 0.36, 0.08) if hot else Color(0.12, 0.11, 0.11))
		s.glow = 0.0)
	make("bone_heap", func(s: Bake.Soup) -> void:
		for i in 14:
			var a := rng.randf() * TAU
			var p := Vector3(rng.randf_range(-0.35, 0.35), 0.1 + i * 0.045, rng.randf_range(-0.35, 0.35))
			var d := Vector3(sin(a), rng.randf_range(-0.3, 0.3), cos(a)) * 0.42
			bone(s, p - d, p + d, 0.05, IVORY * rng.randf_range(0.8, 1.1))
		for e: Array in [[0.0, 0.85, 0.05, 0.3], [-0.42, 0.42, 0.35, 0.9], [0.45, 0.4, 0.28, -0.6], [0.1, 0.5, 0.55, 0.1]]: skull(s, at(Vector3(e[0], e[1], e[2]), Vector3(-0.15, e[3], 0.1)), 0.23))
	make("ice_block", func(s: Bake.Soup) -> void:
		skull(s, at(Vector3(0.05, 0.5, 0.52), Vector3(-0.1, 0.1, 0.2)), 0.2)
		bone(s, Vector3(-0.5, 0.25, 0.55), Vector3(0.1, 0.12, 0.72), 0.05)
		s.glow = 0.1
		for i in 7:
			var a := i * 0.9
			gem(s, Vector3(sin(a) * 0.32, -0.05, cos(a) * 0.32 - 0.1), Vector3(sin(a) * 0.4, 1, cos(a) * 0.3), rng.randf_range(0.2, 0.32), rng.randf_range(0.6, 1.5), Bake.MARBLE, ICE)
		s.glow = 0.0)
	make("amphora", func(s: Bake.Soup) -> void:
		for e: Array in [[Vector3(-0.35, 0.1, 0), Vector3(0.12, 0, 0.1), 1.35], [Vector3(0.35, 0.05, 0.2), Vector3(-0.1, 0.5, -0.14), 1.2], [Vector3(0.1, 0.24, -0.45), Vector3(1.45, 0.6, 0), 1.2]]:
			var xf := at(e[0], e[1])
			_urn(s, Color(0.42, 0.44, 0.37), Bake.BONE, e[2], 0.3, xf)
			for k: float in [-1.0, 1.0]: tube(s, [xf * Vector3(k * 0.24, e[2] * 0.66, 0), xf * Vector3(k * 0.36, e[2] * 0.85, 0), xf * Vector3(k * 0.13, e[2] * 0.93, 0)], [0.035, 0.035, 0.035], 5, Bake.BONE, Color(0.42, 0.44, 0.37), 2)
		for i in 12: lathe(s, [[0.0, 0.07], [0.05, 0.05], [0.055, 0.0]], 6, Bake.BONE, Color(0.5, 0.52, 0.46), at(Vector3(rng.randf_range(-0.7, 0.7), 0.0, rng.randf_range(-0.6, 0.7)))))
	make("coral", func(s: Bake.Soup) -> void:
		rock(s, Vector3(0, 0.12, 0), Vector3(0.6, 0.32, 0.55), Bake.ROCK, STONE * 0.8)
		for i in 9:
			var a := i * 0.7
			var p := Vector3(sin(a) * 0.3, 0.15, cos(a) * 0.3)
			var q := p + Vector3(sin(a) * 0.45, rng.randf_range(0.6, 1.2), cos(a) * 0.45)
			tube(s, [p, p.lerp(q, 0.5) + Vector3(0.07, 0, -0.06), q], [0.1, 0.075, 0.05], 6, Bake.BONE, Color(0.36, 0.5, 0.44), 2, 0.12)
			s.glow = 1.6
			ball(s, q, Vector3.ONE * 0.085, 6, 5, Bake.BONE, Color(0.25, 0.85, 0.7))
			s.glow = 0.0)
	make("book_stack", func(s: Bake.Soup) -> void:
		for e: Array in [[-0.35, 0.1, 11], [0.35, 0.25, 7], [0.05, -0.4, 14]]:
			var y := 0.0
			for i: int in e[2]:
				var t := rng.randf_range(0.07, 0.13)
				book(s, at(Vector3(e[0] + rng.randf_range(-0.04, 0.04), y + t * 0.5, e[1] + rng.randf_range(-0.04, 0.04)), Vector3(0, rng.randf_range(-0.5, 0.5), 0)), Vector3(0.42, t, 0.56))
				y += t
			if e[2] == 7: candle(s, Vector3(e[0], y, e[1]), 0.22))
	make("lectern", func(s: Bake.Soup) -> void:
		box(s, Vector3(0.8, 0.12, 0.7), at(Vector3(0, 0.06, 0)), Bake.WOOD, DARKWOOD)
		lathe(s, [[0.1, 0.16], [0.2, 0.1], [0.6, 0.12], [1.0, 0.08], [1.1, 0.14]], 8, Bake.WOOD, DARKWOOD * 1.2)
		var top := at(Vector3(0, 1.2, 0.02), Vector3(0.5, 0, 0))
		box(s, Vector3(0.95, 0.06, 0.7), top, Bake.WOOD, DARKWOOD * 1.1)
		for k: float in [-1.0, 1.0]: box(s, Vector3(0.36, 0.07, 0.48), top * at(Vector3(k * 0.185, 0.07, 0), Vector3(0, 0, k * 0.12)), Bake.BONE, WAX)
		candle(s, Vector3(0.46, 1.18, -0.2), 0.2))
	make("crystal_pale", func(s: Bake.Soup) -> void:
		s.glow = 0.35
		for i in 9:
			var a := i * 0.72
			gem(s, Vector3(sin(a) * 0.25, -0.08, cos(a) * 0.25), Vector3(sin(a) * 0.55, 1, cos(a) * 0.55), rng.randf_range(0.13, 0.24), rng.randf_range(0.6, 1.7) if i else 1.9, Bake.MARBLE, Color(0.6, 0.5, 0.72))
		s.glow = 0.0)
	make("fungus_pod", func(s: Bake.Soup) -> void:
		for e: Array in [[Vector3(0, 0.45, 0), 0.5], [Vector3(0.5, 0.28, 0.3), 0.32], [Vector3(-0.45, 0.25, 0.35), 0.28]]:
			s.glow = 0.7
			ball(s, e[0], Vector3(1, 1.1, 1) * e[1], 10, 7, Bake.BONE, func(_u: float, v: float) -> Color: return Color(0.3, 0.2, 0.12).lerp(AMBER, smoothstep(0.45, 1.0, v)))
			s.glow = 0.0
			for i in 5:
				var a := i * TAU / 5.0
				root(s, e[0] + Vector3(sin(a), 0.5, cos(a)) * e[1] * 1.02, Vector3(e[0].x + sin(a + 0.5) * e[1] * 1.5, -0.03, e[0].z + cos(a + 0.5) * e[1] * 1.5), 0.05, 0.06, 5))
	make("toadstools", func(s: Bake.Soup) -> void:
		for e: Array in [[0.0, 0.0, 1.15, 0.5], [0.5, 0.3, 0.7, 0.32], [-0.45, 0.35, 0.55, 0.28], [-0.3, -0.45, 0.85, 0.34], [0.4, -0.4, 0.4, 0.2], [0.05, 0.6, 0.3, 0.17]]: toadstool(s, Vector3(e[0], -0.03, e[1]), e[2], e[3], 1.1))
	make("vase_gold", func(s: Bake.Soup) -> void:
		_urn(s, Color(0.66, 0.64, 0.61), Bake.MARBLE, 1.6, 0.5, Transform3D.IDENTITY, GOLD)
		for k: float in [-1.0, 1.0]: tube(s, [Vector3(k * 0.43, 1.05, 0), Vector3(k * 0.66, 1.4, 0), Vector3(k * 0.24, 1.52, 0)], [0.045, 0.045, 0.04], 6, Bake.METAL, GOLD))
	make("chair_gilt", func(s: Bake.Soup) -> void:
		var red := Color(0.42, 0.08, 0.08)
		for x: float in [-0.38, 0.38]:
			for z: float in [-0.35, 0.35]: lathe(s, [[0.0, 0.05], [0.1, 0.08], [0.3, 0.05], [0.5, 0.07]], 7, Bake.METAL, GOLD, at(Vector3(x, 0, z)))
			tube(s, [Vector3(x, 0.55, -0.38), Vector3(x, 1.2, -0.42), Vector3(x * 0.95, 1.75, -0.5)], [0.055, 0.05, 0.05], 6, Bake.METAL, GOLD)
			tube(s, [Vector3(x, 0.9, -0.38), Vector3(x * 1.1, 0.95, 0.1), Vector3(x, 0.55, 0.38)], [0.04, 0.045, 0.05], 6, Bake.METAL, GOLD)
			ball(s, Vector3(x * 0.95, 1.8, -0.5), Vector3.ONE * 0.09, 7, 5, Bake.METAL, GOLD)
		box(s, Vector3(0.86, 0.12, 0.82), at(Vector3(0, 0.52, 0)), Bake.METAL, GOLD)
		box(s, Vector3(0.74, 0.12, 0.7), at(Vector3(0, 0.62, 0)), Bake.CLOTH, red)
		box(s, Vector3(0.68, 0.95, 0.07), at(Vector3(0, 1.2, -0.42), Vector3(-0.1, 0, 0)), Bake.CLOTH, red))
	make("shard_cluster", func(s: Bake.Soup) -> void:
		for i in 9:
			var a := i * 0.75
			gem(s, Vector3(sin(a) * 0.28, -0.08, cos(a) * 0.28), Vector3(sin(a) * 0.5, 1, cos(a) * 0.5), rng.randf_range(0.14, 0.27), rng.randf_range(0.6, 1.6) if i else 1.85, Bake.GLASS, STONE, 5))
	make("ember_stone", func(s: Bake.Soup) -> void:
		s.glow = 2.4
		ball(s, Vector3(0, 0.55, 0), Vector3.ONE * 0.46, 10, 8, Bake.BONE, Color(1.0, 0.36, 0.09))
		s.glow = 0.0
		for i in 15:
			var y := 1.0 - 2.0 * (i + 0.5) / 15.0
			var a := i * 2.4
			var d := Vector3(sin(a) * sqrt(1.0 - y * y), y, cos(a) * sqrt(1.0 - y * y))
			rock(s, Vector3(0, 0.55, 0) + d * 0.47, Vector3.ONE * 0.24, Bake.BONE, Color(0.15, 0.145, 0.165)))


# --- landmarks: no wider than 3.4 m, one in a corner of a big room ----------------------------------
func landmarks() -> void:
	make("mark_tomb", func(s: Bake.Soup) -> void:
		box(s, Vector3(2.3, 0.3, 3.3), at(Vector3(0, 0.15, 0)), Bake.ASHLAR, STONE)
		box(s, Vector3(1.7, 0.95, 2.7), at(Vector3(0, 0.75, 0)), Bake.ASHLAR, STONE * 0.95)
		box(s, Vector3(1.96, 0.2, 2.95), at(Vector3(0, 1.3, 0)), Bake.ASHLAR, STONE * 1.12)
		var xf := at(Vector3(0, 1.4, 1.2), Vector3(-PI / 2, 0, 0))
		_figure(s, "Knight", "Idle", 0.0, xf, 0.98, Bake.BONE, Color(0.5, 0.5, 0.5), false)
		var blade := at(Vector3(0, 2.0, 0.55), Vector3(PI / 2, 0, 0))
		box(s, Vector3(0.12, 1.5, 0.05), blade * at(Vector3(0, 0.1, 0)), Bake.METAL, Color(0.5, 0.5, 0.52))
		box(s, Vector3(0.5, 0.08, 0.08), blade * at(Vector3(0, -0.65, 0)), Bake.METAL, GOLD)
		for x: float in [-0.95, 0.95]:
			for z: float in [-1.45, 1.45]:
				for i in 3: candle(s, Vector3(x + rng.randf_range(-0.1, 0.1), 0.3, z + rng.randf_range(-0.1, 0.1)), rng.randf_range(0.15, 0.45)))
	make("mark_forge", func(s: Bake.Soup) -> void:
		for k: float in [-1.0, 1.0]:
			box(s, Vector3(0.6, 3.3, 0.8), at(Vector3(k * 1.35, 1.65, 0)), Bake.BRICK, STONE)
			box(s, Vector3(0.78, 0.4, 1.0), at(Vector3(k * 1.35, 0.2, 0)), Bake.BRICK, STONE)
			tube(s, [Vector3(k * 1.05, 2.0, 0), Vector3(k * 0.86, 1.95, 0)], [0.1, 0.1], 8, Bake.METAL, IRON, 1)
		box(s, Vector3(3.5, 0.3, 0.5), at(Vector3(0, 3.4, 0)), Bake.METAL, IRON)
		lathe(s, [[0.75, 0.0], [0.78, 0.45], [1.0, 0.75], [1.4, 0.88], [2.0, 0.9], [2.1, 1.0], [2.2, 1.0], [2.2, 0.86], [2.05, 0.82]], 18, Bake.METAL, IRON)
		s.glow = 3.2
		lathe(s, [[2.02, 0.84], [2.07, 0.4], [2.09, 0.0]], 18, Bake.BONE, Color(1.0, 0.45, 0.1))
		for x: float in [-0.35, 0.42]: tube(s, [Vector3(x, 2.16, 0.92), Vector3(x * 1.05, 1.6, 0.97), Vector3(x, 1.15 + x * 0.3, 0.9)], [0.07, 0.05, 0.03], 5, Bake.BONE, Color(1.0, 0.4, 0.08))
		lathe(s, [[0.05, 0.95], [0.1, 0.5], [0.12, 0.0]], 12, Bake.BONE, Color(0.9, 0.26, 0.05))
		s.glow = 0.0
		for i in 26:
			var a := rng.randf() * TAU
			rock(s, Vector3(sin(a), 0, cos(a)) * rng.randf_range(0.4, 1.0) + Vector3.UP * 0.1, Vector3.ONE * rng.randf_range(0.12, 0.24), Bake.BONE, Color(0.13, 0.12, 0.12)))
	make("mark_ice", func(s: Bake.Soup) -> void:
		for i in 13:
			var a := i * 2.4
			var d := 0.75 + 0.05 * i
			skull(s, at(Vector3(sin(a) * d, 0.2 + 0.18 * (i % 2), cos(a) * d), Vector3(-0.1, a, rng.randf_range(-0.2, 0.2))), 0.23)
		for i in 9: bone(s, Vector3(sin(i * 1.1) * 0.7, 0.1, cos(i * 1.1) * 0.7), Vector3(sin(i * 1.1 + 0.5) * 1.5, 0.08, cos(i * 1.1 + 0.5) * 1.5), 0.055)
		s.glow = 0.16
		gem(s, Vector3(0, -0.2, 0), Vector3(0.06, 1, 0.03), 0.72, 5.2, Bake.MARBLE, ICE, 7)
		for i in 9:
			var a := i * 0.72
			gem(s, Vector3(sin(a) * 0.55, -0.15, cos(a) * 0.55), Vector3(sin(a) * 0.45, 1, cos(a) * 0.45), rng.randf_range(0.24, 0.42), rng.randf_range(1.2, 3.4), Bake.MARBLE, ICE)
		s.glow = 0.0)
	make("mark_anchor", func(s: Bake.Soup) -> void:
		var rust := Color(0.62, 0.46, 0.36)
		var xf := at(Vector3(0, 0.55, 0), Vector3(0.12, 0.3, 0.3))
		tube(s, [xf * Vector3(0, 0, 0), xf * Vector3(0, 3.9, 0)], [0.2, 0.15], 8, Bake.METAL, rust, 1)
		tube(s, [xf * Vector3(-1.5, 1.15, 0), xf * Vector3(-1.05, 0.25, 0), xf * Vector3(0, -0.1, 0), xf * Vector3(1.05, 0.25, 0), xf * Vector3(1.5, 1.15, 0)], [0.07, 0.17, 0.24, 0.17, 0.07], 8, Bake.METAL, rust)
		for k: float in [-1.0, 1.0]: tri(s, xf * Vector3(k * 1.72, 0.75, 0.0), xf * Vector3(k * 1.05, 0.95, 0.22), xf * Vector3(k * 1.5, 1.6, 0), xf * Vector3(k * 1.4, 1.0, -0.3), _c(rust, Bake.METAL))
		for k: float in [-1.0, 1.0]: tri(s, xf * Vector3(k * 1.72, 0.75, 0.0), xf * Vector3(k * 1.05, 0.95, -0.22), xf * Vector3(k * 1.5, 1.6, 0), xf * Vector3(k * 1.4, 1.0, 0.3), _c(rust, Bake.METAL))
		tube(s, [xf * Vector3(0, 3.3, -1.0), xf * Vector3(0, 3.3, 1.0)], [0.1, 0.1], 7, Bake.WOOD, DARKWOOD, 1)
		ring(s, xf * at(Vector3(0, 4.15, 0)), 0.3, 0.06, Bake.METAL, rust, 0.0, TAU, 14)
		var p := xf * Vector3(0, 4.35, 0)
		for i in 15:                                    # chain running down to the ground
			var q := Vector3(p.x - 0.13 * i, maxf(p.y - 0.36 * i, 0.08), p.z + 0.1 * i)
			ring(s, at(q, Vector3(0, i * PI / 2, 0.35)), 0.16, 0.045, Bake.METAL, rust, 0.0, TAU, 8)
		for i in 12:
			var a := rng.randf() * TAU
			rock(s, Vector3(sin(a), 0, cos(a)) * rng.randf_range(0.2, 1.2) + Vector3.UP * 0.12, Vector3(1, 0.8, 1) * rng.randf_range(0.25, 0.5), Bake.ROCK, STONE)
		s.glow = 1.6
		for i in 12: ball(s, Vector3(rng.randf_range(-1.2, 1.2), rng.randf_range(0.25, 0.45), rng.randf_range(-1.0, 1.0)), Vector3.ONE * rng.randf_range(0.05, 0.1), 6, 5, Bake.BONE, Color(0.2, 0.85, 0.62))
		s.glow = 0.0)
	make("mark_orrery", func(s: Bake.Soup) -> void:
		lathe(s, [[0.0, 1.35], [0.18, 1.35], [0.2, 1.2], [0.38, 1.2], [0.4, 0.5], [0.6, 0.34], [1.1, 0.22], [1.5, 0.3], [1.62, 0.12]], 18, Bake.WOOD, DARKWOOD)
		var mid := Vector3(0, 3.0, 0)
		for e: Array in [[1.5, Vector3(0.0, 0.0, 0.0), 0.07], [1.34, Vector3(1.2, 0.4, 0), 0.055], [1.18, Vector3(0.5, 1.3, 0.3), 0.05], [0.98, Vector3(PI / 2, 0.3, 0), 0.05]]: ring(s, at(mid, e[1]), e[0], e[2], Bake.METAL, GOLD, 0.0, TAU, 32)
		tube(s, [mid - Vector3(0.25, 1.5, 0), mid + Vector3(0.25, 1.5, 0)], [0.035, 0.035], 6, Bake.METAL, GOLD, 1)
		s.glow = 0.25
		ball(s, mid, Vector3.ONE * 0.42, 16, 10, Bake.MARBLE, Color(0.16, 0.2, 0.42))
		s.glow = 2.5
		for i in 7:
			var a := i * 0.9
			ball(s, mid + Basis.from_euler(Vector3(i * 0.7, i, 0)) * Vector3(cos(a), sin(a), 0) * [1.5, 1.34, 1.18][i % 3], Vector3.ONE * 0.075, 7, 5, Bake.BONE, Color(1.0, 0.85, 0.55))
		s.glow = 0.0
		for i in 11:
			var a := i * TAU / 11.0
			candle(s, Vector3(sin(a) * 1.05, 0.38, cos(a) * 1.05), rng.randf_range(0.15, 0.5)))
	make("mark_gate", func(s: Bake.Soup) -> void:
		var pale := Color(0.52, 0.48, 0.56)
		box(s, Vector3(2.8, 0.3, 1.5), at(Vector3(0, 0.15, 0)), Bake.ASHLAR, pale)
		for i in 15:                                      # ring of blocks with a bite out of it
			if i in [3, 4]: continue
			var a := -PI / 2 + (i + 0.5) * TAU / 15.0
			var lift := 0.25 if i == 5 else 0.0
			box(s, Vector3(0.6, 0.62, 0.62), at(Vector3(cos(a) * (1.5 + lift), 1.95 + sin(a) * (1.5 + lift), 0), Vector3(0, 0, a - lift)), Bake.ASHLAR, pale * rng.randf_range(0.85, 1.1))
			s.glow = 3.0
			box(s, Vector3(0.1, 0.3, 0.66), at(Vector3(cos(a) * (1.5 + lift), 1.95 + sin(a) * (1.5 + lift), 0), Vector3(0, 0, a - lift)), Bake.BONE, Color(0.62, 0.3, 1.0))
			s.glow = 0.0
		for i in 3: box(s, Vector3(0.55, 0.5, 0.55), at(Vector3(1.4 - i * 0.2, 0.25 + i * 0.05, 0.9 + i * 0.35), Vector3(i, i * 1.7, 0.3)), Bake.ASHLAR, pale)
		s.glow = 1.3
		for i in 9:
			var a := i * 2.4
			gem(s, Vector3(0, 1.95, 0) + Vector3(cos(a), sin(a), 0) * 0.11 * i, Vector3(sin(i), 1, cos(i)), 0.07, 0.34, Bake.MARBLE, Color(0.62, 0.42, 0.95), 5)
		s.glow = 0.0)
	make("mark_tree", func(s: Bake.Soup) -> void:
		for i in 7:
			var a := i * TAU / 7.0
			var pts := []
			for k in 7:
				var t := k / 6.0
				var w := a + t * 1.7
				var r := 1.5 * (1.0 - smoothstep(0.0, 0.3, t)) + 0.42 + 0.7 * smoothstep(0.65, 1.0, t)
				pts.append(Vector3(sin(w) * r, -0.15 + t * 5.0, cos(w) * r))
			tube(s, pts, [0.26, 0.4, 0.42, 0.36, 0.34, 0.26, 0.12], 8, Bake.BARK, STONE, 3, 0.07)
		for i in 11:
			var a := i * 2.2
			bracket(s, Vector3(sin(a) * 0.95, 0.9 + i * 0.27, cos(a) * 0.95), Vector3(sin(a), 0, cos(a)), rng.randf_range(0.2, 0.4), 2.0)
		for i in 7:
			var a := i * 0.9 + 0.3
			toadstool(s, Vector3(sin(a) * 1.45, -0.03, cos(a) * 1.45), rng.randf_range(0.25, 0.6), rng.randf_range(0.14, 0.26), 1.5))
	var white := Color(0.66, 0.64, 0.61)
	var plinth := func(s: Bake.Soup) -> void:
		box(s, Vector3(2.4, 0.35, 2.4), at(Vector3(0, 0.175, 0)), Bake.MARBLE, white * 0.9)
		box(s, Vector3(1.7, 0.95, 1.7), at(Vector3(0, 0.8, 0)), Bake.MARBLE, white)
		box(s, Vector3(1.95, 0.16, 1.95), at(Vector3(0, 1.32, 0)), Bake.MARBLE, white)
		for y: float in [0.38, 1.22]: box(s, Vector3(1.78, 0.07, 1.78), at(Vector3(0, y, 0)), Bake.METAL, GOLD)
	make("mark_king", func(s: Bake.Soup) -> void:
		plinth.call(s)
		_figure(s, "Knight", "2H_Melee_Idle", 0.3, at(Vector3(0, 1.4, 0)), 1.55, Bake.MARBLE, white, true))
	make("mark_king_broken", func(s: Bake.Soup) -> void:
		plinth.call(s)
		_figure(s, "Knight", "2H_Melee_Idle", 0.3, at(Vector3(0, 1.4, 0)), 1.55, Bake.MARBLE, white, true, 2.55)
		for i in 11:
			var a := i * 0.6
			rock(s, Vector3(sin(a) * 1.4, 0.15, cos(a) * 1.4), Vector3.ONE * rng.randf_range(0.15, 0.36), Bake.MARBLE, white)
		ring(s, at(Vector3(0.6, 0.12, 1.45), Vector3(1.35, 0.4, 0)), 0.33, 0.07, Bake.METAL, GOLD, 0.0, TAU, 16))
	make("mark_ember", func(s: Bake.Soup) -> void:
		for i in 9:
			var a := i * TAU / 9.0
			gem(s, Vector3(sin(a) * 1.1, -0.15, cos(a) * 1.1), Vector3(sin(a) * 0.32, 1, cos(a) * 0.32), rng.randf_range(0.24, 0.4), rng.randf_range(1.0, 2.6), Bake.GLASS, STONE, 5)
		s.glow = 3.4
		gem(s, Vector3(0, 1.0, 0), Vector3(0.08, 1, 0), 0.5, 2.3, Bake.BONE, Color(1.0, 0.4, 0.1), 6)
		gem(s, Vector3(0, 1.75, 0), Vector3(0.0, -1, 0.05), 0.42, 1.2, Bake.BONE, Color(1.0, 0.36, 0.08), 6)
		s.glow = 0.0
		for i in 11:                                      # pieces of the shell hanging around the core
			var a := i * 2.4
			gem(s, Vector3(sin(a) * 0.95, 1.4 + i * 0.22, cos(a) * 0.95), Vector3(sin(a + 1.0), 1.2, cos(a + 1.0)), rng.randf_range(0.1, 0.2), rng.randf_range(0.35, 0.7), Bake.GLASS, STONE, 5))


## A character frozen in a pose and turned to stone. keep_to cuts off everything above that height.
func _figure(s: Bake.Soup, model: String, clip: String, time: float, xf: Transform3D, size: float, layer: int, c: Color, king: bool, keep_to := 99.0) -> void:
	var rig: Node3D = load("res://assets/baked/%s.scn" % model).instantiate()
	var sk: Skeleton3D = rig.find_children("*", "Skeleton3D", true, false)[0]
	var body: MeshInstance3D = sk.get_node("Body")
	var a: Animation = (load("res://assets/baked/animations.res") as AnimationLibrary).get_animation(clip)
	for t in a.get_track_count():
		var i := sk.find_bone(a.track_get_path(t).get_concatenated_subnames())
		if i < 0: continue
		match a.track_get_type(t):
			Animation.TYPE_POSITION_3D: sk.set_bone_pose_position(i, a.position_track_interpolate(t, time))
			Animation.TYPE_ROTATION_3D: sk.set_bone_pose_rotation(i, a.rotation_track_interpolate(t, time))
	var pose := func(i: int) -> Transform3D:              # by hand: the skeleton is not in a tree
		var x := sk.get_bone_pose(i)
		var p := sk.get_bone_parent(i)
		while p >= 0:
			x = sk.get_bone_pose(p) * x
			p = sk.get_bone_parent(p)
		return x
	s.block = true
	var to := xf * Transform3D(Basis.from_scale(Vector3.ONE * size), Vector3.ZERO)
	var bones := []
	for i in body.skin.get_bind_count():
		var bn := body.skin.get_bind_bone(i)
		if bn < 0: bn = sk.find_bone(body.skin.get_bind_name(i))
		bones.append(to * pose.call(bn) * body.skin.get_bind_pose(i))
	for k in body.mesh.get_surface_count():
		var arr := body.mesh.surface_get_arrays(k)
		var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var ns: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
		var bi: PackedInt32Array = arr[Mesh.ARRAY_BONES]
		var bw: PackedFloat32Array = arr[Mesh.ARRAY_WEIGHTS]
		var p := []
		var n := []
		for i in vs.size():
			var v := Vector3.ZERO
			var m := Vector3.ZERO
			for j in 4:
				if bw[i * 4 + j] <= 0.0: continue
				v += bones[bi[i * 4 + j]] * vs[i] * bw[i * 4 + j]
				m += (bones[bi[i * 4 + j]] as Transform3D).basis * ns[i] * bw[i * 4 + j]
			p.append(v)
			n.append(m.normalized())
		var ix: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
		var col := _c(c, layer)
		for t in range(0, ix.size(), 3):
			var q := [ix[t], ix[t + 1], ix[t + 2]]
			if maxf(p[q[0]].y, maxf(p[q[1]].y, p[q[2]].y)) > keep_to: continue
			s.tri([p[q[0]], p[q[1]], p[q[2]]], [n[q[0]], n[q[1]], n[q[2]]], [col, col, col])
	s.block = false
	if king:
		var hand: Transform3D = to * pose.call(sk.find_bone("handslot.r"))
		if keep_to > 90.0:
			var sw: Mesh = load("res://assets/baked/sword_2handed.res")
			var arr := sw.surface_get_arrays(0)
			var ix: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
			for t in range(0, ix.size(), 3):
				var p := []
				var n := []
				for j in 3:
					p.append(hand * arr[Mesh.ARRAY_VERTEX][ix[t + j]])
					n.append((hand.basis * arr[Mesh.ARRAY_NORMAL][ix[t + j]]).normalized())
				s.tri(p, n, [_c(GOLD, Bake.METAL), _c(GOLD, Bake.METAL), _c(GOLD, Bake.METAL)])
			var top := Vector3(0, -99, 0)
			var head: Transform3D = to * pose.call(sk.find_bone("head"))
			for v in s.v:
				if v.y > top.y and Vector2(v.x - head.origin.x, v.z - head.origin.z).length() < 0.6: top = v
			var brow := Vector3(head.origin.x, top.y - 0.3, head.origin.z)
			ring(s, at(brow, Vector3(PI / 2, 0, 0)), 0.42, 0.07, Bake.METAL, GOLD, 0.0, TAU, 18)
			for i in 8:
				var e := i * TAU / 8.0
				gem(s, brow + Vector3(sin(e), 0, cos(e)) * 0.42, Vector3(sin(e) * 0.2, 1, cos(e) * 0.2), 0.07, 0.36, Bake.METAL, GOLD, 4)
	rig.free()


# --- lying about: flat enough to walk through ------------------------------------------------------
func scatter() -> void:
	make("bits_rubble", func(s: Bake.Soup) -> void:
		for i in 13:
			var d := rng.randf() * 1.2
			var a := rng.randf() * TAU
			rock(s, Vector3(sin(a) * d, 0.04, cos(a) * d), Vector3(1, 0.75, 1) * rng.randf_range(0.07, 0.3) * (1.2 - d * 0.5), Bake.ROCK, STONE * 0.78), 0.4)
	make("bits_boards", func(s: Bake.Soup) -> void:
		for i in 8:
			var o := Vector3(rng.randf_range(-0.9, 0.9), 0.04 + 0.03 * (i % 3), rng.randf_range(-0.9, 0.9))
			box(s, Vector3(rng.randf_range(0.5, 1.3), 0.05, rng.randf_range(0.12, 0.24)), at(o, Vector3(0, rng.randf() * TAU, rng.randf_range(-0.08, 0.08))), Bake.WOOD, DARKWOOD * rng.randf_range(0.7, 1.1))
		for i in 3: book(s, at(Vector3(rng.randf_range(-0.8, 0.8), 0.06, rng.randf_range(-0.8, 0.8)), Vector3(0, rng.randf() * TAU, 0)), Vector3(0.28, 0.08, 0.4)), 0.4)
	make("bits_bones", func(s: Bake.Soup) -> void:
		for i in 6:
			var p := Vector3(rng.randf_range(-0.9, 0.9), 0.05, rng.randf_range(-0.9, 0.9))
			var a := rng.randf() * TAU
			bone(s, p, p + Vector3(sin(a), 0, cos(a)) * rng.randf_range(0.35, 0.6), 0.04)
		skull(s, at(Vector3(0.2, 0.14, 0.1), Vector3(-0.3, rng.randf() * 6.0, 0.5)), 0.19), 0.4)
	make("bits_books", func(s: Bake.Soup) -> void:
		for i in 6: book(s, at(Vector3(rng.randf_range(-0.8, 0.8), 0.05, rng.randf_range(-0.8, 0.8)), Vector3(0, rng.randf() * TAU, 0)), Vector3(0.28, 0.08, 0.4))
		for i in 7:
			var p := Vector3(rng.randf_range(-1.1, 1.1), 0.025, rng.randf_range(-1.1, 1.1))
			box(s, Vector3(0.24, 0.006, 0.34), at(p, Vector3(rng.randf_range(-0.06, 0.06), rng.randf() * TAU, 0)), Bake.BONE, WAX * 0.9), 0.4)
	make("bits_roots", func(s: Bake.Soup) -> void:
		for i in 4:
			var a := rng.randf() * TAU
			var d := Vector3(sin(a), 0, cos(a)) * 2.0
			var o := Vector3(rng.randf_range(-0.6, 0.6), -0.03, rng.randf_range(-0.6, 0.6))
			root(s, o - d, o + d, rng.randf_range(0.09, 0.17), 0.5, 5, Vector3(1, 0.1, 1))
		for i in 4: toadstool(s, Vector3(rng.randf_range(-1.2, 1.2), -0.02, rng.randf_range(-1.2, 1.2)), rng.randf_range(0.1, 0.24), rng.randf_range(0.06, 0.12), 1.5), 0.4)
	make("bits_shards", func(s: Bake.Soup) -> void:
		for i in 9:
			var a := rng.randf() * TAU
			gem(s, Vector3(sin(a) * 0.9 * rng.randf(), -0.04, cos(a) * 0.9 * rng.randf()), Vector3(sin(a) * 0.9, 0.7, cos(a) * 0.9), rng.randf_range(0.06, 0.13), rng.randf_range(0.2, 0.5), Bake.GLASS, STONE, 4), 0.4)
	make("bits_gold", func(s: Bake.Soup) -> void:
		for i in 9:
			var a := rng.randf() * TAU
			var d := rng.randf()
			lathe(s, [[0.0, 0.07], [0.015, 0.07], [0.018, 0.0]], 8, Bake.METAL, GOLD, at(Vector3(sin(a) * d, 0.015, cos(a) * d), Vector3(rng.randf_range(-0.2, 0.2), 0, rng.randf_range(-0.2, 0.2))))
		for i in 6: rock(s, Vector3(rng.randf_range(-1, 1), 0.03, rng.randf_range(-1, 1)), Vector3.ONE * rng.randf_range(0.06, 0.16), Bake.MARBLE, Color(0.62, 0.6, 0.57)), 0.4)
	make("bits_shells", func(s: Bake.Soup) -> void:
		for i in 7: rock(s, Vector3(rng.randf_range(-1, 1), 0.02, rng.randf_range(-1, 1)), Vector3(1, 0.5, 1) * rng.randf_range(0.08, 0.2), Bake.ROCK, STONE * 0.9)
		for i in 6: lathe(s, [[0.0, 0.1], [0.05, 0.08], [0.09, 0.0]], 7, Bake.BONE, Color(0.6, 0.56, 0.5), at(Vector3(rng.randf_range(-1, 1), 0.0, rng.randf_range(-1, 1))))
		for i in 6:
			var p := Vector3(rng.randf_range(-0.9, 0.9), 0.02, rng.randf_range(-0.9, 0.9))
			tube(s, [p, p + Vector3(0.25, 0.01, 0.15), p + Vector3(0.4, 0, 0.5)], [0.05, 0.045, 0.02], 4, Bake.CLOTH, Color(0.12, 0.26, 0.14), 2), 0.4)
	# Carpet, 4 m long along Z, for the lanes between doorways
	for torn: bool in [false, true]:
		make("carpet_torn" if torn else "carpet", func(s: Bake.Soup) -> void:
			const NX := 10
			const NZ := 14
			var gone := {}
			if torn:
				for i in 5: gone[Vector2i(rng.randi() % NX, rng.randi() % NZ)] = rng.randf_range(1.2, 2.6)
			var ragged := {}
			for i in NX + 1:
				for j in NZ + 1:
					for h: Vector2i in gone:        # corners around a hole pull back unevenly, so that no edge runs straight
						if absf(Vector2(h - Vector2i(i, j)).length() - gone[h]) < 1.3 and j > 0 and j < NZ: ragged[Vector2i(i, j)] = Vector3(rng.randf_range(-0.12, 0.12), 0, rng.randf_range(-0.13, 0.13))
			var p := func(i: int, j: int) -> Vector3:
				var w := 0.07 * sin(j * 2.3 + (1.0 if i == 0 else 4.0)) if i in [0, NX] and torn else 0.0
				return Vector3((i / float(NX) - 0.5) * 2.7 + w, 0.035 + (0.03 * sin(i * 1.1 + j * 0.9) if torn and j > 0 and j < NZ else 0.0), (j / float(NZ) - 0.5) * 4.0) + ragged.get(Vector2i(i, j), Vector3.ZERO)
			for i in NX:
				for j in NZ:
					var hole := false
					for h: Vector2i in gone: hole = hole or Vector2(h - Vector2i(i, j)).length() < gone[h]
					if hole: continue
					var c := Color(0.37, 0.06, 0.06)
					if i in [0, NX - 1]: c = Color(0.45, 0.35, 0.17)
					elif i in [1, NX - 2]: c = Color(0.24, 0.035, 0.045)
					c = _c(c, Bake.CLOTH)
					var q := [p.call(i, j), p.call(i + 1, j), p.call(i + 1, j + 1), p.call(i, j + 1)]
					s.tri([q[0], q[1], q[2]], [Vector3.UP, Vector3.UP, Vector3.UP], [c, c, c])
					s.tri([q[0], q[2], q[3]], [Vector3.UP, Vector3.UP, Vector3.UP], [c, c, c]), 0.3, false)

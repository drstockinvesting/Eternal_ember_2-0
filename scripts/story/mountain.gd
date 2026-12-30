class_name Mountain
extends Outdoors
## The way up to the cave: one path that winds along a slope, with the rock on its left and the valley open on its right.

## x, height, z. The hero comes in at the foot and leaves through the cave mouth.
const WAY: Array[Vector3] = [Vector3(0, 0, 40), Vector3(0, 0, 24), Vector3(-6, 1.5, 6), Vector3(2, 5, -14), Vector3(16, 8.5, -30), Vector3(20, 12, -50), Vector3(8, 15.5, -68),
	Vector3(-10, 18.5, -82), Vector3(-14, 21.5, -102), Vector3(-2, 24, -120), Vector3(10, 26, -136), Vector3(12, 26, -152), Vector3(12.5, 26, -178)]
const MOUTH := Vector3(12.5, 26, -157)
## Where the small animals are, as shares of the way.
const NESTS: Array[float] = [0.18, 0.33, 0.47, 0.61]
const BASKET := 0.868                         ## and what the girl dropped, 18 m short of the cave

var _pts: PackedVector3Array = []             # the way, one point a metre


func _init() -> void:
	land = Rect2(-60, -170, 140, 220)
	var c := Curve3D.new()
	for i in WAY.size():
		var a := WAY[maxi(i - 1, 0)]
		var b := WAY[mini(i + 1, WAY.size() - 1)]
		c.add_point(WAY[i], (a - b) / 6.0, (b - a) / 6.0)
	c.bake_interval = 1.0
	_pts = c.get_baked_points()


func along(share: float) -> Vector3: return _pts[clampi(int(share * (_pts.size() - 1)), 0, _pts.size() - 1)]


## [how far from the way, its height here, + on the valley side]
func _way(x: float, z: float) -> Vector3:
	var near := 1e9
	var sum := 0.0
	var y := 0.0
	var side := 0.0
	for i in range(0, _pts.size(), 3):
		var q := _pts[i]
		var dx := x - q.x
		var dz := z - q.z
		var d2 := dx * dx + dz * dz
		var w := 1.0 / pow(d2 + 2.0, 3.0)
		sum += w
		y += q.y * w
		var n := _pts[mini(i + 1, _pts.size() - 1)] - q
		side += (dx * -n.z + dz * n.x) * w
		near = minf(near, d2)
	return Vector3(sqrt(near), y / sum, side / sum)


func height(x: float, z: float) -> float:
	var w := _way(x, z)
	var off := maxf(w.x - 4.2, 0.0)
	var lumps := _noise.get_noise_2d(x * 1.6, z * 1.6)
	var up := off * 1.15 + lumps * 5.0 * smoothstep(2.0, 16.0, off)
	var down := -off * 0.85 + lumps * 4.0 * smoothstep(3.0, 16.0, off)
	var y := w.y + lerpf(up, down, smoothstep(-2.5, 2.5, w.z)) * smoothstep(0.0, 3.0, off)
	var back := smoothstep(-157.0, -163.0, z)                       # the cliff the cave opens in
	y = lerpf(y, w.y + 26.0 + lumps * 8.0, back)
	y = maxf(y, -14.0 + _noise.get_noise_2d(x * 0.4, z * 0.4) * 9.0)      # valley floor
	return y + smoothstep(60.0, 300.0, -x - 20.0) * 90.0 + smoothstep(170.0, 420.0, -z) * 90.0 + smoothstep(130.0, 420.0, x) * 70.0 * (0.6 + _noise.get_noise_2d(x * 0.3, z * 0.3))


func ground(x: float, z: float) -> Color:
	var w := _way(x, z)
	var y := height(x, z)
	return Color(1.0 - smoothstep(1.6, 4.2, w.x), clampf(smoothstep(5.0, 16.0, w.x) * 0.45 + smoothstep(6.0, 34.0, y) * 0.35, 0.0, 1.0), 0.0, 1.0)


func build() -> void:
	rng.seed = 21
	start("late")
	build_ground()
	spawn = along(0.03)
	var n := _pts.size()
	for i in range(0, n, 3): keep_clear(_pts[i].x, _pts[i].z, 4.0)
	# Rail the way in: a hero who falls off the mountain is no use to anybody. The rail stands at the lip: past it he could slide down and not climb back.
	for i in range(0, n - 4, 4):
		var a := _pts[i]
		var b := _pts[i + 4]
		var mid := (a + b) * 0.5
		var yaw := atan2(b.x - a.x, b.z - a.z)
		var out := Vector3(cos(yaw), 0, -sin(yaw))
		for k: float in [-1.0, 1.0]: box(Vector3(0.5, 14, 5.2), Transform3D(Basis(Vector3.UP, yaw), mid + out * k * 5.0 + Vector3.UP * 3.0), props)
	box(Vector3(16, 14, 1), Transform3D(Basis.IDENTITY, _pts[0] + Vector3(0, 3, 2)), props)
	_mouth()
	# Rocks line the outer edge and lean in from the inner one
	for i in range(8, n - 14, 7):
		var a := _pts[i]
		var d := _pts[i + 1] - a
		var out := Vector3(-d.z, 0, d.x).normalized()          # toward the valley
		if rng.randf() < 0.75:
			var p := a + out * rng.randf_range(5.6, 7.4)
			put(["boulder_a", "boulder_b"][rng.randi() % 2], p.x, p.z, rng.randf() * TAU, rng.randf_range(0.6, 1.3), Vector3.ZERO, "", 0.15)
		if rng.randf() < 0.4:
			var p := a - out * rng.randf_range(8.5, 11.0)
			put(["crag_a", "crag_b"][rng.randi() % 2], p.x, p.z, rng.randf() * TAU, rng.randf_range(0.7, 1.25), Vector3.ZERO, "", 2.0)
	for i in range(12, n - 6, 5):
		if rng.randf() < 0.45:
			var d := _pts[i + 1] - _pts[i]
			var out := Vector3(-d.z, 0, d.x).normalized()
			var p := _pts[i] + out * rng.randf_range(2.6, 4.4) * (1.0 if rng.randf() < 0.5 else -1.0)
			put("mushrooms", p.x, p.z, rng.randf() * TAU, rng.randf_range(1.2, 2.0))
	var woods := func(x: float, z: float) -> float: return clampf(0.75 - maxf(height(x, z) - 24.0, 0.0) * 0.03, 0.0, 1.0)
	grow(["pine_a", "pine_b"], land.grow(-2.0), 420, woods, Vector3.ZERO, Vector2(0.75, 1.3), "", 0.4)
	grow(["pine_a", "pine_b"], land.grow(110.0), 620, func(x: float, z: float) -> float: return 0.0 if land.has_point(Vector2(x, z)) or height(x, z) > 60.0 else 0.8, Vector3.ZERO, Vector2(0.9, 1.7), "", 1.2)
	grow(["bush_a", "bush_b"], land.grow(-2.0), 150, func(_x: float, _z: float) -> float: return 0.9, Vector3.ZERO, Vector2(0.7, 1.3))
	grow(["grass"], land.grow(-2.0), 2600, func(x: float, z: float) -> float: return 1.0 if _way(x, z).x < 22.0 else 0.0, Vector3.ZERO, Vector2(0.8, 1.6))
	grow(["flowers"], land.grow(-2.0), 420, func(x: float, z: float) -> float: return 1.0 if _way(x, z).x < 16.0 else 0.0, Vector3.ZERO, Vector2(0.8, 1.5))
	# Home, down in the valley
	for h: Array in [[86, 8], [97, -4], [108, 6], [92, 20], [104, 24], [118, 14], [80, 26]]:
		put(["hut_a", "hut_b"][h[1] % 2 if h[1] > 0 else 0], h[0], h[1], h[0] * 1.7, 1.0, Vector3.ZERO, "", 0.4)
	smoke(at(97, -4, 4.0), 2.4, 18.0, Color(0.8, 0.77, 0.74, 0.22), 8)
	flush()
	Sfx.music("music_hub")


## A dark gap between leaning crags.
func _mouth() -> void:
	for e: Array in [[-6.0, -0.2, 1.35, 0.2], [6.2, -0.4, 1.4, 2.0], [-10.0, 1.4, 1.2, 1.0], [10.4, 1.4, 1.25, 4.0]]:
		var p := MOUTH + Vector3(e[0], 0, e[1])
		put("crag_a", p.x, p.z, e[3], e[2], Vector3.ZERO, "", 0.4)
		box(Vector3(4.0, 8, 4.0), Transform3D(Basis.IDENTITY, Vector3(p.x, MOUTH.y + 3, p.z)), body)
	var lintel := Art.node("boulder_b", "prop")
	add_child(lintel)
	lintel.transform = Transform3D(Basis.from_euler(Vector3(0.0, 0.5, 0.0)).scaled(Vector3(7.5, 5.0, 4.2)), MOUTH + Vector3(0.3, 7.0, -1.4))
	box(Vector3(14, 10, 1), Transform3D(Basis.IDENTITY, MOUTH + Vector3(0, 4, -1.2)), body)
	var dark := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(8.0, 6.0)
	dark.mesh = q
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(0.008, 0.007, 0.01)
	m.disable_fog = true
	dark.material_override = m
	dark.position = MOUTH + Vector3(0, 2.2, -0.6)
	add_child(dark)
	keep_clear(MOUTH.x, MOUTH.z, 9.0)


func views() -> Array:
	var v := []
	for s: float in [0.02, 0.22, 0.4, 0.6, 0.76, 0.84]:
		var a := along(s)
		v.append([a + Vector3(0, 3.2, 0), along(minf(s + 0.1, 1.0)) + Vector3.UP * 1.5])
	return v

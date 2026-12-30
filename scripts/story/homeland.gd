class_name Homeland
extends Outdoors
## The place it all happens: a village (age 0), the small kingdom it becomes (1), then the fortress with its great tower (2).
## One lie of the land for all three, so the player knows it again. South (+Z) is the road, west the mountain, north the castle.

const TOWN := Rect2(-60, -66, 120, 136)       ## what the walls of the fortress enclose
const GATE := Vector3(0, 0, 70)
const DOOR := Vector3(0, 0, -58)              ## the castle's doorway
const RUBBLE := Vector3(-31.9, 0, -53)          ## what blocks the way to the royal quarters, once it has come down
const TOWER := Vector3(0, 0, -142)
const CROWN := TOWER + Vector3(0, 288, 0)     ## where the ember hangs in the room at the top: high in it, or the gallery hides it from the street
const CASTLE := Rect2(-72, -190, 144, 137)    ## level ground under it all
const PATH_WEST := Vector3(-84, 0, -8)        ## where the mountain path begins
## The path to the mountain, and the road.
const WAYS: Array[Array] = [
	[Vector2(0, 0), Vector2(-14, 2), Vector2(-34, -3), Vector2(-58, -2), Vector2(-92, -10)],
	[Vector2(0, 170), Vector2(3, 130), Vector2(-2, 100), Vector2(0, 70), Vector2(0, 30), Vector2(0, 0)]]
const HUTS := [[-19, -13], [-7, -22], [9, -21], [21, -10], [25, 6], [17, 20], [-14, 22], [-28, 14], [30, -24], [-31, -22]]

var age := 0
var fallen := false          ## overrun: fires, smoke, and nobody on the walls
var ember_at := Vector3.ZERO  ## where the ember rests in this age


func height(x: float, z: float) -> float:
	var out := maxf(maxf(absf(x) - 62.0, 0.0), maxf(-186.0 - z, z - 74.0))
	var near_road := 1.0 - smoothstep(5.0, 24.0, _off_way(1, x, z)) if z > 60.0 else 0.0
	var wild := smoothstep(0.0, 60.0, out)
	var y := (_noise.get_noise_2d(x, z) * 7.0 + 2.5) * wild * (1.0 - near_road)
	y += _noise.get_noise_2d(x * 0.35 + 90.0, z * 0.35) * 34.0 * smoothstep(60.0, 260.0, out)
	# The mountain stands in the west and runs on behind the castle.
	var m := smoothstep(70.0, 330.0, -x - z * 0.12) + 0.75 * smoothstep(175.0, 420.0, -z - 20.0)
	y += m * (105.0 + 60.0 * absf(_noise.get_noise_2d(x * 0.6, z * 0.6 + 40.0)) + 26.0 * _noise.get_noise_2d(x * 2.0, z * 2.0))
	return y


func _off_way(i: int, x: float, z: float) -> float:
	var p := Vector2(x, z)
	var d := 1e9
	var w: Array = WAYS[i]
	for k in w.size() - 1: d = minf(d, p.distance_to(Geometry2D.get_closest_point_to_segment(p, w[k], w[k + 1])))
	return d


func ground(x: float, z: float) -> Color:
	var path := 1.0 - smoothstep(2.6, 5.6, _off_way(1, x, z))
	if age < 2: path = maxf(path, 1.0 - smoothstep(2.0, 4.8, _off_way(0, x, z)))
	var square := 1.0 - smoothstep(9.0, 15.0, Vector2(x, z).length())
	path = maxf(path, square)
	var paved := 0.0
	if age == 2 and TOWN.grow(1.0).has_point(Vector2(x, z)):
		paved = maxf(1.0 - smoothstep(4.0, 7.5, absf(x)), 1.0 - smoothstep(15.0, 20.0, Vector2(x, z).length()))
		if z < -28.0: paved = maxf(paved, 1.0 - smoothstep(17.0, 24.0, absf(x)))
		path = maxf(path, 0.62)
	var rock := smoothstep(26.0, 60.0, height(x, z)) * 0.9
	return Color(path, rock, paved, 1.0)


## all_ages: builds the three on top of each other, to be shown in turn with show_age().
func build(a: int, mood: String, overrun := false, all_ages := false) -> void:
	age = a
	fallen = overrun
	rng.seed = 77
	start(mood)
	build_ground()
	for w in WAYS:
		for i in w.size() - 1:
			for k in 6:
				var p: Vector2 = w[i].lerp(w[i + 1], k / 6.0)
				keep_clear(p.x, p.y, 3.6)
	keep_clear(0, 0, 15.0)
	if a == 0 or all_ages: _village("age0" if all_ages else "")
	if a == 1 or all_ages: _kingdom("age1" if all_ages else "")
	if a == 2 or all_ages: _fortress("age2" if all_ages else "")
	_nature()
	flush()
	if a == 2: Game.camera.rest = -0.14       # low, for the castle to stand over everything
	spawn = Vector3(3, 0, 40) if a == 0 else at(1.5, 161)
	Sfx.music("" if overrun else "music_hub")


func show_age(a: int) -> void:
	for i in 3: group("age%d" % i).visible = i == a


## Turned to face the middle of the square.
func _toward(x: float, z: float) -> float: return atan2(-x, -z)


func _village(to: String) -> void:
	for i in HUTS.size():
		var h: Array = HUTS[i]
		var b := i % 2 == 1
		put("hut_b" if b else "hut_a", h[0], h[1], _toward(h[0], h[1]), 1.0, Vector3(6.9, 5, 5.2) if b else Vector3(5.5, 5, 4.8), to)
		keep_clear(h[0], h[1], 5.5)
		if i % 3 == 0: smoke(at(h[0], h[1], 4.6), 1.6, 13.0, Color(0.75, 0.74, 0.73, 0.16), 8, to)
	put("well", 0, 0, 0.4, 1.0, Vector3(2.2, 2, 2.2), to)
	for e: Array in [["stall", 11, -8, -0.9, Vector3(3, 2, 2)], ["stall", -11.5, -8.5, 0.95, Vector3(3, 2, 2)], ["cart", 10.5, 10.5, 2.2, Vector3(1.8, 1.4, 2.6)], ["barrel_large", 14.2, -5.5, 0.3, Vector3(1.0, 1.4, 1.0)], ["crates_stacked", -14.5, -6.3, 0.5, Vector3(1.3, 1.8, 1.3)],
			["box_stacked", -17.0, 17.5, 0.2, Vector3(1.3, 1.5, 1.3)], ["barrel_large", 20.4, 14.2, 0, Vector3(1.0, 1.4, 1.0)]]:
		put(e[0], e[1], e[2], e[3], 1.0, e[4], to)
		keep_clear(e[1], e[2], 2.2)
	# Small fields, fenced, along the road
	for f: Array in [[17, 42, 5, 4], [-18, 46, 5, 5], [34, 26, 3, 3]]:
		var w: float = f[2] * 4.0
		var d: float = f[3] * 4.0
		for i in int(f[2]):
			for k: float in [-1.0, 1.0]: put("fence", f[0] - w * 0.5 + i * 4.0 + 2.0, f[1] + k * d * 0.5, 0.0, 1.0, Vector3(4, 1.2, 0.3), to)
		for i in int(f[3]):
			for k: float in [-1.0, 1.0]: put("fence", f[0] + k * w * 0.5, f[1] - d * 0.5 + i * 4.0 + 2.0, PI / 2, 1.0, Vector3(4, 1.2, 0.3), to)
		for i in int(w * d / 5.0): put("grass", f[0] + rng.randf_range(-0.46, 0.46) * w, f[1] + (floorf(rng.randf() * d * 0.6) / (d * 0.6) - 0.46) * d, rng.randf() * TAU, 1.5, Vector3.ZERO, to)
		keep_clear(f[0], f[1], maxf(w, d) * 0.62)
	ember_at = Vector3.ZERO


func _kingdom(to: String) -> void:
	for i in HUTS.size():
		var h: Array = HUTS[i]
		put(["house_a", "hut_b", "house_b"][i % 3], h[0], h[1], _toward(h[0], h[1]), 1.0, Vector3.ZERO, to)
		keep_clear(h[0], h[1], 6.0)
	for h: Array in [[-24, 32, 2.4], [14, 34, -1.57], [40, 2, -1.57], [-42, 4, 1.57], [38, 22, -2.0], [-14, 38, 1.57]]: put("house_a", h[0], h[1], h[2], 1.0, Vector3.ZERO, to)
	for i in 34:         # a first ring of wall
		var a := (i + 0.5) * TAU / 34.0
		if absf(angle_difference(a, 0.0)) < 0.12: continue
		put("palisade", sin(a) * 45.0, cos(a) * 45.0, a, 1.04, Vector3.ZERO, to)
	for i in 6:
		var a := (i + 0.5) * TAU / 6.0
		put("wall_tower", sin(a) * 45.0, cos(a) * 45.0, a, 0.72, Vector3.ZERO, to)
	put("plinth", 0, 0, 0, 1.0, Vector3.ZERO, to)
	for e: Array in [["stall", 11, -8, -0.9], ["stall", -11.5, -8.5, 0.95], ["stall", -12, 8, 2.2], ["cart", 10.5, 10.5, 2.2]]: put(e[0], e[1], e[2], e[3], 1.0, Vector3.ZERO, to)
	if age == 1: ember_at = Vector3(0, 1.9, 0)


func _fortress(to: String) -> void:
	# Walls, 8 m at a time, and one long box for each side
	for k: float in [-1.0, 1.0]:
		for i in 17: put("rampart", k * 60.0, -62.0 + i * 8.0, k * PI / 2, 1.0, Vector3.ZERO, to)
		box(Vector3(2.6, 12, 138), Transform3D(Basis.IDENTITY, Vector3(k * 60.0, 6, 1)), body)
		for i in 6: put("rampart", k * (12.4 + i * 8.0), 70, 0, 1.0, Vector3.ZERO, to)
		box(Vector3(52, 12, 2.6), Transform3D(Basis.IDENTITY, Vector3(k * 34.0, 6, 70)), body)
		box(Vector3(5.4, 14, 5.6), Transform3D(Basis.IDENTITY, Vector3(k * 5.7, 7, 70)), body)
		for z: float in [70, 24, -20]: put("wall_tower", k * 60.0, z, 0, 1.0, Vector3.ZERO, to)
	put("gatehouse", GATE.x, GATE.z, 0, 1.0, Vector3.ZERO, to)
	put("keep", DOOR.x, DOOR.z, 0, 1.0, Vector3.ZERO, to)
	for k: float in [-1.0, 1.0]:
		box(Vector3(50, 40, 8), Transform3D(Basis.IDENTITY, DOOR + Vector3(k * 38.0, 20, -3.0)), body)
		box(Vector3(8.4, 40, 8), Transform3D(Basis.IDENTITY, DOOR + Vector3(k * 8.9, 20, -1.0)), body)
		box(Vector3(10, 40, 10), Transform3D(Basis.IDENTITY, DOOR + Vector3(k * 15.5, 20, 1.5)), body)
		box(Vector3(18, 40, 18), Transform3D(Basis.IDENTITY, DOOR + Vector3(k * 55.0, 20, -4.0)), body)
	box(Vector3(11, 20, 1), Transform3D(Basis.IDENTITY, DOOR + Vector3(0, 10, -5.5)), body)
	for k: float in [-1.0, 1.0]:                  # doors ajar, and the dark behind them
		put("keep_door", DOOR.x + k * 4.7, DOOR.z + 0.6, -0.95 if k < 0.0 else PI + 0.95, 2.6, Vector3.ZERO, to)
	var dark := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(9.6, 14.0)
	dark.mesh = q
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(0.012, 0.008, 0.01)
	m.disable_fog = true
	dark.material_override = m
	dark.position = DOOR + Vector3(0, 7.0, -4.4)
	group(to).add_child(dark)
	put("great_tower", TOWER.x, TOWER.z, 0.0, 1.0, Vector3.ZERO, to)
	put("tower_broken" if fallen else "tower_lantern", TOWER.x, TOWER.z, 0.0, 1.0, Vector3.ZERO, to)
	keep_clear(DOOR.x, DOOR.z, 30.0)
	# Streets
	var n := 0
	for z: float in [58.0, 49.0, 40.0, 31.0, 22.0]:
		for k: float in [-1.0, 1.0]:
			n += 1
			_house_at(k * (11.6 + (n * 7 % 3) * 0.5), z, -k * PI / 2, n, to)
	for h: Array in [[-23, -9], [23, -11], [25, 5], [-25, 6], [-19, -24], [19, -25], [31, 20], [-31, 22], [36, -22], [-37, -20], [43, 0], [-44, 2], [29, 40], [-30, 42], [42, 30], [-44, 32], [30, 56], [-31, 57], [45, 50], [-47, 48], [43, -40], [-43, -40], [28, -42], [-29, -42]]:
		n += 1
		_house_at(h[0], h[1], _toward(h[0], h[1]) if Vector2(h[0], h[1]).length() < 30.0 else roundf(_toward(h[0], h[1]) / (PI / 2)) * PI / 2, n, to)
	put("plinth", 0, 0, 0, 1.0, Vector3(3.2, 1.0, 3.2), to)
	if age == 2 and ember_at == Vector3.ZERO: ember_at = CROWN
	if fallen: _overrun(to)


func _house_at(x: float, z: float, yaw: float, n: int, to: String) -> void:
	put("house_b" if n % 3 == 0 else "house_a", x, z, yaw, 1.0, Vector3(8.0, 8, 6.4) if n % 3 == 0 else Vector3(6.4, 8, 6.0), to)
	keep_clear(x, z, 6.0)


## The way to the royal quarters, under what fell from above.
func _rubble(to: String) -> void:
	for e: Array in [["boulder_a", 0, -1.6, 2.6], ["boulder_b", -3.0, -1.0, 2.2], ["boulder_b", 2.9, -1.2, 2.3], ["boulder_a", -1.4, 0.9, 1.5], ["boulder_b", 1.6, 0.8, 1.35], ["boulder_a", 4.6, 0.3, 1.1], ["boulder_a", -4.8, 0.4, 1.2], ["boulder_b", 0.2, 2.1, 0.7], ["boulder_a", -2.9, 2.2, 0.6]]:
		put(e[0], RUBBLE.x + e[1] * 1.35, RUBBLE.z + e[2] * 1.35, e[1] * 2.3 + e[2], e[3] * 1.5, Vector3.ZERO, to, 0.1)
	for e: Array in [[-1.6, 2.6, -1.6, 0.5, 0.9], [1.7, 2.9, -1.2, -0.7, -0.7], [0.2, 1.5, 0.8, 1.5, 0.35]]:      # beams
		var beam := MeshInstance3D.new()
		var m := BoxMesh.new()
		m.size = Vector3(0.5, 7.6, 0.5)
		beam.mesh = m
		var wood := StandardMaterial3D.new()
		wood.albedo_color = Color(0.13, 0.085, 0.055)
		wood.roughness = 1.0
		beam.material_override = wood
		beam.transform = Transform3D(Basis.from_euler(Vector3(e[3], 0.0, e[4])), RUBBLE + Vector3(e[0], e[1], e[2]) * 1.4)
		group(to).add_child(beam)
	box(Vector3(16, 7, 6.0), Transform3D(Basis.IDENTITY, RUBBLE + Vector3(0, 3.5, -1.0)), body)


## Fires and smoke. At the top of the tower the broken room still burns, and its smoke drifts off behind it.
func _overrun(to: String) -> void:
	_rubble(to)
	for e: Array in [[-11.6, 49.0, 7.6, 1.8, false], [24.0, 6.0, 7.0, 2.2, true], [-19.0, -24.0, 7.2, 2.2, false], [36.0, -22.0, 7.5, 2.4, false], [-31.0, 40.0, 7.4, 2.4, false]]:
		var p := Vector3(e[0], e[2], e[1])
		blaze(p, e[3], e[4], to)
		smoke(p + Vector3.UP, 7.0, 34.0, Color(0.075, 0.06, 0.06, 0.42), 12, to)
	for e: Array in [[8.0, 26.0], [-7.0, -30.0], [13.0, -14.0]]: blaze(at(e[0], e[1]), 1.0, true, to)
	for k: float in [-1.0, 1.0]:
		var veil := smoke(CROWN + Vector3(6.0, 14.0 + k * 14.0, -20.0), 74.0, 60.0, Color(0.2, 0.165, 0.16, 0.42), 30, to)
		(veil.material_override as StandardMaterial3D).disable_fog = true
		veil.scale_amount_min = 0.7
		veil.scale_amount_curve = null
		veil.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
		veil.emission_sphere_radius = 12.0
		veil.direction = Vector3(1, 0.5, -k * 0.4)
		veil.lifetime = 14.0
		veil.preprocess = 14.0
		veil.initial_velocity_min = 1.0
		veil.initial_velocity_max = 6.5
	for e: Array in [[-9.0, 4.0, 9.0], [7.0, -6.0, 12.0], [11.0, 9.0, 7.0], [-3.0, -11.0, 10.0]]: blaze(TOWER + Vector3(e[0], 250.0, e[1]), e[2], false, to)
	for e: Array in [["cart", 5.5, 56.0, 0.9, Vector3(1.8, 1.4, 2.6)], ["barrel_large", -6.6, 38.0, 0, Vector3(1, 1.4, 1)], ["crates_stacked", 6.8, 35.0, 0.6, Vector3(1.3, 1.8, 1.3)], ["box_stacked", -6.9, 57.0, 0.3, Vector3(1.3, 1.5, 1.3)],
			["barricade", -7.0, 11.0, 0.35, Vector3(4, 1.8, 1.4)], ["barricade", 7.2, 10.6, -0.4, Vector3(4, 1.8, 1.4)], ["barricade", -11.5, 8.0, 0.85, Vector3(4, 1.8, 1.4)], ["barricade", 11.6, 7.6, -0.9, Vector3(4, 1.8, 1.4)],
			["barricade", -12.0, -9.0, 2.4, Vector3(4, 1.8, 1.4)], ["barricade", 12.0, -9.5, -2.4, Vector3(4, 1.8, 1.4)], ["crates_stacked", 9.4, 4.8, 0.2, Vector3(1.3, 1.8, 1.3)], ["barrel_large", -9.6, 5.0, 0, Vector3(1, 1.4, 1)]]:
		put(e[0], e[1], e[2], e[3], 1.0, e[4], to)


func _nature() -> void:
	var town := age == 2
	var open := func(x: float, z: float) -> float:
		if town and TOWN.grow(5.0).has_point(Vector2(x, z)): return 0.0
		return 1.0
	var wood := func(x: float, z: float) -> float:         # thick in the west and along the road's far end, thin near the houses
		if town and (TOWN.grow(9.0).has_point(Vector2(x, z)) or CASTLE.has_point(Vector2(x, z))): return 0.0
		var r := Vector2(x, z * 0.8).length()
		return smoothstep(34.0, 80.0, r) * clampf(0.55 + _noise.get_noise_2d(x * 1.4, z * 1.4) * 1.6, 0.05, 1.0)
	var all := land.grow(-3.0)
	grow(["pine_a", "pine_b"], all, 300, wood, Vector3(0.6, 4, 0.6), Vector2(0.8, 1.35), "", 0.1)
	grow(["oak_a", "oak_b"], all, 80, wood, Vector3(0.7, 4, 0.7), Vector2(0.9, 1.3), "", 0.1)
	if not town:
		for p: Array in [[-9, 14, 1.1], [15, 2.5, 1.0], [-22, 3, 1.2], [6, 27, 1.15]]:
			put("oak_a", p[0], p[1], p[0], p[2], Vector3(0.7, 4, 0.7), "age0" if _groups.has("age0") else "")
	grow(["pine_a", "pine_b"], land.grow(130.0), 620, func(x: float, z: float) -> float:
		if land.has_point(Vector2(x, z)) or CASTLE.has_point(Vector2(x, z)) or height(x, z) > 75.0: return 0.0
		return clampf(0.5 + _noise.get_noise_2d(x * 1.2, z * 1.2) * 2.0, 0.0, 1.0), Vector3.ZERO, Vector2(0.9, 1.7), "", 0.9)
	grow(["bush_a", "bush_b"], all, 150, open, Vector3.ZERO, Vector2(0.8, 1.5))
	grow(["boulder_a", "boulder_b"], all, 60, wood, Vector3(1.3, 1, 1.3), Vector2(0.6, 1.5), "", 0.1)
	grow(["grass"], all, 3600, open, Vector3.ZERO, Vector2(0.8, 1.6))
	grow(["flowers"], all, 360, open, Vector3.ZERO, Vector2(0.8, 1.4))

class_name Outdoors
extends World
## Open country under a sky: rolling ground, paths, trees and houses. The village and the mountain add their own shape (height(), ground()).
## Fights outdoors belong on level ground at y = 0, since foes mark the ground they strike there.

const NEAR := 2.5            ## metres between corners of the ground one can walk on
const FAR := 20.0            ## and of the hills on the horizon
const CHUNK := 40.0          ## square of ground drawn in one piece
const BLADES := ["grass", "flowers"]
const PATCH := 80.0          ## square in which equal things are drawn together
const STONE: Array[String] = ["rampart", "palisade", "wall_tower", "gatehouse", "keep", "great_tower", "tower_lantern", "tower_broken", "plinth"]

## Light and air. sky/low: colours overhead and at the horizon.
const MOODS := {
	"morning": {"sky": Color(0.3, 0.47, 0.72), "low": Color(0.76, 0.8, 0.8), "sun": Color(1.0, 0.93, 0.8), "power": 1.35, "from": Vector3(-46, 48, 0), "ambient": Color(0.62, 0.67, 0.76), "fill": 1.05, "fog": [60.0, 420.0]},
	"late": {"sky": Color(0.31, 0.4, 0.58), "low": Color(0.87, 0.72, 0.56), "sun": Color(1.0, 0.79, 0.54), "power": 1.45, "from": Vector3(-27, 62, 0), "ambient": Color(0.62, 0.6, 0.66), "fill": 1.0, "fog": [45.0, 330.0]},
	"dusk": {"sky": Color(0.21, 0.23, 0.36), "low": Color(0.74, 0.54, 0.47), "sun": Color(1.0, 0.72, 0.5), "power": 1.15, "from": Vector3(-16, 40, 0), "ambient": Color(0.55, 0.52, 0.64), "fill": 1.1, "fog": [70.0, 700.0]},
	"evening": {"sky": Color(0.1, 0.13, 0.26), "low": Color(0.62, 0.37, 0.33), "sun": Color(1.0, 0.62, 0.42), "power": 0.8, "from": Vector3(-13, 112, 0), "ambient": Color(0.46, 0.47, 0.66), "fill": 0.95, "fog": [70.0, 760.0]},
	"fallen": {"sky": Color(0.24, 0.2, 0.22), "low": Color(0.47, 0.35, 0.32), "sun": Color(1.0, 0.7, 0.52), "power": 1.25, "from": Vector3(-33, 128, 0), "ambient": Color(0.62, 0.56, 0.6), "fill": 1.35, "fog": [50.0, 640.0]},
}

var spawn := Vector3.ZERO
var land := Rect2(-100, -110, 200, 280)      ## the ground one can walk on (x, z); a whole number of FAR each way
var folk: Array[ActorModel] = []
var _things := {}                             # [group, id, chunk] -> [Transform3D]
var _groups := {}                             # name -> Node3D, so that whole ages of a place can be shown in turn
var _taken: Array[Vector3] = []               # x, z, radius: where nothing may grow
var _noise := FastNoiseLite.new()
var _sun: DirectionalLight3D
static var _ground_mats := {}


# --- for each place to fill in ---------------------------------------------------------
func height(_x: float, _z: float) -> float: return 0.0

## What lies on the ground here: r = path, g = rock, b = paving, a = shade.
func ground(_x: float, _z: float) -> Color: return Color(0, 0, 0, 1)


func underfoot(p: Vector3) -> String:
	var g := ground(p.x, p.z)
	if g.b > 0.5 or g.g > 0.5: return "stone"
	return "dirt" if g.r > 0.5 else "grass"


func at(x: float, z: float, up := 0.0) -> Vector3:
	return Vector3(x, height(x, z) + up, z)


## The ground is not level, so the hero must never be put back to y = 0 (see player.gd); _physics_process below catches a fall instead.
func solid_ground(_p: Vector3) -> bool: return false
func walkable(p: Vector3) -> bool: return land.has_point(Vector2(p.x, p.z))


func _physics_process(_dt: float) -> void:
	var p := Game.player
	if not is_instance_valid(p): return
	for b: CharacterBody3D in [p] + Game.foes:
		var y := height(b.global_position.x, b.global_position.z)
		if b.global_position.y < y - 0.6: b.global_position.y = y + 0.05


# --- sky and light -----------------------------------------------------------------------
func start(mood: String) -> void:
	theme = Looks.make({"tint": Color.WHITE, "wall": "rock", "moss": Color(0.16, 0.2, 0.09, 0.45), "torch": Color(1.0, 0.5, 0.18)})
	_noise.seed = 7
	_noise.frequency = 0.02
	add_child(body)
	body.collision_layer = 1
	add_child(props)
	props.collision_layer = 16
	light(mood)
	Game.camera.cam.far = 620.0
	Game.camera.rest = -0.24
	Game.camera.look_up = 1.0


func light(mood: String) -> void:
	var m: Dictionary = MOODS[mood]
	var high: bool = Game.setting("quality") > 0
	for c in get_children():
		if c is WorldEnvironment: c.queue_free()
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := ProceduralSkyMaterial.new()
	sky.sky_top_color = m.sky
	sky.sky_horizon_color = m.low
	sky.sky_curve = 0.11
	sky.ground_horizon_color = m.low
	sky.ground_bottom_color = (m.low as Color).darkened(0.35)
	sky.sun_angle_max = 13.0
	sky.sun_curve = 0.09
	env.sky = Sky.new()
	env.sky.sky_material = sky
	env.sky.radiance_size = Sky.RADIANCE_SIZE_64
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = m.ambient
	env.ambient_light_energy = m.fill if high else m.fill + 0.25
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_light_color = m.low
	env.fog_depth_begin = m.fog[0]
	env.fog_depth_end = m.fog[1]
	env.fog_depth_curve = 1.0
	env.fog_density = 0.92
	env.fog_sky_affect = 0.0
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.05
	env.tonemap_white = 6.0
	if high:
		env.glow_enabled = true
		env.glow_intensity = 0.5
		env.glow_bloom = 0.02
		env.glow_hdr_threshold = 1.1
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	if _sun == null:
		_sun = DirectionalLight3D.new()
		_sun.shadow_enabled = high
		_sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
		_sun.directional_shadow_max_distance = 58.0
		_sun.directional_shadow_fade_start = 0.75
		_sun.shadow_opacity = 0.8
		add_child(_sun)
	_sun.light_color = m.sun
	_sun.light_energy = m.power
	_sun.rotation_degrees = m.from


# --- ground --------------------------------------------------------------------------------
func build_ground() -> void:
	var low: bool = Game.setting("quality") == 0
	var step := CHUNK
	var faces := PackedVector3Array()
	var x := land.position.x
	while x < land.end.x - 0.1:
		var z := land.position.y
		while z < land.end.y - 0.1:
			var r := Rect2(x, z, minf(step, land.end.x - x), minf(step, land.end.y - z))
			faces.append_array(_patch(r, NEAR, false, low))
			z += step
		x += step
	var shape := ConcavePolygonShape3D.new()
	shape.set_faces(faces)
	var c := CollisionShape3D.new()
	c.shape = shape
	body.add_child(c)
	var wide := land.grow(FAR * 18.0)
	_patch(wide, FAR, true, low)
	for e: Array in [[Vector3(land.size.x, 30, 1), Vector3(land.get_center().x, 0, land.position.y + 1)], [Vector3(land.size.x, 30, 1), Vector3(land.get_center().x, 0, land.end.y - 1)],
			[Vector3(1, 30, land.size.y), Vector3(land.position.x + 1, 0, land.get_center().y)], [Vector3(1, 30, land.size.y), Vector3(land.end.x - 1, 0, land.get_center().y)]]:
		box(e[0], Transform3D(Basis.IDENTITY, e[1] + Vector3.UP * height(e[1].x, e[1].z)), props)


## The near ground meets the far along straight 20 m edges, so along its border it follows them too.
func _seam(x: float, z: float) -> float:
	var h := func(a: float, b: float) -> float: return height(a, b)
	if is_equal_approx(x, land.position.x) or is_equal_approx(x, land.end.x):
		var k := (z - land.position.y) / FAR
		return lerpf(h.call(x, land.position.y + floorf(k) * FAR), h.call(x, land.position.y + ceilf(k) * FAR), k - floorf(k))
	if is_equal_approx(z, land.position.y) or is_equal_approx(z, land.end.y):
		var k := (x - land.position.x) / FAR
		return lerpf(h.call(land.position.x + floorf(k) * FAR, z), h.call(land.position.x + ceilf(k) * FAR, z), k - floorf(k))
	return height(x, z)


## One sheet of ground, corners `cell` apart. Returns its triangles. The far sheet leaves out what the near ones cover.
func _patch(r: Rect2, cell: float, far: bool, low: bool) -> PackedVector3Array:
	var nx := roundi(r.size.x / cell)
	var nz := roundi(r.size.y / cell)
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()
	var idx := PackedInt32Array()
	for j in nz + 1:
		for i in nx + 1:
			var px := r.position.x + i * cell
			var pz := r.position.y + j * cell
			v.append(Vector3(px, height(px, pz) if far else _seam(px, pz), pz))
			var e := cell * 0.5
			n.append(Vector3(height(px - e, pz) - height(px + e, pz), cell, height(px, pz - e) - height(px, pz + e)).normalized())
			c.append(ground(px, pz))
	var inner := land.grow(0.1)
	var faces := PackedVector3Array()
	for j in nz:
		for i in nx:
			var a := j * (nx + 1) + i
			if far and inner.encloses(Rect2(v[a].x, v[a].z, cell, cell)): continue
			var q := [a, a + 1, a + nx + 2, a, a + nx + 2, a + nx + 1]
			for k: int in q:
				idx.append(k)
				if not far: faces.append(v[k])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = n
	arr[Mesh.ARRAY_COLOR] = c
	arr[Mesh.ARRAY_INDEX] = idx
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	var m := MeshInstance3D.new()
	m.mesh = mesh
	m.material_override = _ground_mat(low)
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(m)
	return faces


func _ground_mat(low: bool) -> ShaderMaterial:
	if not _ground_mats.has(low):
		var m := ShaderMaterial.new()
		m.shader = load("res://shaders/ground%s.gdshader" % ("_low" if low else ""))
		m.set_shader_parameter("albedo_tex", preload("res://assets/surfaces/albedo.png"))
		m.set_shader_parameter("normal_tex", preload("res://assets/surfaces/normal_rough.png"))
		_ground_mats[low] = m
	return _ground_mats[low]


# --- things standing on it --------------------------------------------------------------------
func group(id: String) -> Node3D:
	if not _groups.has(id):
		var n := Node3D.new()
		n.name = id if id != "" else "always"
		add_child(n)
		_groups[id] = n
	return _groups[id]


## Stands a baked piece on the ground. `solid` = its footprint (x, height, z), none if zero; big things stop the camera as well.
func put(id: String, x: float, z: float, yaw := 0.0, size := 1.0, solid := Vector3.ZERO, to := "", sink := 0.0) -> void:
	var p := at(x, z, -sink)
	var turn := Basis(Vector3.UP, yaw)
	var side := CHUNK if id in BLADES else PATCH      # what fades nearby does so by the distance to the middle of its square
	var key := [to, id, Vector2i(floori(x / side), floori(z / side))]
	if not _things.has(key): _things[key] = []
	_things[key].append(Transform3D(turn * size, p))
	if solid != Vector3.ZERO: box(solid * size, Transform3D(turn, p + Vector3.UP * solid.y * size * 0.5), body if solid.x > 1.4 else props)


func keep_clear(x: float, z: float, r: float) -> void: _taken.append(Vector3(x, z, r))


func free_at(x: float, z: float, margin := 0.0) -> bool:
	for t in _taken:
		if Vector2(x - t.x, z - t.y).length() < t.z + margin: return false
	return true


## Trees, bushes, stones and grass wherever allow(x, z) says so (0 to 1 = how thickly).
func grow(what: Array, area: Rect2, n: int, allow: Callable, solid := Vector3.ZERO, sizes := Vector2(0.8, 1.25), to := "", sink := 0.0) -> void:
	for i in n:
		var x := rng.randf_range(area.position.x, area.end.x)
		var z := rng.randf_range(area.position.y, area.end.y)
		var yaw := rng.randf() * TAU
		var size := rng.randf_range(sizes.x, sizes.y)
		var id: String = what[rng.randi() % what.size()]
		if rng.randf() < allow.call(x, z) and free_at(x, z): put(id, x, z, yaw, size, solid if land.grow(-1.0).has_point(Vector2(x, z)) else Vector3.ZERO, to, sink)


func flush() -> void:
	var low: bool = Game.setting("quality") == 0
	for key: Array in _things:
		var id: String = key[1]
		var list: Array = _things[key]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = Art.mesh(id)
		var blades := id in BLADES
		mm.instance_count = list.size() if not (blades and low) else list.size() / 2
		for i in mm.instance_count: mm.set_instance_transform(i, list[i])
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		if blades:
			mi.material_override = _blades()
			mi.visibility_range_end = 52.0
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		else:
			mi.material_override = _stone() if id in STONE else Art.material("prop", theme.tint)
			if mm.mesh.get_aabb().size.length() < 5.0:          # nobody misses a barrel's shadow, or the barrel from afar
				mi.visibility_range_end = 105.0
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		group(key[0]).add_child(mi)
	_things.clear()


static var _blade_mat: ShaderMaterial

static func _blades() -> ShaderMaterial:
	if _blade_mat == null:
		_blade_mat = ShaderMaterial.new()
		_blade_mat.shader = load("res://shaders/grass.gdshader")
	return _blade_mat


## A column of smoke that leans with the wind. `wide` = metres across at the top.
func smoke(p: Vector3, wide: float, tall: float, c := Color(0.09, 0.075, 0.075, 0.5), n := 14, to := "") -> CPUParticles3D:
	var s := CPUParticles3D.new()
	s.amount = n if Game.setting("quality") > 0 else n / 2
	s.lifetime = tall / 4.0
	s.preprocess = s.lifetime
	s.direction = Vector3(0.25, 1, 0.1)
	s.spread = 7.0
	s.gravity = Vector3.ZERO
	s.initial_velocity_min = 3.4
	s.initial_velocity_max = 4.6
	s.angle_max = 360.0
	s.angular_velocity_min = -9.0
	s.angular_velocity_max = 9.0
	var q := QuadMesh.new()
	q.size = Vector2.ONE * wide
	s.mesh = q
	var grow_c := Curve.new()
	grow_c.add_point(Vector2(0, 0.25))
	grow_c.add_point(Vector2(1, 1))
	s.scale_amount_curve = grow_c
	var g := Gradient.new()
	g.colors = PackedColorArray([Color(1, 1, 1, 0), Color(1, 1, 1, 1), Color(1, 1, 1, 0)])
	g.offsets = PackedFloat32Array([0.0, 0.2, 1.0])
	s.color_ramp = g
	s.material_override = cloud_mat(c)
	s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	s.position = p           # before it enters the tree, or what it has already let out hangs at the origin
	group(to).add_child(s)
	return s


static func cloud_mat(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.billboard_keep_scale = true
	m.vertex_color_use_as_albedo = true
	m.albedo_texture = Game.fx._soft
	m.albedo_color = c
	return m


func blaze(p: Vector3, size: float, lit := false, to := "") -> void:
	for i in 3:
		var f := Game.fx.flame(size * [1.0, 0.7, 0.75][i], Color(1.0, 0.45, 0.12))
		group(to).add_child(f)
		f.position = p + Vector3([0.0, 0.5, -0.45][i], 0, [0.0, 0.2, 0.3][i]) * size * 0.5
	if not lit: return
	var l := OmniLight3D.new()
	l.light_color = Color(1.0, 0.5, 0.2)
	l.light_energy = 4.0
	l.omni_range = 13.0
	l.position = p + Vector3.UP * size
	group(to).add_child(l)


func _process(_dt: float) -> void: pass      # none of the tile world's housekeeping

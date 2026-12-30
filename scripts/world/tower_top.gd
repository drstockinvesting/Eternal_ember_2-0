class_name TowerTop
extends Node3D
## The room at the top of the great tower after the ember burst, where the last battle is fought: eight-sided, its windows and roof gone, the sky all round.
## Lies over a square boss room of 9 tiles. What the player saw from afar (tower_broken in tools/bake_story.gd) is built from the same pieces.

const HALF := 18.0            ## from the middle to a side
const SIDE := 14.912          ## length of a side
const FAR := 620.0            ## how far one sees from up here
const SKY := Color(0.05, 0.065, 0.14)
const LOW := Color(0.5, 0.24, 0.17)
const HAZE := Color(0.15, 0.09, 0.105)

var world: Dungeon
var room := {}
var mid := Vector3.ZERO
var open := 0.0               ## 0 = still down in the halls, 1 = under the sky
var inside := false           ## the camera is in the room: the rest of the floor lies far below it, out of sight
var _sky := ProceduralSkyMaterial.new()
var _sun: DirectionalLight3D
var _only_inside := Node3D.new()
var _hidden: Array[Node3D] = []
var _seen := 0.0


## Call after the tiles and the stairs are planned and before flush().
static func raise(w: Dungeon, r: Dictionary) -> TowerTop:
	var top := TowerTop.new()
	top.world = w
	top.room = r
	top.mid = w.center(r)
	w.add_child(top)
	top._build()
	return top


## Is this point of the square inside the eight sides?
static func within(p: Vector3, middle: Vector3) -> bool:
	return absf(p.x - middle.x) + absf(p.z - middle.z) < HALF * sqrt(2.0)


static func side(j: int) -> Transform3D:
	var a := j * TAU / 8.0
	return Transform3D(Basis(Vector3.UP, a + PI), Vector3(sin(a), 0, cos(a)) * HALF)


func _build() -> void:
	add_child(_only_inside)
	_only_inside.visible = false
	for c in world.get_children(): if c is DirectionalLight3D: _sun = c
	_sky.sun_angle_max = 0.0
	_sky.sky_curve = 0.1
	_sky.ground_curve = 0.06
	# Doorways and the way down: [middle, half the width no wall may stand in]
	var doors: Array[Array] = []
	for d: Vector2i in DungeonGen.DIRS:
		var at := Vector3.ZERO
		var n := 0
		for t: Vector2i in world.tiles:
			if world.tiles[t] != room.id or not world.tiles.has(t + d) or room.rect.has_point(t + d): continue
			at += world.pos(t) + Vector3(d.x, 0, d.y) * World.T * 0.5
			n += 1
		if n == 0: continue
		at /= n
		doors.append([at, 5.6])
		var xf := Transform3D(Basis(Vector3.UP, atan2(-d.x, -d.y)), at)
		_piece("top_gate", xf, self)
		_piece("top_arch", xf, _only_inside)         # or it hangs before the camera in a fight beside the doorway
		_piece("top_house", xf, _only_inside)
		var dark := MeshInstance3D.new()             # one-sided: seen from the room, not on the way in
		var q := QuadMesh.new()
		q.size = Vector2(8.4, 5.6)
		dark.mesh = q
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.albedo_color = Color(0.012, 0.008, 0.01)
		m.disable_fog = true
		dark.material_override = m
		dark.transform = xf * Transform3D(Basis.IDENTITY, Vector3(0, 2.8, -0.75))
		_only_inside.add_child(dark)
	var down: Transform3D = world.stairs.down * Transform3D(Basis.IDENTITY, Vector3(0, 0, -World.STAIR_RUN.down))
	doors.append([down.origin, 2.6])
	_piece("top_house", down, _only_inside)
	_piece("top_ruin", Transform3D(Basis.IDENTITY, mid), self)
	for j in 8:
		var s := Transform3D(Basis.IDENTITY, mid) * side(j)
		if s.origin.distance_to(down.origin) > 6.0: _piece("top_ledge", s, _only_inside)
		for k in 8:
			var p := s * Transform3D(Basis.IDENTITY, Vector3((k - 3.5) * SIDE / 8.0, 0, 0))
			if doors.any(func(e: Array) -> bool: return p.origin.distance_to(e[0]) < e[1]): continue
			var low: bool = absf(angle_difference(j * TAU / 8.0, 0.0)) < 0.9 and k % 2 == 0      # the blast went out to the south
			world.batch("top_sill%d" % (1 if low else 1 + world.dress.randi() % 3), world.tile_at(p.origin.move_toward(mid, 1.0)), p)
		if j % 2 == 1:         # the corner of the square behind a slanting side is solid
			world.box(Vector3(SIDE, 5, 7.6), s * Transform3D(Basis.IDENTITY, Vector3(0, 2.5, -3.8)), world.body)
	_mountains()
	_sparks()


func _piece(id: String, xf: Transform3D, to: Node3D) -> void:
	var m := MeshInstance3D.new()
	m.mesh = Art.mesh(id)
	m.material_override = Art.material("world", Color(0.86, 0.8, 0.8), Color.BLACK, {"moss": Color(0.1, 0.09, 0.09, 0.5), "wet": 0.0, "dirt": 0.6, "snow": Color(1, 1, 1, 0)})
	m.transform = xf
	to.add_child(m)


## The range round the valley, seen from above its lower peaks: a dark edge that sinks into the haze.
func _mountains() -> void:
	var noise := FastNoiseLite.new()
	noise.seed = 7
	noise.frequency = 0.011
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	const N := 120
	for ring: Array in [[520.0, 26.0, 0.55], [390.0, -14.0, 1.0]]:       # distance, height of the peaks, how dark
		for i in N:
			var q := []
			for k: int in [i, i + 1]:
				var a := TAU * (k % N) / N
				var o := Vector3(sin(a), 0, cos(a)) * float(ring[0])
				var h: float = ring[1] + 62.0 * noise.get_noise_2d(o.x + ring[0], o.z) + 22.0 * noise.get_noise_2d(o.x * 4.0, o.z * 4.0)
				q.append([o + Vector3.UP * h, o + Vector3.DOWN * 130.0])
			for v: Array in [[0, 0], [1, 0], [1, 1], [0, 0], [1, 1], [0, 1]]:
				st.set_color(Color(LOW.lerp(Color(0.035, 0.022, 0.035), ring[2] * 0.9), 0.0 if v[1] == 1 else 1.0))
				st.add_vertex(q[v[0]][v[1]])
	var m := MeshInstance3D.new()
	m.mesh = st.commit()
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.vertex_color_use_as_albedo = true
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.disable_fog = true
	m.material_override = mat
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.position = mid
	_only_inside.add_child(m)


## What still drifts up from the broken ember.
func _sparks() -> void:
	var s := CPUParticles3D.new()
	s.amount = 46 if Game.setting("quality") > 0 else 20
	s.lifetime = 7.0
	s.preprocess = 7.0
	s.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	s.emission_box_extents = Vector3(17, 0.5, 17)
	s.direction = Vector3(0.3, 1, 0.15)
	s.spread = 20.0
	s.gravity = Vector3(0.12, 0.1, 0.05)
	s.initial_velocity_min = 0.6
	s.initial_velocity_max = 1.9
	var q := QuadMesh.new()
	q.size = Vector2.ONE * 0.13
	s.mesh = q
	s.material_override = Game.fx.glow_mat(Color(1.0, 0.5, 0.16, 0.9))
	s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	s.position = mid
	_only_inside.add_child(s)


func _exit_tree() -> void:
	if is_instance_valid(Game.camera): Game.camera.cam.far = 90.0


func _process(dt: float) -> void:
	if not is_instance_valid(Game.player) or world._env == null: return
	var p := Game.player.global_position - mid
	var out := maxf(maxf(absf(p.x), absf(p.z)) - HALF, 0.0)
	var to := 1.0 - clampf(out / 7.0, 0.0, 1.0)
	if to != open:
		open = move_toward(open, to, dt * 1.6)
		_light()
	elif world.gloom != _seen: _light()
	var c := Game.camera.cam.global_position - mid
	var now := maxf(absf(c.x), absf(c.z)) < HALF and out == 0.0
	if now != inside: _enter(now)


func _light() -> void:
	_seen = world.gloom
	var env := world._env
	var t := world.theme
	var k := smoothstep(0.0, 1.0, open)
	var dim := 1.0 - 0.7 * world.gloom
	env.background_mode = Environment.BG_SKY if k > 0.0 else Environment.BG_COLOR
	Game.camera.cam.far = FAR if k > 0.0 else 90.0
	if k > 0.0:
		if env.sky.sky_material != _sky: env.sky.sky_material = _sky
		var low := (t.fog as Color).lerp(LOW, k) * dim
		_sky.sky_top_color = (t.fog as Color).lerp(SKY, k) * dim
		_sky.sky_horizon_color = low
		_sky.ground_horizon_color = low
		_sky.ground_bottom_color = (t.fog as Color).lerp(HAZE, k) * dim
	env.fog_light_color = (t.fog as Color).lerp(HAZE, k)
	env.fog_depth_begin = lerpf(15.0, 40.0, k)
	env.fog_depth_end = lerpf(46.0, 420.0, k * k)
	env.fog_sky_affect = 0.0 if k > 0.0 else 1.0
	env.ambient_light_color = (t.ambient as Color).lerp(Color(0.66, 0.66, 0.82), k)
	if _sun:
		_sun.light_color = (t.sun as Color).lerp(Color(1.0, 0.74, 0.58), k)
		_sun.light_energy = lerpf(0.55, 0.95, k) * dim


func _enter(now: bool) -> void:
	inside = now
	_only_inside.visible = now
	for n in _hidden: if is_instance_valid(n): n.visible = true
	_hidden.clear()
	if now:
		var home := world.chunk_of(room.center)
		for c: Vector2i in world._chunks: if c != home: _hidden.append(world._chunks[c])
		for n in world.get_children():
			if not n is GeometryInstance3D and not n is RoomHazard and not n is Light3D: continue
			var d: Vector3 = n.global_position - mid
			if n.visible and maxf(absf(d.x), absf(d.z)) > HALF + 5.0 and n != world._hero_light and not n is DirectionalLight3D: _hidden.append(n)
	for n in _hidden: n.visible = false

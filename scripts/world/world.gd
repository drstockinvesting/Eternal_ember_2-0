class_name World
extends Node3D
## Shared tile-world builder. Static geometry is batched into MultiMeshes per chunk.

const T := 4.0

var tiles := {}
var theme := {}
var rng := RandomNumberGenerator.new()
var interactables: Array[Dictionary] = []   # {pos, r, label, fn, icon}
var breakables: Array[Dictionary] = []
var body := StaticBody3D.new()               # walls + floor: blocks everything incl. the camera
var props := StaticBody3D.new()              # furniture: blocks bodies, never the camera
var _walls := {}                            # [tile, dir] -> [kind, Transform3D], batched on flush
var _batches := {}                          # chunk -> mesh name -> [Transform3D]
var _chunks := {}
var _cull_t := 0.0
var _hero_light := OmniLight3D.new()
var _torch_lights: Array[OmniLight3D] = []


func pos(t: Vector2i) -> Vector3:
	return Vector3(t.x * T + T * 0.5, 0, t.y * T + T * 0.5)


func tile_at(p: Vector3) -> Vector2i:
	return Vector2i(floori(p.x / T), floori(p.z / T))


func walkable(p: Vector3) -> bool:
	return tiles.has(tile_at(p))


func chunk_of(t: Vector2i) -> Vector2i:
	return Vector2i(floori(t.x / float(DungeonGen.CELL)), floori(t.y / float(DungeonGen.CELL)))


func batch(id: String, t: Vector2i, xf: Transform3D) -> void:
	if id in ["pier", "post"]: id += "_" + theme.wall
	var c := chunk_of(t)
	if not _batches.has(c): _batches[c] = {}
	if not _batches[c].has(id): _batches[c][id] = []
	_batches[c][id].append(xf)


func box(size: Vector3, xf: Transform3D, to: StaticBody3D = null) -> CollisionShape3D:
	var c := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = size
	c.shape = b
	c.transform = xf
	(to if to else props).add_child(c)
	return c


func setup_environment() -> void:
	var high: bool = Game.setting("quality") > 0
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = theme.fog
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = theme.ambient
	env.ambient_light_energy = 0.7 if high else 1.0
	# A dim painted sky exists only to give metal and wet stone something to reflect.
	var sky := ProceduralSkyMaterial.new()
	sky.sky_top_color = theme.sun.lerp(Color(0.6, 0.6, 0.6), 0.6) * 0.55
	sky.sky_horizon_color = theme.torch.lerp(Color(0.8, 0.7, 0.6), 0.5) * 0.3
	sky.ground_horizon_color = theme.torch.lerp(Color(0.8, 0.7, 0.6), 0.5) * 0.22
	sky.ground_bottom_color = theme.fog
	sky.sun_angle_max = 0.0
	env.sky = Sky.new()
	env.sky.sky_material = sky
	env.sky.radiance_size = Sky.RADIANCE_SIZE_64
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_light_color = theme.fog
	env.fog_depth_begin = 15.0
	env.fog_depth_end = 46.0
	env.fog_density = 1.0
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.25
	env.tonemap_white = 6.0
	if high:
		env.glow_enabled = true
		env.glow_intensity = 0.6
		env.glow_bloom = 0.03
		env.glow_hdr_threshold = 1.0
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.06
	env.adjustment_saturation = 0.95
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.light_color = theme.sun
	sun.light_energy = 0.55
	sun.rotation_degrees = Vector3(-58, 38, 0)
	sun.shadow_enabled = high
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.directional_shadow_max_distance = 32.0
	sun.shadow_opacity = 0.85
	add_child(sun)
	# Soft warm pool around the hero: the fight always reads, the room beyond stays dark.
	_hero_light.light_color = Color(1.0, 0.8, 0.6)
	_hero_light.light_energy = 1.7
	_hero_light.omni_range = 11.0
	_hero_light.omni_attenuation = 1.0
	_hero_light.light_specular = 0.6
	_hero_light.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(_hero_light)


## Floors, walls, corner pillars and collision from the tile map.
func build_tiles() -> void:
	add_child(body)
	body.collision_layer = 1
	add_child(props)
	props.collision_layer = 16
	var lo := Vector2i(9999, 9999)
	var hi := -lo
	for t: Vector2i in tiles:
		lo = lo.min(t)
		hi = hi.max(t)
		var id := "floor_flag"
		var r := rng.randf()
		if tiles[t] == -1: id = "floor_dirt"
		elif r < 0.06: id = "floor_tile_big_grate"
		batch(id, t, Transform3D(Basis.IDENTITY, pos(t)))      # unrotated: the flagstones run on from tile to tile
	var size := Vector2(hi - lo + Vector2i.ONE) * T
	box(Vector3(size.x + 8, 2, size.y + 8), Transform3D(Basis.IDENTITY, Vector3((lo.x + hi.x + 1) * T * 0.5, -1.0, (lo.y + hi.y + 1) * T * 0.5)), body)
	var corners := {}
	for t: Vector2i in tiles:
		for d in DungeonGen.DIRS:
			if tiles.has(t + d): continue
			var p := pos(t) + Vector3(d.x, 0, d.y) * T * 0.5
			var yaw := 0.0 if d.x == 0 else PI / 2
			if d == Vector2i.DOWN or d == Vector2i.RIGHT: yaw += PI
			var r := rng.randf()
			var kind := "rib" if posmod(t.x + t.y, 3) == 0 else ("plain" if r < 0.6 else ("niche" if r < 0.86 else "ruin"))
			_walls[[t, d]] = [kind, Transform3D(Basis(Vector3.UP, yaw), p)]
			box(Vector3(T, 5, 1), Transform3D(Basis(Vector3.UP, yaw), p + Vector3.UP * 2.5), body)
		for c in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1)]:
			corners[t + c] = true
	for c: Vector2i in corners:       # cover convex wall corners
		var n := 0
		for o in [Vector2i(0, 0), Vector2i(-1, 0), Vector2i(0, -1), Vector2i(-1, -1)]:
			if tiles.has(c + o): n += 1
		if n == 3:
			batch("pier", c, Transform3D(Basis.IDENTITY, Vector3(c.x * T, 0, c.y * T)))
			box(Vector3(1.4, 5, 1.4), Transform3D(Basis.IDENTITY, Vector3(c.x * T, 2.5, c.y * T)), body)


func flush() -> void:
	for k: Array in _walls: batch("wall_%s_%s" % [theme.wall, _walls[k][0]], k[0], _walls[k][1])
	_walls.clear()
	for c: Vector2i in _batches:
		var node := Node3D.new()
		add_child(node)
		_chunks[c] = node
		for id: String in _batches[c]:
			var list: Array = _batches[c][id]
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.mesh = Art.mesh(id)
			mm.instance_count = list.size()
			for i in list.size(): mm.set_instance_transform(i, list[i])
			var mi := MultiMeshInstance3D.new()
			mi.multimesh = mm
			var stone := id.begins_with("floor") or id.begins_with("wall") or id.begins_with("pier") or id.begins_with("post")
			mi.material_override = Art.material("world", theme.tint, Color.BLACK, {"moss": theme.moss, "wet": theme.wet}) if stone else Art.material("prop", theme.tint)
			if id.begins_with("floor"): mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			node.add_child(mi)
	_batches.clear()


## Fixtures need a flat panel behind them, never a niche, buttress or broken wall.
func _flat(t: Vector2i, d: Vector2i) -> void:
	if _walls.has([t, d]): _walls[[t, d]][0] = "plain"


func banner(id: String, t: Vector2i, d: Vector2i) -> void:
	_flat(t, d)
	batch(id, t, Transform3D(Basis(Vector3.UP, atan2(-d.x, -d.y)), pos(t) + Vector3(d.x, 0, d.y) * (T * 0.5 - 0.14)))


## A wall torch facing into the room from tile edge direction d.
func torch(t: Vector2i, d: Vector2i, light: bool) -> void:
	_flat(t, d)
	var p := pos(t) + Vector3(d.x, 0, d.y) * (T * 0.5 - 0.5) + Vector3.UP * 2.1
	var yaw := atan2(-d.x, -d.y)
	batch("torch_mounted", t, Transform3D(Basis(Vector3.UP, yaw), p))
	var f := Game.fx.flame(1.1, theme.torch)
	add_child(f)
	f.position = p + Vector3(-d.x, 0, -d.y) * 0.42 + Vector3.UP * 0.55
	if light:
		var l := OmniLight3D.new()
		l.light_color = theme.torch.lerp(Color(1.0, 0.86, 0.7), 0.55 if theme.torch.r < 0.9 else 0.2)     # vivid flame, believable light
		l.light_energy = 6.0
		l.omni_range = 15.0
		l.omni_attenuation = 1.2
		l.position = f.position + Vector3(-d.x, 0.3, -d.y) * 0.8
		add_child(l)
		_torch_lights.append(l)


func add_interactable(p: Vector3, label: String, fn: Callable, r := 2.6) -> Dictionary:
	var i := {"pos": p, "label": label, "fn": fn, "r": r}
	interactables.append(i)
	return i


func nearest_interactable(p: Vector3) -> Dictionary:
	var best := {}
	var bd := 1e9
	for i in interactables:
		var d: float = Vector2(i.pos.x - p.x, i.pos.z - p.z).length()
		if d < i.r and d < bd:
			bd = d
			best = i
	return best


func strike(p: Vector3, fwd: Vector3, reach: float, cos_arc: float) -> void:
	for i in range(breakables.size() - 1, -1, -1):
		var b := breakables[i]
		var d: Vector3 = b.pos - p
		d.y = 0.0
		if d.length() < reach + 0.7 and (d.length() < 0.9 or fwd.dot(d.normalized()) > cos_arc):
			breakables.remove_at(i)
			b.node.queue_free()
			b.shape.queue_free()
			Sfx.play_at("break", b.pos)
			Game.fx.burst(b.pos + Vector3.UP * 0.7, Color(0.5, 0.33, 0.18), 18, 7.0, 1.8, 0.6, Vector3.UP, 80.0, 16.0)
			on_break(b.pos)


func on_break(_p: Vector3) -> void:
	pass


func _process(dt: float) -> void:
	if is_instance_valid(Game.player): _hero_light.position = Game.player.get_global_transform_interpolated().origin + Vector3(0, 3.4, 0.6)
	_cull_t -= dt
	if _cull_t > 0.0 or not is_instance_valid(Game.player): return
	_cull_t = 0.25
	var p := Game.player.global_position
	for c: Vector2i in _chunks:
		var o := (Vector2(c) + Vector2(0.5, 0.5)) * DungeonGen.CELL * T
		_chunks[c].visible = o.distance_to(Vector2(p.x, p.z)) < 82.0
	var flick := Time.get_ticks_msec() * 0.001
	for l in _torch_lights:
		l.visible = l.global_position.distance_to(p) < 34.0
		l.light_energy = 6.0 + sin(flick * 9.0 + l.position.x) * 0.5

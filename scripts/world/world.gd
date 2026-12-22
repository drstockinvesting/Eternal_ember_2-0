class_name World
extends Node3D
## Shared tile-world builder. Static geometry is batched into MultiMeshes per chunk.

const T := 4.0

static var _mesh_cache := {}
var tiles := {}
var theme := {}
var rng := RandomNumberGenerator.new()
var interactables: Array[Dictionary] = []   # {pos, r, label, fn, icon}
var breakables: Array[Dictionary] = []
var body := StaticBody3D.new()               # walls + floor: blocks everything incl. the camera
var props := StaticBody3D.new()              # furniture: blocks bodies, never the camera
var _batches := {}                          # chunk -> mesh name -> [Transform3D]
var _chunks := {}
var _cull_t := 0.0
var _torch_lights: Array[OmniLight3D] = []


func pos(t: Vector2i) -> Vector3:
	return Vector3(t.x * T + T * 0.5, 0, t.y * T + T * 0.5)


func tile_at(p: Vector3) -> Vector2i:
	return Vector2i(floori(p.x / T), floori(p.z / T))


func walkable(p: Vector3) -> bool:
	return tiles.has(tile_at(p))


static func mesh_of(id: String) -> Mesh:
	if not _mesh_cache.has(id):
		var n: Node = load("res://assets/dungeon/%s.glb" % id).instantiate()
		_mesh_cache[id] = (n.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D).mesh
		n.free()
	return _mesh_cache[id]


func scene_of(id: String) -> Node3D:
	return load("res://assets/dungeon/%s.glb" % id).instantiate()


func chunk_of(t: Vector2i) -> Vector2i:
	return Vector2i(floori(t.x / float(DungeonGen.CELL)), floori(t.y / float(DungeonGen.CELL)))


func batch(id: String, t: Vector2i, xf: Transform3D) -> void:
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
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = theme.fog * 0.7
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = theme.ambient
	env.ambient_light_energy = 0.48
	env.fog_enabled = true
	env.fog_light_color = theme.fog
	env.fog_density = 0.0
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_depth_begin = 12.0
	env.fog_depth_end = 44.0
	env.fog_density = 1.0
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 1.1
	if Game.setting("quality") > 0:
		env.glow_enabled = true
		env.glow_intensity = 0.55
		env.glow_bloom = 0.04
		env.glow_hdr_threshold = 0.95
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.08
	env.adjustment_saturation = 1.12
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.light_color = theme.sun
	sun.light_energy = 0.55
	sun.rotation_degrees = Vector3(-58, 38, 0)
	sun.shadow_enabled = Game.setting("quality") > 0
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.directional_shadow_max_distance = 32.0
	sun.shadow_opacity = 0.8
	add_child(sun)


## Floors, walls, corner pillars and collision from the tile map.
func build_tiles(floor_mesh := "floor_tile_large") -> void:
	add_child(body)
	body.collision_layer = 1
	add_child(props)
	props.collision_layer = 16
	var lo := Vector2i(9999, 9999)
	var hi := -lo
	for t: Vector2i in tiles:
		lo = lo.min(t)
		hi = hi.max(t)
		var id := floor_mesh
		var r := rng.randf()
		if tiles[t] == -1: id = "floor_dirt_large"
		elif r < 0.09: id = "floor_tile_big_grate"
		elif r < 0.17: id = "floor_dirt_large"
		batch(id, t, Transform3D(Basis(Vector3.UP, rng.randi_range(0, 3) * PI / 2), pos(t)))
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
			var id := "wall" if r < 0.74 else ("wall_cracked" if r < 0.86 else ("wall_arched" if r < 0.93 else "wall_window_closed"))
			batch(id, t, Transform3D(Basis(Vector3.UP, yaw), p))
			box(Vector3(T, 5, 1), Transform3D(Basis(Vector3.UP, yaw), p + Vector3.UP * 2.5), body)
		for c in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1)]:
			corners[t + c] = true
	for c: Vector2i in corners:       # cover convex wall corners
		var n := 0
		for o in [Vector2i(0, 0), Vector2i(-1, 0), Vector2i(0, -1), Vector2i(-1, -1)]:
			if tiles.has(c + o): n += 1
		if n == 3:
			batch("pillar", c, Transform3D(Basis.IDENTITY, Vector3(c.x * T, 0, c.y * T)))
			box(Vector3(1.4, 5, 1.4), Transform3D(Basis.IDENTITY, Vector3(c.x * T, 2.5, c.y * T)), body)


static var _tint_cache := {}
static func _tinted(src: Material, c: Color) -> Material:
	var key := [src, c]
	if not _tint_cache.has(key):
		var d := src.duplicate() as StandardMaterial3D
		d.albedo_color = Color(c.r, c.g, c.b)
		d.roughness = 0.95
		_tint_cache[key] = d
	return _tint_cache[key]


func flush() -> void:
	for c: Vector2i in _batches:
		var node := Node3D.new()
		add_child(node)
		_chunks[c] = node
		for id: String in _batches[c]:
			var list: Array = _batches[c][id]
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.mesh = mesh_of(id)
			mm.instance_count = list.size()
			for i in list.size(): mm.set_instance_transform(i, list[i])
			var mi := MultiMeshInstance3D.new()
			mi.multimesh = mm
			mi.material_override = _tinted(mm.mesh.surface_get_material(0), theme.get("tint", Color.WHITE) * (0.58 if id.begins_with("floor") else 0.72))
			if id.begins_with("floor"): mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			node.add_child(mi)
	_batches.clear()


## A wall torch facing into the room from tile edge direction d.
func torch(t: Vector2i, d: Vector2i, light: bool) -> void:
	var p := pos(t) + Vector3(d.x, 0, d.y) * (T * 0.5 - 0.5) + Vector3.UP * 2.1
	var yaw := atan2(-d.x, -d.y)
	batch("torch_mounted", t, Transform3D(Basis(Vector3.UP, yaw), p))
	var f := Game.fx.flame(1.1, theme.torch)
	add_child(f)
	f.position = p + Vector3(-d.x, 0, -d.y) * 0.42 + Vector3.UP * 0.55
	if light:
		var l := OmniLight3D.new()
		l.light_color = theme.torch
		l.light_energy = 3.4
		l.omni_range = 12.0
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
		l.light_energy = 3.4 + sin(flick * 9.0 + l.position.x) * 0.25

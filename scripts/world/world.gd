class_name World
extends Node3D
## Shared tile-world builder. Static geometry is batched into MultiMeshes per chunk.

const T := 4.0

const FOOTING := {"floor_dirt": "dirt", "floor_planks": "wood"}      # everything else is hard

var tiles := {}
var _carpets := {}                          # tile -> [[middle of a length of carpet, does it run along x]]
var theme := {}
var rng := RandomNumberGenerator.new()
var dress := RandomNumberGenerator.new()     # dice for looks alone, so that they never change what a floor holds
var interactables: Array[Dictionary] = []   # {pos, r, label, fn, icon}
var breakables: Array[Dictionary] = []
var stairs := {}                            # "on" (further into the tower) / "back" -> Transform3D where the flight leaves this floor, -Z leads along it
var flights := {}                           # "on" / "back" -> "up" or "down", the way that flight goes
var body := StaticBody3D.new()               # walls + floor: blocks everything incl. the camera
var props := StaticBody3D.new()              # furniture: blocks bodies, never the camera
var _walls := {}                            # [tile, dir] -> [kind, Transform3D], batched on flush
var _batches := {}                          # chunk -> mesh name -> [Transform3D]
var _chunks := {}
var _pits := {}                             # "on" / "back" -> stairwell opening in the floor slab (x, z), for flights that go down
var _pit_tiles: Array[Vector2i] = []
var _stair_tiles: Array[Vector2i] = []
var _arches := {}                            # [tile, dir] of the wall panels that stairs replace with an archway
var _ends := {}                             # "on" / "back" -> the tile at whose wall the flight is
var _lid: Node3D                           # what hides the flight on until it opens
var _cull_t := 0.0
var _hero_light := OmniLight3D.new()
var _torch_lights: Array[OmniLight3D] = []
var _mark_lights: Array[OmniLight3D] = []    # one at each landmark that gives light
var torches: Array[Vector3] = []             # every wall torch, lit or merely burning
var gloom := 0.0                             # 0..1, how far a hazard has swallowed the light around the hero
var _env: Environment
var _moonlight: DirectionalLight3D
var blackout := false                        # every light on the walls is out
var _seen_gloom := 0.0


func pos(t: Vector2i) -> Vector3:
	return Vector3(t.x * T + T * 0.5, 0, t.y * T + T * 0.5)


func tile_at(p: Vector3) -> Vector2i:
	return Vector2i(floori(p.x / T), floori(p.z / T))


func walkable(p: Vector3) -> bool:
	return tiles.has(tile_at(p))


## Is this tile under the open sky, with no wall or pier of its look? (dungeon.gd, floor 100)
func open_air(_t: Vector2i) -> bool: return false


## Does the floor end here in thin air? Then nothing hides what lies beyond, and only bodies are held back, never the camera.
func sheer(_t: Vector2i, _d: Vector2i) -> bool: return false


## The masonry and flagstones here.
func wall_at(_t: Vector2i) -> String: return theme.wall
func floor_at(_t: Vector2i) -> String: return theme.floor


## What a foot falls on here, by the sound of it: dirt, grass, stone or wood (assets/audio/step_*).
func underfoot(p: Vector3) -> String:
	var t := tile_at(p)
	for c: Array in _carpets.get(t, []):          # deep pile swallows a step
		if absf(p.z - c[0].z if c[1] else p.x - c[0].x) < 1.1: return "dirt"
	return FOOTING.get(theme.path if tiles.get(t, 0) == -1 else theme.floor, "stone")


func chunk_of(t: Vector2i) -> Vector2i:
	return Vector2i(floori(t.x / float(DungeonGen.CELL)), floori(t.y / float(DungeonGen.CELL)))


func batch(id: String, t: Vector2i, xf: Transform3D) -> void:
	if id in ["pier", "post"]: id += "_" + theme.wall
	elif id == "stump": id = "pier_%s_broken" % theme.wall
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
	_env = env
	var sun := DirectionalLight3D.new()
	sun.light_color = theme.sun
	sun.light_energy = 0.55
	sun.rotation_degrees = Vector3(-58, 38, 0)
	sun.shadow_enabled = high
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.directional_shadow_max_distance = 32.0
	sun.shadow_opacity = 0.85
	add_child(sun)
	_moonlight = sun
	if theme.storm > 0.0: add_child(Storm.new(self, theme.storm))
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
		var id: String = floor_at(t)
		var r := rng.randf()
		if tiles[t] == -1: id = theme.path
		elif r < 0.06 and theme.grates and not open_air(t) and t not in _stair_tiles: id = "floor_tile_big_grate"
		if t in _pit_tiles or id == "": continue
		batch(id, t, Transform3D(Basis.IDENTITY, pos(t)))      # unrotated: the flagstones run on from tile to tile
	var size := Vector2(hi - lo + Vector2i.ONE) * T
	_floor_slab(Rect2(Vector2(lo) * T, size).grow(4.0))
	var corners := {}
	for t: Vector2i in tiles:
		for d in DungeonGen.DIRS:
			if tiles.has(t + d): continue
			var p := pos(t) + Vector3(d.x, 0, d.y) * T * 0.5
			var yaw := 0.0 if d.x == 0 else PI / 2
			if d == Vector2i.DOWN or d == Vector2i.RIGHT: yaw += PI
			var r := rng.randf()
			var kind := "rib" if posmod(t.x + t.y, 3) == 0 else ("plain" if r < 0.6 else ("niche" if r < 0.86 else "ruin"))
			if _arches.has([t, d]): continue
			if dress.randf() < theme.ruin_walls: kind = "ruin"
			var ends := sheer(t, d)
			if not open_air(t) and not ends: _walls[[t, d]] = ["plain" if t in _stair_tiles else kind, Transform3D(Basis(Vector3.UP, yaw), p)]
			box(Vector3(T, 5, 1), Transform3D(Basis(Vector3.UP, yaw), p + Vector3.UP * 2.5), props if ends else body)
		for c in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1)]:
			corners[t + c] = true
	for c: Vector2i in corners:       # cover convex wall corners
		var n := 0
		for o in [Vector2i(0, 0), Vector2i(-1, 0), Vector2i(0, -1), Vector2i(-1, -1)]:
			if tiles.has(c + o): n += 1
			if open_air(c + o): n -= 9
			for d in DungeonGen.DIRS: if tiles.has(c + o) and not tiles.has(c + o + d) and sheer(c + o, d): n -= 9
		if n == 3:
			batch("pier", c, Transform3D(Basis.IDENTITY, Vector3(c.x * T, 0, c.y * T)))
			box(Vector3(1.4, 5, 1.4), Transform3D(Basis.IDENTITY, Vector3(c.x * T, 2.5, c.y * T)), body)


## Walkable ground: one slab, cut up around the stairwells.
func _floor_slab(r: Rect2) -> void:
	var parts: Array[Rect2] = [r]
	for pit: Rect2 in _pits.values():
		var cut: Array[Rect2] = []
		for s in parts:
			var h := s.intersection(pit)
			if not h.has_area():
				cut.append(s)
				continue
			for q: Rect2 in [Rect2(s.position, Vector2(s.size.x, h.position.y - s.position.y)), Rect2(s.position.x, h.end.y, s.size.x, s.end.y - h.end.y),
				Rect2(s.position.x, h.position.y, h.position.x - s.position.x, h.size.y), Rect2(h.end.x, h.position.y, s.end.x - h.end.x, h.size.y)]:
				if q.has_area(): cut.append(q)
		parts = cut
	for q in parts: box(Vector3(q.size.x, 2, q.size.y), Transform3D(Basis.IDENTITY, Vector3(q.get_center().x, -1.0, q.get_center().y)), body)


# --- stairs ---------------------------------------------------------------------------------
const STAIR_RUN := {"down": 8.0, "up": 0.0}      # how far a flight reaches into the room

## Reserves room for the flight `way` ("on" or "back") going `kind` ("up" or "down"), at the wall on side d of edge tile t. Call before build_tiles().
func plan_stairs(way: String, kind: String, t: Vector2i, d: Vector2i) -> void:
	var out := Vector3(d.x, 0, d.y)
	var xf := Transform3D(Basis(Vector3.UP, atan2(-d.x, -d.y)), pos(t) + out * (T * 0.5 - STAIR_RUN[kind]))
	stairs[way] = xf
	flights[way] = kind
	_ends[way] = t
	_arches[[t, d]] = true
	_stair_tiles.append_array([t, t - d])
	if kind == "down":
		_pit_tiles.append_array([t, t - d])
		var a := xf * Vector3(-1.6, 0, 0)
		var b := xf * Vector3(1.6, 0, -10.0)
		_pits[way] = Rect2(a.x, a.z, 0, 0).expand(Vector2(b.x, b.z))


## True for points on the ground a flight takes up.
func on_stairs(p: Vector3, margin := 0.0) -> bool:
	for k: String in stairs:
		var q: Vector3 = (stairs[k] as Transform3D).affine_inverse() * p
		if absf(q.x) < 2.1 + margin and q.z < 0.2 + margin and q.z > -STAIR_RUN[flights[k]] - margin: return true
	return false


## True where the ground is level floor, so nobody standing there may be below it. The open stairwell is not.
func solid_ground(p: Vector3) -> bool:
	for k: String in _pits:
		if not (k == "on" and _lid != null) and (_pits[k] as Rect2).grow(0.5).has_point(Vector2(p.x, p.z)): return false
	return walkable(p)


func _stone() -> ShaderMaterial:
	return Art.material("world", theme.tint, Color.BLACK, {"moss": theme.moss, "wet": theme.wet, "dirt": theme.dirt, "snow": theme.snow})


## A flame in this look's colour.
func _fire(size: float) -> MeshInstance3D:
	if theme.unlit: return MeshInstance3D.new()
	return Game.fx.flame(size, theme.torch, theme.cold)


## Hides the flight on until open_stairs(): its archway behind ordinary wall, and a stairwell, if it goes down, under ordinary floor.
func seal_stairs() -> void:
	_lid = StaticBody3D.new()
	add_child(_lid)
	if _pits.has("on"):
		var pit: Rect2 = _pits.on
		var c := pit.get_center()
		box(Vector3(pit.size.x, 2, pit.size.y), Transform3D(Basis.IDENTITY, Vector3(c.x, -1.0, c.y)), _lid)
		for t in _pit_tiles:
			if not pit.has_point(Vector2(pos(t).x, pos(t).z)): continue
			var m := MeshInstance3D.new()
			m.mesh = Art.mesh(floor_at(t))
			m.material_override = _stone()
			m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			m.position = pos(t)
			_lid.add_child(m)
	var edge := (stairs.on as Transform3D) * Transform3D(Basis.IDENTITY, Vector3(0, 0, -STAIR_RUN[flights.on]))
	var wall := MeshInstance3D.new()
	wall.mesh = Art.mesh("wall_%s_plain" % wall_at(_ends.on))
	wall.material_override = _stone()
	wall.transform = edge
	_lid.add_child(wall)
	box(Vector3(T, 5, 1), edge * Transform3D(Basis.IDENTITY, Vector3.UP * 2.5), _lid)


## Builds a planned flight: stone, light and collision (numbers match stairs_down / stairs_up in tools/bake_art.gd).
func open_stairs(way: String) -> void:
	var kind: String = flights[way]
	if _lid and way == "on":
		_lid.queue_free()
		_lid = null
	var xf: Transform3D = stairs[way]
	var node := Node3D.new()
	node.transform = xf
	add_child(node)
	var stone := wall_at(_ends[way])
	_stair_part(node, "stairs_%s_%s" % [kind, stone], Vector3.ZERO)
	var l := OmniLight3D.new()
	l.light_color = theme.torch.lerp(Color(1.0, 0.86, 0.7), 0.2)
	l.omni_range = 7.5
	node.add_child(l)
	if kind == "down":
		l.light_energy = 4.0
		l.position = Vector3(0, 0.5, -5.0)
		_ramp(xf, Vector3(0, -0.02, -0.35), Vector3(0, -1.9, -6.5))
		box(Vector3(3.2, 0.5, 3.6), xf * Transform3D(Basis.IDENTITY, Vector3(0, -2.15, -8.2)))
		_passage(xf * Transform3D(Basis.IDENTITY, Vector3(0, -1.9, -7.5)))
		_far_room(node, Vector3(0, -1.9, -15.1), 2.2)
		for k: float in [-1.0, 1.0]:          # braziers low enough to be seen through the arch from the room above
			_stair_part(node, "post_" + stone, Vector3(k * 0.95, -1.9, -10.5), 0.6)
			var f := _fire(0.8)
			node.add_child(f)
			f.position = Vector3(k * 0.95, -1.1, -10.5)
		var far := OmniLight3D.new()
		far.light_color = l.light_color
		far.light_energy = 4.0
		far.omni_range = 5.5
		far.position = Vector3(0, -0.4, -10.8)
		node.add_child(far)
		for k: float in [-1.0, 1.0]:
			box(Vector3(0.5, 4.5, 8.0), xf * Transform3D(Basis.IDENTITY, Vector3(k * 1.85, -1.35, -4.0)), props)
			var p := Vector3(k * 2.5, 0, 0.1)
			_stair_part(node, "post_" + stone, p)
			box(Vector3(1.0, 1.4, 1.0), xf * Transform3D(Basis.IDENTITY, p + Vector3.UP * 0.7))
			var f := _fire(1.0)
			node.add_child(f)
			f.position = p + Vector3.UP * 1.3
		if theme.unlit: for a: OmniLight3D in [l, far]: a.light_energy *= 0.3
	else:
		for k: float in [-1.0, 1.0]:          # braziers beside the arch, to be found from across the room
			var p := Vector3(k * 1.95, 0, 1.0)
			_stair_part(node, "post_" + stone, p, 0.85)
			box(Vector3(0.85, 1.2, 0.85), xf * Transform3D(Basis.IDENTITY, p + Vector3.UP * 0.6))
			var f := _fire(1.3)
			node.add_child(f)
			f.position = p + Vector3.UP * 1.1
		var glow := OmniLight3D.new()
		glow.light_color = l.light_color
		glow.light_energy = 3.0
		glow.omni_range = 7.0
		glow.position = Vector3(0, 2.0, 1.8)
		node.add_child(glow)
		l.light_energy = 3.5
		l.light_specular = 0.0          # or it glints in the joints on the far side of the wall
		l.position = Vector3(0, 2.7, -2.0)
		if theme.unlit: for a: OmniLight3D in [l, glow]: a.light_energy *= 0.25
		_mounted_torch(node, Vector3(0, 2.95, -7.6))
		var dark := StandardMaterial3D.new()
		dark.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		dark.albedo_color = theme.fog
		dark.disable_fog = true
		if theme.day:                       # bright fog would show in here
			dark.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL
			dark.albedo_color = Color(0.2, 0.195, 0.185)
			dark.roughness = 1.0
		_stair_part(node, "stairs_up_shell", Vector3.ZERO).material_override = dark
		# Part of the wall for the camera too, unlike the way down: it never looks into the stairwell from behind or above.
		for k: float in [-1.0, 1.0]:
			box(Vector3(0.85, 5, 1), xf * Transform3D(Basis.IDENTITY, Vector3(k * 1.575, 2.5, 0)), body)
			box(Vector3(0.5, 5, 7.6), xf * Transform3D(Basis.IDENTITY, Vector3(k * 1.95, 2.5, -4.2)), body)
		box(Vector3(2.3, 2.05, 1), xf * Transform3D(Basis.IDENTITY, Vector3(0, 3.975, 0)), body)
		box(Vector3(4.4, 0.5, 7.6), xf * Transform3D(Basis.IDENTITY, Vector3(0, 4.85, -4.2)), body)
		box(Vector3(4.4, 5, 0.5), xf * Transform3D(Basis.IDENTITY, Vector3(0, 2.5, -7.95)), body)
		_ramp(xf, Vector3(0, -0.02, -0.45), Vector3(0, 2.5, -5.4))
		box(Vector3(3.4, 0.5, 2.5), xf * Transform3D(Basis.IDENTITY, Vector3(0, 2.25, -6.6)))


## Collision of an archway whose sill is at the origin: jambs, lintel, and a stop just inside the room beyond.
## All on the props layer, since the camera may look through the arch from behind.
func _passage(xf: Transform3D) -> void:
	for k: float in [-1.0, 1.0]: box(Vector3(1.2, 12.0, 2.0), xf * Transform3D(Basis.IDENTITY, Vector3(k * 1.75, 6.0, -0.9)), props)
	box(Vector3(4.2, 9.6, 1.1), xf * Transform3D(Basis.IDENTITY, Vector3(0, 7.15, -0.55)), props)
	box(Vector3(4.2, 12.0, 0.6), xf * Transform3D(Basis.IDENTITY, Vector3(0, 6.0, -2.05)), props)


## Furnishes the room seen through an archway. p = foot of its back wall, w = how far from the middle things may stand.
func _far_room(node: Node3D, p: Vector3, w: float) -> void:
	for k: float in [-1.0, 1.0]: _mounted_torch(node, p + Vector3(k * w * 0.45, 1.5, 0.1))
	for a: Array in [["barrel_large", Vector3(-w, 0, 0.9), 0.4], ["crates_stacked", Vector3(w, 0, 1.0), -0.3]]:
		var m := MeshInstance3D.new()
		m.mesh = Art.mesh(a[0])
		m.material_override = Art.material("prop", theme.tint)
		m.transform = Transform3D(Basis(Vector3.UP, a[2]) * 0.7, p + a[1])
		node.add_child(m)
	var l := OmniLight3D.new()
	l.light_color = theme.torch.lerp(Color(1.0, 0.86, 0.7), 0.55 if theme.torch.r < 0.9 else 0.2)
	l.light_energy = 4.0
	l.omni_range = 7.0
	l.position = p + Vector3(0, 2.0, 1.8)
	node.add_child(l)


func _mounted_torch(node: Node3D, p: Vector3) -> void:
	var m := MeshInstance3D.new()
	m.mesh = Art.mesh(theme.sconce)
	m.material_override = Art.material("prop", theme.tint)
	m.position = p
	node.add_child(m)
	if theme.flame <= 0.0: return
	var f := _fire(theme.flame * 0.9)
	node.add_child(f)
	f.position = p + Vector3(0, 0.55, 0.42)


func _stair_part(to: Node3D, id: String, p: Vector3, size := 1.0) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = Art.mesh(id)
	m.material_override = _stone()
	m.position = p
	m.scale = Vector3.ONE * size
	to.add_child(m)
	return m


## Smooth slope under the steps, from a (near) to b (far along -Z).
func _ramp(xf: Transform3D, a: Vector3, b: Vector3) -> void:
	var tilt := Basis(Vector3.RIGHT, atan2(b.y - a.y, a.z - b.z))
	box(Vector3(3.2, 0.5, a.distance_to(b) + 0.1), xf * Transform3D(tilt, (a + b) * 0.5 - tilt.y * 0.25))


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
			var stone := id.begins_with("floor") or id.begins_with("wall") or id.begins_with("pier") or id.begins_with("post") or id.begins_with("top_")
			mi.material_override = _stone() if stone else Art.material("prop", theme.tint)
			if id.begins_with("floor") or id.begins_with("bits") or id.begins_with("carpet"): mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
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
	batch(theme.sconce, t, Transform3D(Basis(Vector3.UP, yaw), p))
	var tip := p + Vector3(-d.x, 0, -d.y) * 0.42 + Vector3.UP * 0.55
	if theme.flame > 0.0:
		var f := _fire(theme.flame)
		if theme.storm > 0.0: f.visibility_range_end = 38.0       # over walls this low one would see them all across the floor
		add_child(f)
		f.position = tip
	torches.append(tip)
	if light:
		var l := OmniLight3D.new()
		l.light_color = theme.torch.lerp(Color(1.0, 0.86, 0.7), 0.55 if theme.torch.r < 0.9 else 0.2)     # vivid flame, believable light
		l.light_energy = 6.0
		l.omni_range = 15.0
		l.omni_attenuation = 1.2
		l.position = tip + Vector3(-d.x, 0.3, -d.y) * 0.8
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
			Game.fx.burst(b.pos + Vector3.UP * 0.7, theme.debris, 18, 7.0, 1.8, 0.6, Vector3.UP, 80.0, 16.0)
			on_break(b.pos)


func on_break(_p: Vector3) -> void:
	pass


func _process(dt: float) -> void:
	if is_instance_valid(Game.player): _hero_light.position = Game.player.get_global_transform_interpolated().origin + Vector3(0, 3.4, 0.6)
	if _env and gloom != _seen_gloom:
		_seen_gloom = gloom
		_env.ambient_light_energy = (0.7 if Game.setting("quality") > 0 else 1.0) * (1.0 - (0.85 if blackout else 0.6) * gloom)
		_hero_light.light_energy = 1.7 * (1.0 - 0.6 * gloom)
	_cull_t -= dt
	if _cull_t > 0.0 or not is_instance_valid(Game.player): return
	_cull_t = 0.25
	var p := Game.player.global_position
	for c: Vector2i in _chunks:
		var o := (Vector2(c) + Vector2(0.5, 0.5)) * DungeonGen.CELL * T
		_chunks[c].visible = o.distance_to(Vector2(p.x, p.z)) < 82.0
	var flick := Time.get_ticks_msec() * 0.001
	for l in _mark_lights: l.visible = l.global_position.distance_to(p) < 30.0 and not blackout
	for l in _torch_lights:
		l.visible = l.global_position.distance_to(p) < 34.0 and not blackout
		l.light_energy = 6.0 + sin(flick * 9.0 + l.position.x) * 0.5

class_name Cave
extends World
## Where the wolves have the girl cornered. A tunnel in from the south, then one great chamber with something glowing in the rock at its back.

const EMBER := Vector3(18, 1.75, 5.2)          ## asleep in its rock
const GIRL := Vector3(18, 0, 11.5)
const MIDDLE := Vector3(18, 0, 20)
const DEN := Vector3(4.5, 0, 11)             ## where the great wolf waits
const FAINT := 6.0                            ## how far its light reaches asleep, and awake
const FULL := 30.0
const THRESHOLD := 34.0                       ## the tunnel opens into the chamber here (z)

var spawn := Vector3(18, 0, 57)
var ember: Node3D
var glow := 0.0                               ## 0 to 1: how far the ember has woken
var flare := 0.0                              ## jumps to 1 when it gets brighter, and dies away
var _coal: ShaderMaterial
var _light := OmniLight3D.new()
var _fill := OmniLight3D.new()


func build() -> void:
	theme = Looks.make({"fog": Color(0.018, 0.017, 0.024), "ambient": Color(0.52, 0.55, 0.66), "sun": Color(0.5, 0.58, 0.78), "torch": Color(1.0, 0.45, 0.14), "tint": Color(0.92, 0.94, 1.0),
		"wall": "rock", "floor": "floor_dirt", "path": "floor_dirt", "grates": false, "moss": Color(0.12, 0.17, 0.13, 0.5), "wet": 0.5})
	rng.seed = 311
	setup_environment()
	_env.fog_depth_end = 58.0
	for x in 9:
		for y in 8:
			if Vector2i(x, y) in [Vector2i(0, 0), Vector2i(8, 0), Vector2i(0, 7), Vector2i(8, 7), Vector2i(1, 7), Vector2i(7, 7)]: continue
			tiles[Vector2i(x, y)] = 0
	for y in range(8, 16):
		for x in [3, 4, 5]: tiles[Vector2i(x, y)] = 0
	tiles.erase(Vector2i(3, 12))
	tiles.erase(Vector2i(5, 9))
	build_tiles()
	for e: Array in [["stalagmite", 5, 27, 1.3], ["stalagmite", 31, 9, 1.5], ["stalagmite", 30.5, 25, 1.1], ["stalagmite", 8.5, 5.5, 1.0], ["stalagmite", 13.6, 48, 0.8], ["stalagmite", 22.7, 41, 0.9],
			["boulder_a", 12.4, 5.6, 1.5], ["boulder_b", 24.2, 6.0, 1.6], ["boulder_a", 30, 17, 1.2], ["boulder_b", 4.2, 19, 1.3], ["boulder_b", 13.4, 37, 0.8], ["boulder_a", 22.4, 53, 0.9]]:
		var p := Vector3(e[1], 0, e[2])
		batch(e[0], tile_at(p), Transform3D(Basis(Vector3.UP, e[1] * 1.3) * (e[3] as float), p))
		box(Vector3(1.5, 2.4, 1.5) * e[3], Transform3D(Basis.IDENTITY, p + Vector3.UP * e[3]))
	for i in 34:
		var t: Vector2i = tiles.keys()[rng.randi() % tiles.size()]
		var p := pos(t) + Vector3(rng.randf_range(-1.8, 1.8), 0, rng.randf_range(-1.8, 1.8))
		if p.distance_to(MIDDLE) > 9.0: batch("mushrooms" if i % 3 else "toadstools", t, Transform3D(Basis(Vector3.UP, rng.randf() * TAU) * rng.randf_range(1.0, 1.9) * (1.0 if i % 3 else 0.42), p))
	# The rock that holds the ember
	for e: Array in [["crag_a", 0.0, -1.9, 0.62, 0.3], ["crag_b", -2.1, -0.9, 0.42, 1.2], ["crag_b", 2.2, -1.0, 0.46, 2.8], ["boulder_a", -0.6, 0.1, 0.75, 0.4], ["boulder_b", 0.9, 0.3, 0.6, 1.9]]:
		var p := Vector3(EMBER.x + e[1], -0.1, EMBER.z + e[2])
		batch(e[0], tile_at(p), Transform3D(Basis(Vector3.UP, e[4]) * (e[3] as float), p))
	box(Vector3(6.4, 4, 3.6), Transform3D(Basis.IDENTITY, Vector3(EMBER.x, 2, EMBER.z - 1.2)))
	ember = Node3D.new()
	add_child(ember)
	ember.position = EMBER
	var stone := MeshInstance3D.new()
	stone.mesh = Art.mesh("the_ember")
	_coal = ShaderMaterial.new()
	_coal.shader = load("res://shaders/ember.gdshader")
	stone.material_override = _coal
	stone.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ember.add_child(stone)
	_light.light_color = Color(1.0, 0.46, 0.16)
	ember.add_child(_light)
	_fill.light_color = Color(1.0, 0.5, 0.22)          # what it throws across the whole chamber
	_fill.omni_attenuation = 0.7
	_fill.light_specular = 0.2
	_fill.position = Vector3(18, 7, 12)
	add_child(_fill)
	# Daylight behind the hero
	var day := OmniLight3D.new()
	day.light_color = Color(1.0, 0.85, 0.65)
	day.light_energy = 5.0
	day.omni_range = 16.0
	day.position = Vector3(18, 4, 62)
	add_child(day)
	flush()
	_beat(0.0)
	Sfx.music("")


func _beat(dt: float) -> void:
	if ember == null: return
	var t := Time.get_ticks_msec() * 0.001
	var pulse := 0.9 + 0.1 * sin(t * lerpf(1.6, 5.0, glow))
	flare = move_toward(flare, 0.0, dt * 1.4)
	_coal.set_shader_parameter("life", minf(glow + flare * 0.5, 1.4))
	_light.light_energy = lerpf(2.6, 6.5, glow) * pulse + flare * 3.0
	_light.omni_range = lerpf(FAINT, FULL, glow) + flare * 2.0       # its reach grows evenly with it
	_fill.omni_range = lerpf(FAINT, FULL, glow) + 6.0
	_fill.light_energy = glow * 1.9 * pulse + flare * 0.35
	_fill.visible = glow > 0.02
	ember.rotation.y += dt * lerpf(0.2, 1.6, glow)


func _process(dt: float) -> void:
	super(dt)
	_beat(dt)

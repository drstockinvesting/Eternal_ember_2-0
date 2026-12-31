class_name Storm
extends Node3D
## Rain, wind and lightning over a floor without a roof. All of it is for show: the lightning that hurts is a room hazard (room_hazard.gd).

const FADE := 0.55           ## how long a flash takes to die down; it comes on softly and never twice in quick succession

var world: World
var force := 1.0
var _next := 4.0
var _flash := 0.0
var _thunder := -1.0
var _rain: CPUParticles3D


func _init(w: World, how_hard: float) -> void:
	world = w
	force = how_hard


func _ready() -> void:
	_rain = CPUParticles3D.new()
	_rain.amount = int((150 if Game.setting("quality") > 0 else 60) * minf(force, 1.4))
	_rain.lifetime = 0.75
	_rain.preprocess = 0.75
	_rain.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_rain.emission_box_extents = Vector3(13, 0.5, 13)
	_rain.direction = Vector3(0.28, -1, 0.1)
	_rain.spread = 2.0
	_rain.gravity = Vector3.ZERO
	_rain.initial_velocity_min = 15.0
	_rain.initial_velocity_max = 19.0
	_rain.particle_flag_align_y = true
	var q := QuadMesh.new()
	q.size = Vector2(0.018, 0.62)
	_rain.mesh = q
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y
	m.albedo_color = Color(0.68, 0.78, 0.92, 0.26)
	m.disable_fog = true
	_rain.material_override = m
	_rain.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_rain.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(_rain)
	Sfx.ambience("wind", -15.0)


func _process(dt: float) -> void:
	if is_instance_valid(Game.player): _rain.global_position = Game.player.global_position + Vector3(-2.0, 11.0, -1.0)
	_next -= dt
	if _next <= 0.0:
		_next = randf_range(7.0, 15.0) / force
		_flash = 1.0
		_thunder = randf_range(0.5, 2.2)
	if _thunder > 0.0:
		_thunder -= dt
		if _thunder <= 0.0: Sfx.play("thunder%d" % randi_range(1, 3), -11.0, 0.1)
	if _flash <= 0.0: return
	_flash = maxf(_flash - dt / FADE, 0.0)
	var k := _flash * minf((1.0 - _flash) * 8.0, 1.0)
	world._moonlight.light_energy = 0.55 + 1.3 * k
	var c: Color = (world.theme.fog as Color).lerp(Color(0.5, 0.58, 0.74), 0.6 * k)
	world._env.background_color = c
	world._env.fog_light_color = c

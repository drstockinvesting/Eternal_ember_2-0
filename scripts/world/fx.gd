class_name Fx
extends Node3D
## Pooled combat VFX. Everything here is fire-and-forget.

const POOL := 18
var _bursts: Array[CPUParticles3D] = []
var _bi := 0
var _discs: Array = []      # {node, mat, t, dur, mode, follow}
var _free_discs: Array[MeshInstance3D] = []
var _orbs: Array = []
var _disc_shader: Shader = load("res://shaders/disc.gdshader")
var _flame_shader: Shader = load("res://shaders/flame.gdshader")
var _quad := QuadMesh.new()
var _soft: GradientTexture2D
var _spark_mats := {}
var _lights: Array[OmniLight3D] = []
var _li := 0


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_quad.size = Vector2(2, 2)
	_quad.orientation = PlaneMesh.FACE_Y
	_soft = GradientTexture2D.new()
	_soft.width = 32
	_soft.height = 32
	_soft.fill = GradientTexture2D.FILL_RADIAL
	_soft.fill_from = Vector2(0.5, 0.5)
	_soft.fill_to = Vector2(0.5, 0.0)
	var g := Gradient.new()
	g.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0.55), Color(1, 1, 1, 0)])
	g.offsets = PackedFloat32Array([0.0, 0.35, 1.0])
	_soft.gradient = g
	var fade := Curve.new()
	fade.add_point(Vector2(0, 1))
	fade.add_point(Vector2(1, 0))
	for i in POOL:
		var p := CPUParticles3D.new()
		p.emitting = false
		p.one_shot = true
		p.explosiveness = 1.0
		p.scale_amount_curve = fade
		p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var q := QuadMesh.new()
		q.size = Vector2(0.16, 0.16)
		p.mesh = q
		add_child(p)
		_bursts.append(p)
	for i in 3:
		var l := OmniLight3D.new()
		l.light_energy = 0.0
		l.omni_range = 7.0
		l.visible = false
		add_child(l)
		_lights.append(l)


func glow_mat(c: Color) -> StandardMaterial3D:
	if not _spark_mats.has(c):
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		m.billboard_keep_scale = true
		m.albedo_texture = _soft
		m.albedo_color = c
		m.disable_fog = true
		_spark_mats[c] = m
	return _spark_mats[c]


func burst(pos: Vector3, c: Color, n := 12, speed := 6.0, size := 1.0, life := 0.4, dir := Vector3.UP, spread := 180.0, grav := 9.0) -> void:
	var p := _bursts[_bi]
	_bi = (_bi + 1) % POOL
	if Game.setting("quality") == 0:
		n = maxi(3, n / 2)
	p.amount = n
	p.lifetime = life
	p.direction = dir
	p.spread = spread
	p.initial_velocity_min = speed * 0.35
	p.initial_velocity_max = speed
	p.gravity = Vector3(0, -grav, 0)
	p.scale_amount_min = size * 0.6
	p.scale_amount_max = size * 1.5
	p.material_override = glow_mat(c)
	p.global_position = pos
	p.restart()


func light(pos: Vector3, c: Color, energy := 3.0) -> void:
	var l := _lights[_li]
	_li = (_li + 1) % _lights.size()
	l.global_position = pos
	l.light_color = c
	l.light_energy = energy
	l.visible = true


func hit(pos: Vector3, c: Color, heavy: bool) -> void:
	burst(pos, c, 18 if heavy else 9, 11.0 if heavy else 7.0, 1.3 if heavy else 0.9, 0.32)
	burst(pos, Color(1, 0.95, 0.85), 2, 0.1, 9.0 if heavy else 5.0, 0.09, Vector3.UP, 180.0, 0.0)


func _disc(pos: Vector3, radius: float, c: Color, dur: float, mode: int) -> Dictionary:
	var m: MeshInstance3D
	if _free_discs.is_empty():
		m = MeshInstance3D.new()
		m.mesh = _quad
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var sm := ShaderMaterial.new()
		sm.shader = _disc_shader
		m.material_override = sm
		add_child(m)
	else:
		m = _free_discs.pop_back()
	m.visible = true
	m.rotation = Vector3.ZERO
	m.global_position = pos + Vector3(0, 0.1 + 0.01 * (_discs.size() % 6), 0)
	m.scale = Vector3(radius, 1, radius)
	var mat: ShaderMaterial = m.material_override
	mat.set_shader_parameter("color", c)
	mat.set_shader_parameter("mode", mode)
	mat.set_shader_parameter("alpha", 1.0)
	mat.set_shader_parameter("progress", 0.0)
	mat.set_shader_parameter("arc_cos", -1.0)
	var d := {"node": m, "mat": mat, "t": 0.0, "dur": dur, "mode": mode, "foe": null, "cancel": false}
	_discs.append(d)
	return d


## Telegraph synced to enemy time, so "Ember Time" slows it too. foe != null cancels when it is interrupted.
func telegraph(pos: Vector3, radius: float, dur: float, c := Color(1.0, 0.2, 0.08), yaw := 0.0, arc := 360.0) -> Dictionary:
	var d := _disc(pos, radius, c, dur, 0)
	if arc < 350.0:
		d.mat.set_shader_parameter("arc_cos", cos(deg_to_rad(arc * 0.5)))
	d.node.rotation.y = yaw
	return d


## A telegraphed strip of floor, `length` metres from `from` along `yaw`.
func lane(from: Vector3, yaw: float, length: float, width: float, dur: float, c := Color(1.0, 0.2, 0.08)) -> Dictionary:
	var fwd := Vector3(sin(yaw), 0, cos(yaw))
	var d := _disc(from + fwd * length * 0.5, 1.0, c, dur, 3)
	d.node.scale = Vector3(width * 0.5, 1, length * 0.5)
	d.node.rotation.y = yaw
	d.mat.set_shader_parameter("size", Vector2(width * 0.5, length * 0.5))
	return d


func ring(pos: Vector3, radius: float, c: Color, dur := 0.35) -> void:
	_disc(pos, radius, c, dur, 1)


func rune(pos: Vector3, radius: float, c: Color, dur := 1.0) -> Dictionary:
	return _disc(pos, radius, c, dur, 2)


func explosion(pos: Vector3, radius: float, c := Color(1.0, 0.45, 0.12)) -> void:
	ring(pos, radius, c, 0.4)
	burst(pos + Vector3.UP * 0.6, c, 26, radius * 3.2, 2.6, 0.5, Vector3.UP, 85.0, 6.0)
	burst(pos + Vector3.UP * 0.6, Color(1, 0.85, 0.5), 3, 0.2, 18.0 + radius * 2.0, 0.14, Vector3.UP, 180.0, 0.0)
	light(pos + Vector3.UP * 1.2, c, 5.0)


## Purely visual embers that fly into the player on a kill.
func orbs(pos: Vector3, n: int, c := Color(1.0, 0.55, 0.15)) -> void:
	for i in mini(n, 5):
		if _orbs.size() > 28:
			return
		var m := MeshInstance3D.new()
		var q := QuadMesh.new()
		q.size = Vector2(0.34, 0.34)
		m.mesh = q
		m.material_override = glow_mat(c)
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(m)
		m.global_position = pos + Vector3.UP
		_orbs.append({"n": m, "v": Vector3(randf_range(-4, 4), randf_range(4, 8), randf_range(-4, 4)), "t": -randf() * 0.15})


## cold: 0 = ordinary fire with a hint of c, 1 = burns in c alone.
func flame(size: float, c: Color, cold := 0.0) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(1, 1)
	q.center_offset = Vector3(0, 0.5, 0)
	m.mesh = q
	var sm := ShaderMaterial.new()
	sm.shader = _flame_shader
	sm.set_shader_parameter("color", c)
	sm.set_shader_parameter("cold", cold)
	m.material_override = sm
	m.scale = Vector3(size * 0.7, size, size)
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return m


func clear() -> void:
	for d: Dictionary in _discs:
		d.node.visible = false
		_free_discs.append(d.node)
	_discs.clear()
	for o: Dictionary in _orbs:
		o.n.queue_free()
	_orbs.clear()


func _process(dt: float) -> void:
	for l in _lights:
		if l.visible:
			l.light_energy -= dt * 14.0
			if l.light_energy <= 0.0:
				l.visible = false
	for i in range(_discs.size() - 1, -1, -1):
		var d: Dictionary = _discs[i]
		d.t += dt * (Game.foe_time if d.mode in [0, 3] else 1.0)
		var k: float = clampf(d.t / d.dur, 0.0, 1.0)
		match d.mode:
			0, 3: d.mat.set_shader_parameter("progress", k)
			1:
				d.mat.set_shader_parameter("progress", 1.0 - pow(1.0 - k, 3.0))
				d.mat.set_shader_parameter("alpha", 1.0 - k * k)
			2: d.mat.set_shader_parameter("alpha", minf(1.0, (1.0 - k) * 4.0) * minf(1.0, k * 6.0))
		if k >= 1.0 or d.cancel:
			d.node.visible = false
			_free_discs.append(d.node)
			_discs.remove_at(i)
	if is_instance_valid(Game.player):
		var goal := Game.player.global_position + Vector3.UP
		for i in range(_orbs.size() - 1, -1, -1):
			var o: Dictionary = _orbs[i]
			o.t += dt
			if o.t > 0.3:
				var to: Vector3 = goal - o.n.global_position
				o.v = o.v.lerp(to.normalized() * 22.0, minf(1.0, dt * 9.0))
				if to.length() < 0.8 or o.t > 2.0:
					o.n.queue_free()
					_orbs.remove_at(i)
					Sfx.play("embers", -8.0)
					continue
			else:
				o.v.y -= 16.0 * dt
			o.n.global_position += o.v * dt

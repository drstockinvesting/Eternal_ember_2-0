class_name Projectile
extends Node3D
## Distance-checked projectile (no physics bodies - cheap for bullet-heavy fights).

var vel := Vector3.ZERO
var o := {}
var life := 3.0
var _hit := {}
var _mesh: MeshInstance3D
var _emit := 0.0


static func spawn(parent: Node, pos: Vector3, v: Vector3, opts: Dictionary) -> Projectile:
	var p := Projectile.new()
	p.vel = v
	p.o = opts
	p.life = opts.get("life", 3.0)
	parent.add_child(p)
	p.global_position = pos
	p.reset_physics_interpolation()
	return p


func _ready() -> void:
	add_to_group("projectile")
	var kind: String = o.get("kind", "bolt")
	_mesh = MeshInstance3D.new()
	_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var c: Color = o.get("color", Color(1.0, 0.5, 0.15))
	if kind == "arrow":
		var a: Node3D = load("res://assets/weapons/arrow.gltf").instantiate()
		a.scale = Vector3.ONE * 1.6
		a.rotation.x = PI / 2.0
		add_child(a)
	elif kind == "wave":
		_mesh.mesh = _crescent()
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		m.vertex_color_use_as_albedo = true
		_mesh.material_override = m
	else:
		var q := QuadMesh.new()
		q.size = Vector2.ONE * (3.4 if kind == "meteor" else 0.95)
		_mesh.mesh = q
		_mesh.material_override = Game.fx.glow_mat(c)
	add_child(_mesh)
	if Vector2(vel.x, vel.z).length() > 0.1:
		rotation.y = atan2(vel.x, vel.z)


static var _cres: ArrayMesh
static func _crescent() -> ArrayMesh:
	if _cres: return _cres
	var im := ImmediateMesh.new()
	im.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for i in 21:
		var a := lerpf(-1.25, 1.25, i / 20.0)
		var th := cos(a * 1.2) * 0.8 + 0.05
		im.surface_set_color(Color(1.0, 0.35, 0.08, 0.0))
		im.surface_add_vertex(Vector3(sin(a) * 1.8, 0, cos(a) * 1.4 - th - 0.8))
		im.surface_set_color(Color(1.0, 0.75, 0.35, 1.0))
		im.surface_add_vertex(Vector3(sin(a) * 1.8, 0, cos(a) * 1.4 - 0.8))
	im.surface_end()
	_cres = ArrayMesh.new()
	_cres.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLE_STRIP, im.surface_get_arrays(0))
	return _cres


func _physics_process(dt: float) -> void:
	var friendly: bool = o.get("friendly", false)
	if not friendly: dt *= Game.foe_time
	life -= dt
	global_position += vel * dt
	_emit -= dt
	if _emit <= 0.0:
		_emit = 0.05
		Game.fx.burst(global_position, o.get("color", Color(1.0, 0.4, 0.1)), 1, 0.6, 1.6, 0.3, Vector3.UP, 180.0, 0.0)
	if life <= 0.0:
		if o.get("kind") == "meteor":
			Game.fx.explosion(global_position, o.radius)
			Game.camera.shake(0.9)
			Sfx.play("explode", 2.0, 0.05, 0.8)
			Game.player.area(global_position, o.radius, o.mult, {"id": "meteor", "skill": true, "pz": 120.0, "kbf": 8.0, "up": 8.0, "heavy": true, "burn": true})
		queue_free()
		return
	if o.get("ghost", false):
		return
	if Game.main and not Game.main.walkable(global_position):
		Game.fx.burst(global_position, o.get("color", Color(1.0, 0.5, 0.2)), 8, 4.0)
		queue_free()
		return
	var r: float = o.get("radius", 0.55)
	if friendly:
		for f: Foe in Game.foes.duplicate():
			if _hit.has(f): continue
			var d := f.global_position - global_position
			d.y = 0.0
			if d.length() - f.radius < r:
				_hit[f] = true
				Game.player.deal(f, o.mult, {"id": o.get("kind", "bolt"), "skill": true, "pz": 24.0, "kb": vel.normalized() * 4.0, "heavy": true})
				if o.get("kind") == "bolt":
					queue_free()
					return
	else:
		var p := Game.player
		var d := p.global_position + Vector3.UP - global_position
		if Vector2(d.x, d.z).length() < r + 0.35 and absf(d.y) < 1.4:
			var res := p.take_hit(o.dmg, global_position - vel.normalized(), {"level": o.get("level", 1), "red": false})
			if res == "parried":
				# Perfect-guarded shots go straight back to sender.
				o.friendly = true
				o.mult = 1.8
				var tgt: Foe = o.get("foe") if is_instance_valid(o.get("foe")) else null
				vel = ((tgt.global_position + Vector3.UP - global_position).normalized() if tgt else -vel.normalized()) * vel.length() * 1.8
				life = 2.0
			elif res != "dodged":
				queue_free()

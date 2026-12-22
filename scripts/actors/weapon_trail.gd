class_name WeaponTrail
extends MeshInstance3D
## Additive ribbon sampled from the weapon blade while an attack is active.

const LIFE := 0.13
var source: Node3D
var length := 1.4
var color := Color(1.0, 0.75, 0.45)
var active := false
var _pts: Array = []   # [base, tip, age]
var _im := ImmediateMesh.new()
static var _mat: StandardMaterial3D


func _ready() -> void:
	top_level = true
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	mesh = _im
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if _mat == null:
		_mat = StandardMaterial3D.new()
		_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		_mat.vertex_color_use_as_albedo = true
		_mat.disable_fog = true
	global_transform = Transform3D.IDENTITY


func _process(dt: float) -> void:
	for p: Array in _pts:
		p[2] += dt
	while not _pts.is_empty() and _pts[0][2] > LIFE:
		_pts.pop_front()
	if active and is_instance_valid(source):
		var g := source.global_transform
		_pts.append([g * Vector3(0, length * 0.35, 0), g * Vector3(0, length, 0), 0.0])
	_im.clear_surfaces()
	if _pts.size() < 2:
		return
	_im.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP, _mat)
	for p: Array in _pts:
		var a: float = 1.0 - p[2] / LIFE
		_im.surface_set_color(Color(color, 0.0))
		_im.surface_add_vertex(p[0])
		_im.surface_set_color(Color(color, a * a * 0.85))
		_im.surface_add_vertex(p[1])
	_im.surface_end()

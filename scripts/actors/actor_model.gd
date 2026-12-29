class_name ActorModel
extends Node3D
## Visual body for heroes and foes: a baked rig + single skinned mesh (tools/bake_art.gd).
## Every character shares one rig, so one AnimationLibrary drives all.

const LOOPS: Array[String] = ["Idle", "Idle_Combat", "Idle_B", "Running_A", "Running_B", "Running_C", "Running_Strafe_Left", "Running_Strafe_Right",
	"Walking_A", "Walking_Backwards", "Walking_D_Skeletons", "Blocking", "Jump_Idle", "2H_Melee_Idle", "2H_Melee_Attack_Spinning", "Spellcasting", "Unarmed_Idle"]

const BEASTS: Array[String] = ["Wolf", "Rat"]        ## four-legged models, with clips of their own (tools/bake_story.gd)

static var _lib: AnimationLibrary
static var _beast_lib: AnimationLibrary
static var _eye_mat: StandardMaterial3D
static var _none_mat: StandardMaterial3D
static var _flash_mats := {}

var anim: AnimationPlayer
var skeleton: Skeleton3D
var body: MeshInstance3D          # surfaces: body, then helmet / cape / glow where the model has them
var rim := Color(0.16, 0.18, 0.24)
var dye := Color(1, 1, 1, 0)       ## set before setup: colour of cloth and leather, a = how much it covers their own
var hand_r: BoneAttachment3D
var hand_l: BoneAttachment3D
var trail: WeaponTrail
var _root: Node3D
var _flash_t := 0.0


static func library() -> AnimationLibrary:
	if _lib == null:
		_lib = load("res://assets/baked/animations.res")
		for n in LOOPS:
			_lib.get_animation(n).loop_mode = Animation.LOOP_LINEAR
	return _lib


static func beast_library() -> AnimationLibrary:
	if _beast_lib == null: _beast_lib = load("res://assets/baked/animations_beast.res")
	return _beast_lib


func setup(model: String, tint := Color.WHITE) -> ActorModel:
	if _root:
		_root.free()
	_root = load("res://assets/baked/%s.scn" % model).instantiate()
	add_child(_root)
	skeleton = _root.find_children("*", "Skeleton3D", true, false)[0]
	body = skeleton.get_node("Body")
	anim = AnimationPlayer.new()
	_root.add_child(anim)
	anim.root_node = NodePath("..")
	anim.add_animation_library("", beast_library() if model in BEASTS else library())
	anim.playback_default_blend_time = 0.12
	hand_r = _hand("handslot.r")
	hand_l = _hand("handslot.l")
	set_tint(tint)
	return self


func _hand(bone: String) -> BoneAttachment3D:
	var b := BoneAttachment3D.new()
	skeleton.add_child(b)
	b.bone_name = bone
	return b


## part: "" for everything, or "helmet" / "cape" (absent on some models, then ignored).
func set_tint(c: Color, part := "") -> void:
	var mesh := body.mesh as ArrayMesh
	for s in mesh.get_surface_count():
		var n := mesh.surface_get_name(s)
		if n == "glow":
			body.set_surface_override_material(s, _eyes())
		elif part == "" or part == n:
			body.set_surface_override_material(s, Art.material("actor", c, Color.BLACK, {"rim": rim, "dye": dye} if dye.a > 0.0 else {"rim": rim}))


## Takes off a part the model comes with ("helmet", "cape").
func strip(part: String) -> void:
	var mesh := body.mesh as ArrayMesh
	for s in mesh.get_surface_count():
		if mesh.surface_get_name(s) == part: body.set_surface_override_material(s, _none())


static func _none() -> Material:
	if _none_mat == null:
		_none_mat = StandardMaterial3D.new()
		_none_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		_none_mat.albedo_color = Color(0, 0, 0, 0)
	return _none_mat


static var _haired := {}        ## [model's mesh, colour] -> the same with hair of that colour

## Hair of this colour. On the figures it is a mix of leather and metal, made to be seen under a hat, which a dye would catch in patches.
func hair(c: Color) -> void:
	var from := body.mesh as ArrayMesh
	if from.has_meta("hair"): return
	var key := [from, c]
	if not _haired.has(key):
		var to := ArrayMesh.new()
		for s in from.get_surface_count():
			var a := from.surface_get_arrays(s)
			var col: PackedColorArray = a[Mesh.ARRAY_COLOR]
			var bones: PackedInt32Array = a[Mesh.ARRAY_BONES]
			var per := bones.size() / col.size()
			for i in col.size():
				if from.surface_get_name(s) != "body" or not int(col[i].a * 16.0) in [5, 6]: continue
				var b := body.skin.get_bind_bone(bones[i * per])
				if (body.skin.get_bind_name(bones[i * per]) if b < 0 else skeleton.get_bone_name(b)) != "head": continue
				var lit := c * lerpf(0.7, 1.5, clampf(col[i].get_luminance() * 5.0, 0.0, 1.0))
				col[i] = Color(lit.r, lit.g, lit.b, 13.5 / 16.0)       # bark: its long grain passes for strands
			a[Mesh.ARRAY_COLOR] = col
			to.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, from.surface_get_format(s) & (Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS | Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES))
			to.surface_set_name(s, from.surface_get_name(s))
		to.set_meta("hair", true)
		_haired[key] = to
	var worn: Array[Material] = []
	for s in from.get_surface_count(): worn.append(body.get_surface_override_material(s))
	body.mesh = _haired[key]
	for s in worn.size(): body.set_surface_override_material(s, worn[s])


## Hangs a baked piece on a bone. It is modelled in place on a standing figure.
func wear(bone: String, piece: String, tint := Color.WHITE) -> void:
	var b := _hand(bone)
	var n := Art.node(piece, "prop", tint)
	n.transform = skeleton.get_bone_global_rest(skeleton.find_bone(bone)).affine_inverse()
	b.add_child(n)


static func _eyes() -> Material:
	if _eye_mat == null:
		_eye_mat = StandardMaterial3D.new()
		_eye_mat.albedo_color = Color.BLACK
		_eye_mat.emission_enabled = true
		_eye_mat.emission = Color(1.0, 0.2, 0.02)
		_eye_mat.emission_energy_multiplier = 1.8
	return _eye_mat


func equip(weapon: String, left := false, tint := Color.WHITE, glow := Color.BLACK) -> Node3D:
	var hand := hand_l if left else hand_r
	for c in hand.get_children():
		if not c is WeaponTrail:
			c.free()
	if weapon == "":
		return null
	var w := Art.node(weapon, "prop", tint, glow * 0.35)
	hand.add_child(w)
	return w


func add_trail(length: float, color: Color) -> void:
	if trail == null:
		trail = WeaponTrail.new()
		add_child(trail)
	trail.source = hand_r
	trail.length = length
	trail.color = color


func play(clip: String, speed := 1.0, blend := 0.12, from := 0.0) -> void:
	anim.play(clip, blend, speed, false)
	anim.seek(anim.current_animation_length if speed < 0.0 and from <= 0.0 else from, false)


## Loop-style clip: only restarts when it changes.
func loop(clip: String, speed := 1.0, blend := 0.15) -> void:
	if anim.current_animation != clip:
		anim.play(clip, blend, speed)
	else:
		anim.speed_scale = anim.speed_scale
		anim.play(clip, blend, speed)


func flash(c: Color, time := 0.09) -> void:
	if not _flash_mats.has(c):
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.albedo_color = c
		_flash_mats[c] = m
	body.material_overlay = _flash_mats[c]
	_flash_t = time


func _process(dt: float) -> void:
	if _flash_t > 0.0:
		_flash_t -= dt
		if _flash_t <= 0.0:
			body.material_overlay = null

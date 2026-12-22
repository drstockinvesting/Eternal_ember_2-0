class_name ActorModel
extends Node3D
## Visual body for heroes and foes. Every KayKit character shares one rig, so one AnimationLibrary drives all.
## Foe bodies are merged into a single skinned mesh (10 draw calls -> 1-2) for phones.

const LOOPS: Array[String] = ["Idle", "Idle_Combat", "Idle_B", "Running_A", "Running_B", "Running_C", "Running_Strafe_Left", "Running_Strafe_Right",
	"Walking_A", "Walking_Backwards", "Walking_D_Skeletons", "Blocking", "Jump_Idle", "2H_Melee_Idle", "2H_Melee_Attack_Spinning", "Spellcasting", "Unarmed_Idle"]

static var _lib: AnimationLibrary
static var _merged := {}
static var _tints := {}
static var _flash_mats := {}

var anim: AnimationPlayer
var skeleton: Skeleton3D
var meshes: Array[MeshInstance3D] = []
var hand_r: BoneAttachment3D
var hand_l: BoneAttachment3D
var helmet: MeshInstance3D
var cape: MeshInstance3D
var trail: WeaponTrail
var _root: Node3D
var _flash_t := 0.0


static func library() -> AnimationLibrary:
	if _lib == null:
		var s: Node = load("res://assets/characters/Skeleton_Minion.glb").instantiate()
		_lib = (s.find_children("*", "AnimationPlayer")[0] as AnimationPlayer).get_animation_library("")
		for n in LOOPS:
			_lib.get_animation(n).loop_mode = Animation.LOOP_LINEAR
		s.free()
	return _lib


func setup(model: String, merge: bool, tint := Color.WHITE) -> ActorModel:
	if _root:
		_root.free()
	meshes.clear()
	_root = load("res://assets/characters/%s.glb" % model).instantiate()
	add_child(_root)
	skeleton = _root.find_children("*", "Skeleton3D")[0]
	var old := _root.find_children("*", "AnimationPlayer")
	if old.is_empty():
		anim = AnimationPlayer.new()
		_root.add_child(anim)
	else:
		anim = old[0]
		anim.remove_animation_library("")
	anim.root_node = NodePath("..")
	anim.add_animation_library("", library())
	anim.playback_default_blend_time = 0.12
	helmet = null
	cape = null
	for mi: MeshInstance3D in _root.find_children("*", "MeshInstance3D"):
		if mi.get_parent() is BoneAttachment3D:
			var bone: String = mi.get_parent().bone_name
			if bone.begins_with("handslot"):
				mi.get_parent().remove_child(mi)
				mi.queue_free()
				continue
			if bone == "head": helmet = mi
			else: cape = mi
		meshes.append(mi)
	hand_r = _hand("handslot.r")
	hand_l = _hand("handslot.l")
	if merge:
		_merge(model)
	if tint != Color.WHITE:
		set_tint(tint)
	return self


func _hand(bone: String) -> BoneAttachment3D:
	var b := BoneAttachment3D.new()
	skeleton.add_child(b)
	b.bone_name = bone
	return b


func _merge(model: String) -> void:
	var skin: Skin = null
	for m in meshes:
		if m.skin:
			skin = m.skin
			break
	if not _merged.has(model):
		var groups := {}
		for m in meshes:
			var xf := Transform3D.IDENTITY
			var bind := -1
			if m.skin == null:
				# Rigid piece (hat/cape): convert to a fully-weighted skinned part of its bone.
				var bone: int = skeleton.find_bone((m.get_parent() as BoneAttachment3D).bone_name)
				for i in skin.get_bind_count():
					if skin.get_bind_bone(i) == bone or skin.get_bind_name(i) == skeleton.get_bone_name(bone):
						bind = i
				if bind < 0:
					continue
				xf = skin.get_bind_pose(bind).affine_inverse() * m.transform
			for s in m.mesh.get_surface_count():
				var mat := m.get_active_material(s)
				if not groups.has(mat):
					groups[mat] = [PackedVector3Array(), PackedVector3Array(), PackedVector2Array(), PackedInt32Array(), PackedFloat32Array(), PackedInt32Array()]
				var g: Array = groups[mat]
				var a := m.mesh.surface_get_arrays(s)
				var base: int = g[0].size()
				var count: int = a[Mesh.ARRAY_VERTEX].size()
				if bind >= 0:
					g[0].append_array(xf * (a[Mesh.ARRAY_VERTEX] as PackedVector3Array))
					g[1].append_array(Transform3D(xf.basis.orthonormalized()) * (a[Mesh.ARRAY_NORMAL] as PackedVector3Array))
					for i in count:
						g[3].append_array([bind, 0, 0, 0])
						g[4].append_array([1.0, 0.0, 0.0, 0.0])
				else:
					g[0].append_array(a[Mesh.ARRAY_VERTEX])
					g[1].append_array(a[Mesh.ARRAY_NORMAL])
					g[3].append_array(a[Mesh.ARRAY_BONES])
					g[4].append_array(a[Mesh.ARRAY_WEIGHTS])
				g[2].append_array(a[Mesh.ARRAY_TEX_UV])
				for i: int in a[Mesh.ARRAY_INDEX]:
					g[5].append(base + i)
		var out := ArrayMesh.new()
		for mat: Material in groups:
			var g: Array = groups[mat]
			var arr := []
			arr.resize(Mesh.ARRAY_MAX)
			arr[Mesh.ARRAY_VERTEX] = g[0]
			arr[Mesh.ARRAY_NORMAL] = g[1]
			arr[Mesh.ARRAY_TEX_UV] = g[2]
			arr[Mesh.ARRAY_BONES] = g[3]
			arr[Mesh.ARRAY_WEIGHTS] = g[4]
			arr[Mesh.ARRAY_INDEX] = g[5]
			out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
			out.surface_set_material(out.get_surface_count() - 1, mat)
		_merged[model] = out
	var mi := MeshInstance3D.new()
	mi.mesh = _merged[model]
	mi.skin = skin
	skeleton.add_child(mi)
	mi.skeleton = NodePath("..")
	for m in meshes:
		m.queue_free()
	meshes = [mi]
	helmet = null
	cape = null


func set_tint(c: Color, only: MeshInstance3D = null) -> void:
	var list: Array[MeshInstance3D] = meshes
	if only: list = [only]
	for m in list:
		for s in m.mesh.get_surface_count():
			var src := m.mesh.surface_get_material(s)
			if not src is StandardMaterial3D or src.emission_enabled:
				continue
			var key := [src, c]
			if not _tints.has(key):
				var d := src.duplicate() as StandardMaterial3D
				d.albedo_color = c
				_tints[key] = d
			m.set_surface_override_material(s, _tints[key])


func equip(scene: String, left := false, tint := Color.WHITE, glow := Color.BLACK) -> Node3D:
	var hand := hand_l if left else hand_r
	for c in hand.get_children():
		if not c is WeaponTrail:
			c.free()
	if scene == "":
		return null
	var w: Node3D = load("res://assets/weapons/%s.gltf" % scene).instantiate()
	hand.add_child(w)
	if tint != Color.WHITE or glow != Color.BLACK:
		for m: MeshInstance3D in w.find_children("*", "MeshInstance3D"):
			var d := m.get_active_material(0).duplicate() as StandardMaterial3D
			d.albedo_color = tint
			if glow != Color.BLACK:
				d.emission_enabled = true
				d.emission = glow
				d.emission_energy_multiplier = 0.45
			m.material_override = d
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
	for m in meshes:
		m.material_overlay = _flash_mats[c]
	_flash_t = time


func _process(dt: float) -> void:
	if _flash_t > 0.0:
		_flash_t -= dt
		if _flash_t <= 0.0:
			for m in meshes:
				m.material_overlay = null

class_name Art
extends RefCounted
## Access to the baked art set: meshes from tools/bake_art.gd and the shared PBR materials.

const DIR := "res://assets/baked/"
static var _mats := {}
static var _meshes := {}


static func mesh(id: String) -> Mesh:
	if not _meshes.has(id): _meshes[id] = load(DIR + id + ".res")
	return _meshes[id]


## kind: "world", "prop" or "actor". Materials are cached and shared, never edit one in place.
static func material(kind: String, tint := Color.WHITE, glow := Color.BLACK, extra := {}) -> ShaderMaterial:
	var low: bool = Game.setting("quality") == 0
	var key := [kind, tint, glow, extra, low]
	if not _mats.has(key):
		var m := ShaderMaterial.new()
		m.shader = load("res://shaders/surface_%s%s.gdshader" % [kind, "_low" if low else ""])
		m.set_shader_parameter("albedo_tex", preload("res://assets/surfaces/albedo.png"))
		m.set_shader_parameter("normal_tex", preload("res://assets/surfaces/normal_rough.png"))
		m.set_shader_parameter("tint", tint)
		m.set_shader_parameter("glow", glow)
		for k: String in extra: m.set_shader_parameter(k, extra[k])
		_mats[key] = m
	return _mats[key]


static func node(id: String, kind := "prop", tint := Color.WHITE, glow := Color.BLACK) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh(id)
	mi.material_override = material(kind, tint, glow)
	return mi

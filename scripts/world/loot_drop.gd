class_name LootDrop
extends Node3D
## Item on the ground with a rarity beam. Walk over to collect (no fiddly tapping on phones).

var item := {}
var _t := 0.0
var _full_warn := 0.0


static func spawn(parent: Node, p: Vector3, it: Dictionary) -> void:
	var l := LootDrop.new()
	l.item = it
	parent.add_child(l)
	l.global_position = Vector3(p.x, 0, p.z)


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var r: int = item.rarity
	var c: Color = Loot.COLORS[r]
	var h: float = [1.2, 2.0, 3.2, 4.4, 7.0, 7.0][r]
	var beam := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.02
	cyl.bottom_radius = 0.1 + 0.035 * r
	cyl.height = h
	cyl.radial_segments = 6
	cyl.rings = 1
	cyl.cap_top = false
	cyl.cap_bottom = false
	beam.mesh = cyl
	beam.position.y = h * 0.5
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(c, 0.55)
	m.disable_fog = true
	beam.material_override = m
	beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(beam)
	var orb := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2.ONE * (0.7 + 0.12 * r)
	orb.mesh = q
	orb.material_override = Game.fx.glow_mat(c)
	orb.position.y = 0.45
	add_child(orb)
	if item.slot == "weapon":
		var w: Node3D = load("res://assets/weapons/%s.gltf" % item.model).instantiate()
		w.rotation_degrees = Vector3(0, 0, 155)
		w.position.y = 1.15
		add_child(w)
	Sfx.play_at("loot%d" % mini(r, 4), global_position, -2.0 if r >= 3 else -8.0, 0.02)
	if r >= Loot.LEGENDARY:
		Game.fx.ring(global_position, 4.0, c, 0.7)
		Game.camera.shake(0.25)


func _process(dt: float) -> void:
	_t += dt
	_full_warn -= dt
	rotation.y += dt * 1.5
	if _t < 0.6 or not is_instance_valid(Game.player) or Game.player.state == Player.S.DEAD: return
	var d := Game.player.global_position - global_position
	if d.length() < 1.9:
		if Game.give_item(item):
			Sfx.play("ui", -2.0, 0.0, 1.3)
			queue_free()
		elif _full_warn <= 0.0:
			_full_warn = 4.0
			Game.toast.emit("Bag is full - salvage items in the menu", Color(1, 0.5, 0.4))

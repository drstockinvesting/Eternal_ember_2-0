class_name Projectile
extends Node3D
## Enemy fire bolt. Parry or hit it with an attack to send it back.

const HIT_RADIUS := 0.7
const LIFETIME := 4.0

var velocity := Vector3.ZERO
var damage := 10.0
var source: Node3D = null
var reflected := false
var life := LIFETIME
var _mat: StandardMaterial3D
var _passed_through := false


func _ready() -> void:
	add_to_group("enemy_projectiles")
	_mat = Visuals.mat(Color(0.8, 0.3, 1.0), Color(0.8, 0.3, 1.0), 4.0)
	add_child(Visuals.sphere(0.22, _mat, 8))
	var light := OmniLight3D.new()
	light.light_color = Color(0.8, 0.3, 1.0)
	light.omni_range = 3.0
	light.light_energy = 1.5
	add_child(light)


func _physics_process(delta: float) -> void:
	global_position += velocity * delta
	life -= delta
	if life <= 0.0 or global_position.y < -2.0:
		queue_free()
		return
	if reflected:
		for e in get_tree().get_nodes_in_group("enemies"):
			var n := e as Node3D
			if n and n.global_position.distance_to(global_position - Vector3(0, 1.0, 0)) < HIT_RADIUS + float(n.get("radius")):
				n.take_damage(damage * 3.0, 50.0, true, null)
				queue_free()
				return
	else:
		var p := get_tree().get_first_node_in_group("player") as Node3D
		if p and not _passed_through and p.global_position.distance_to(global_position - Vector3(0, 1.0, 0)) < HIT_RADIUS:
			var result: String = p.take_hit(damage, self)
			match result:
				"parried":
					reflect(p)
				"dodged", "immune":
					_passed_through = true
				_:
					queue_free()


func reflect(_by: Node3D) -> void:
	if reflected:
		return
	reflected = true
	remove_from_group("enemy_projectiles")
	life = LIFETIME
	var dir := -velocity.normalized()
	if source and is_instance_valid(source) and source.has_method("is_alive") and source.is_alive():
		dir = ((source.global_position + Vector3(0, 1.0, 0)) - global_position).normalized()
	velocity = dir * velocity.length() * 1.6
	_mat.albedo_color = Color(1.0, 0.7, 0.2)
	_mat.emission = Color(1.0, 0.6, 0.1)

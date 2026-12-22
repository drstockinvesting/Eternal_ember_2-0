class_name CameraRig
extends Node3D
## Third-person orbit camera with spring arm, lock-on framing and shake.
## Input: mouse (captured on desktop), right stick, touch drag (via Events.touch_look).

const MIN_PITCH := -1.15
const MAX_PITCH := 0.3

var target: Node3D = null
var yaw := 0.0
var pitch := -0.38
var mouse_sensitivity := 0.0025
var stick_sensitivity := 2.8
var touch_sensitivity := 0.006
var arm_length := 7.0

var pivot: Node3D
var spring: SpringArm3D
var camera: Camera3D
var _shake := 0.0
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	pivot = Node3D.new()
	add_child(pivot)
	spring = SpringArm3D.new()
	spring.spring_length = arm_length
	spring.margin = 0.3
	spring.collision_mask = 1
	var shape := SphereShape3D.new()
	shape.radius = 0.25
	spring.shape = shape
	pivot.add_child(spring)
	camera = Camera3D.new()
	camera.fov = 62.0
	camera.current = true
	spring.add_child(camera)
	Events.touch_look.connect(_on_touch_look)
	Events.camera_shake.connect(func(s: float) -> void: _shake = minf(1.0, _shake + s))


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		yaw -= event.relative.x * mouse_sensitivity
		pitch -= event.relative.y * mouse_sensitivity


func _on_touch_look(delta: Vector2) -> void:
	yaw -= delta.x * touch_sensitivity
	pitch -= delta.y * touch_sensitivity


func _physics_process(delta: float) -> void:
	var look := Input.get_vector("look_left", "look_right", "look_up", "look_down")
	yaw -= look.x * stick_sensitivity * delta
	pitch -= look.y * stick_sensitivity * delta * 0.7
	if target:
		var lt = target.get("lock_target")
		if lt != null and is_instance_valid(lt):
			var dir: Vector3 = (lt as Node3D).global_position - target.global_position
			dir.y = 0.0
			if dir.length() > 0.5:
				var desired := atan2(-dir.x, -dir.z)
				yaw = lerp_angle(yaw, desired, clampf(delta * 6.0, 0.0, 1.0))
				pitch = lerpf(pitch, -0.32, clampf(delta * 3.0, 0.0, 1.0))
		global_position = global_position.lerp(target.global_position + Vector3(0, 1.6, 0), clampf(delta * 12.0, 0.0, 1.0))
	pitch = clampf(pitch, MIN_PITCH, MAX_PITCH)
	rotation = Vector3(0, yaw, 0)
	pivot.rotation = Vector3(pitch, 0, 0)
	_shake = maxf(0.0, _shake - delta * 2.5)
	var s := _shake * _shake * 0.35
	camera.h_offset = _rng.randf_range(-s, s)
	camera.v_offset = _rng.randf_range(-s, s)


func snap_to_target() -> void:
	if target:
		global_position = target.global_position + Vector3(0, 1.6, 0)

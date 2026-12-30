class_name CameraRig
extends Node3D
## Third-person orbit camera: collision, lock-on framing, combat assist and trauma shake.

var cam := Camera3D.new()
var yaw := 0.0
var pitch := -0.5
var rest := -0.5        ## the tilt it comes back to by itself; lower under an open sky, to show more of it
var look_up := 0.3      ## how far it may tilt up; more under an open sky, where there is something to look up at
var lock: Foe
var dist := 8.2
var _cur_dist := 8.2
var _pivot := Vector3.ZERO
var _lift := 0.0        ## extra downward tilt used to see over walls when cornered
var _trauma := 0.0
var _kick := 0.0
var _idle_look := 0.0
var cinematic := 0.0    ## slow orbit for title / death
var _shot: Variant = null        # Transform3D the story holds the camera at, null = behind the hero
var _shot_at := Transform3D()
var _shot_k := 0.0
var _shot_t := 0.8


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	cam.fov = 62.0
	cam.near = 0.15
	cam.far = 90.0
	add_child(cam)
	cam.make_current()


## The hero's own blows: a light knock, which does not build up however fast they fall.
func jolt(amount: float) -> void:
	_trauma = maxf(_trauma, minf(1.0, amount * float(Game.setting("shake"))))


func shake(amount: float) -> void:
	_trauma = minf(1.0, _trauma + amount * float(Game.setting("shake")))


func kick(deg: float) -> void:
	_kick = maxf(_kick, deg)


func snap(p: Vector3, y: float, lift := 0.0) -> void:
	yaw = y
	_lift = lift
	pitch = rest
	_pivot = p + Vector3.UP * 1.6
	lock = null


## Takes the camera from behind the hero to look from one point at another. t = seconds to get there, 0 = a cut.
func show_from(from: Vector3, to: Vector3, t := 0.8) -> void:
	_shot = Transform3D(Basis.looking_at(to - from), from)
	_shot_t = t
	if _shot_k <= 0.0 or t <= 0.0: _shot_at = _shot
	if t <= 0.0: _shot_k = 1.0


## And gives it back.
func follow(t := 0.8) -> void:
	_shot = null
	_shot_t = t
	if t <= 0.0: _shot_k = 0.0


func basis_flat() -> Basis:
	return Basis(Vector3.UP, yaw)


func _process(dt: float) -> void:
	var p := Game.player
	if not is_instance_valid(p):
		return
	var real := minf(dt / maxf(Engine.time_scale, 0.01), 0.05)
	var look := Controls.take_look()
	if look != Vector2.ZERO:
		_idle_look = 0.0
		yaw = wrapf(yaw - look.x, -PI, PI)
		pitch = clampf(pitch + look.y * (1.0 if Game.setting("invert") else -1.0), -1.15, look_up)
	else:
		_idle_look += real
	if is_instance_valid(lock) and lock.alive:
		var d := lock.global_position - p.global_position
		if d.length() > 24.0:
			lock = null
		else:
			var want := atan2(-d.x, -d.z)
			if d.length() > 1.2:
				yaw = lerp_angle(yaw, want, 1.0 - exp(-6.0 * real))
			pitch = lerpf(pitch, -0.44 - 0.3 / maxf(d.length(), 1.0), 1.0 - exp(-4.0 * real))
	else:
		lock = null
		if Game.setting("autocam") and _idle_look > 0.7 and cinematic == 0.0:
			_assist(p, real)
	if cinematic > 0.0:
		yaw += cinematic * real
	var target := p.get_global_transform_interpolated().origin + Vector3.UP * 1.6
	if is_instance_valid(lock):
		target += (lock.global_position - p.global_position).limit_length(6.0) * 0.22
	_pivot = _pivot.lerp(target, 1.0 - exp(-14.0 * real)) if _pivot.distance_to(target) < 12.0 else target
	var want_dist := dist + (1.4 if p.in_combat() else 0.0)
	# Past a little way up it stays where it is, behind the hero, and only tilts: any lower and it would be in the ground.
	var over := maxf(pitch - 0.1, 0.0) if look_up > 0.3 else 0.0
	pitch -= over
	# Rooms have no ceiling: when a wall is behind us, tilt up and over it instead of zooming into the hero.
	var lift := 0.0
	var best := 0.0
	for i in 6:
		var room := _clearance(pitch - i * 0.15, want_dist)
		if room > best + 0.3:
			best = room
			lift = i * 0.15
		if room >= want_dist * 0.85: break
	_lift = lerpf(_lift, lift, 1.0 - exp(-7.0 * real))
	var b := Basis.from_euler(Vector3(maxf(pitch - _lift, -1.35), yaw, 0))
	want_dist = maxf(2.2, _clearance(pitch - _lift, want_dist))
	_cur_dist = lerpf(_cur_dist, want_dist, 1.0 - exp(-(22.0 if want_dist < _cur_dist else 4.0) * real))
	_trauma = maxf(0.0, _trauma - real * 1.9)
	_kick = lerpf(_kick, 0.0, 1.0 - exp(-9.0 * real))
	var t := Time.get_ticks_msec() * 0.001
	var s := _trauma * _trauma
	var off := Vector3(sin(t * 61.0), sin(t * 73.0 + 1.7), 0) * s * 0.35
	pitch += over
	cam.global_transform = Transform3D(b * Basis(Vector3.RIGHT, over) * Basis(Vector3.FORWARD, sin(t * 53.0) * s * 0.03), _pivot + b * (Vector3(0, 0, _cur_dist) + off))
	if _shot != null or _shot_k > 0.0:
		_shot_k = move_toward(_shot_k, 1.0 if _shot != null else 0.0, real / maxf(_shot_t, 0.01))
		if _shot != null: _shot_at = _shot_at.interpolate_with(_shot, 1.0 - exp(-real * 4.0 / maxf(_shot_t, 0.01)))
		var shaken := Transform3D(_shot_at.basis * Basis(Vector3.FORWARD, sin(t * 53.0) * s * 0.03), _shot_at.origin + _shot_at.basis * off)
		cam.global_transform = cam.global_transform.interpolate_with(shaken, smoothstep(0.0, 1.0, _shot_k))
	cam.fov = 62.0 + _kick + (6.0 if p.ember_t > 0.0 else 0.0)


func _clearance(tilt: float, d: float) -> float:
	var dir := Basis.from_euler(Vector3(maxf(tilt, -1.35), yaw, 0)).z
	var q := PhysicsRayQueryParameters3D.create(_pivot, _pivot + dir * (d + 0.4), 1)
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	return d if hit.is_empty() else maxf(0.0, _pivot.distance_to(hit.position) - 0.4)


## Hands-free help: drift behind movement, and turn toward fights happening off-screen.
func _assist(p: Player, dt: float) -> void:
	var mv := Controls.move_vector()
	yaw = wrapf(yaw - mv.x * dt * 1.15, -PI, PI)
	pitch = lerpf(pitch, rest, 1.0 - exp(-0.8 * dt))
	if Game.foes.is_empty():
		return
	var sum := Vector3.ZERO
	for f in Game.foes:
		var d := f.global_position - p.global_position
		sum += d.normalized() / maxf(d.length(), 2.0)
	if sum.length() > 0.05:
		var diff := angle_difference(yaw, atan2(-sum.x, -sum.z))
		if absf(diff) > 0.75:
			yaw += signf(diff) * minf(absf(diff) - 0.75, 1.0) * dt * 1.5

class_name Beast
extends Foe
## An animal (Story.BEASTS). Fights like any foe, on four legs. Shy ones only keep out of reach.

var held := false             ## stands where it is and does nothing: the story has it
var quarry := Vector3.INF     ## what it has cornered: it keeps its place and has eyes for nothing else until it is struck
var _bolt_t := 0.0
var _post := Vector3.ZERO      # its place in the ring
var _snap_t := 0.0
var _home := Vector3.ZERO


static func make(k: String, lvl := 1) -> Beast:
	var b := Beast.new()
	b.kind = k
	b.data = Story.BEASTS[k]
	b.level = lvl
	return b


func _ready() -> void:
	super()
	_home = global_position
	state = S.CHASE
	model.play("Idle", 1.0, 0.0)
	if kind != "rat": model.rim = Color(0.3, 0.25, 0.22)


func _thud() -> String: return "land"
func _shy() -> bool: return data.get("shy", false)


func _chase(dt: float) -> void:
	if held:
		_vel = Vector3.ZERO
		return
	if quarry != Vector3.INF:
		_menace(dt)
		return
	if not _shy():
		super(dt)
		return
	var p := Game.player.global_position
	var away := global_position - p
	away.y = 0.0
	_bolt_t -= dt
	if away.length() < 4.2 and _bolt_t < -0.9:       # a dash, then it stops to look back
		_bolt_t = randf_range(0.5, 0.9)
		_strafe = randf_range(-0.9, 0.9)
		if away.length() > 0.1: _strafe = clampf(_strafe + (_home - global_position).cross(away).y * -0.02, -1.0, 1.0)
	if _bolt_t > 0.0:
		var dir := away.normalized().rotated(Vector3.UP, _strafe)
		_vel = _vel.move_toward(dir * data.speed, 40.0 * dt)
		_face = atan2(_vel.x, _vel.z)
		model.loop("Running_A", 1.5)
	else:
		_vel = _vel.move_toward(Vector3.ZERO, 30.0 * dt)
		model.loop("Idle", 1.6)


## Takes its place in a ring round somebody.
func corner(p: Vector3) -> void:
	quarry = p
	_post = global_position
	_snap_t = randf_range(0.6, 4.0)
	_face = _yaw_to(p)
	model.rotation.y = _face


## Crouched to spring, snapping at what it has cornered.
func _menace(dt: float) -> void:
	var back := _post - global_position
	back.y = 0.0
	_vel = _vel.move_toward(back * 2.0 if back.length() > 0.2 else Vector3.ZERO, 12.0 * dt)
	_face = _yaw_to(quarry)
	_snap_t -= dt
	if _snap_t <= 0.0:
		_snap_t = randf_range(2.6, 5.5)
		model.play("Bite", 1.0, 0.15)
		Sfx.play_at("growl", global_position, -11.0, 0.15, 1.25)
	elif model.anim.current_animation != "Bite": model.loop("Idle_Combat", 1.2)


## Only now does it turn on whoever struck it.
func take_hit(dmg: float, crit: bool, o: Dictionary) -> float:
	if quarry != Vector3.INF:
		quarry = Vector3.INF
		_cd = randf_range(0.7, 1.2)
	return super(dmg, crit, o)


func _die() -> void:
	super()
	Sfx.play_at("yelp", global_position, -4.0, 0.12, 1.9 if _shy() else 0.6 if kind == "alpha" else 1.0)

class_name Beast
extends Foe
## An animal (Story.BEASTS). Fights like any foe, on four legs. Shy ones only keep out of reach.

var least := 0.0              ## health it cannot be brought below, for a fight that must end another way
var held := false             ## stands where it is and does nothing: the story has it
var ring_round := Vector3.INF  ## prowls round this point until the fight begins
var _bolt_t := 0.0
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
	if ring_round != Vector3.INF:
		_prowl(dt)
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


## Circles its quarry, head low.
func _prowl(dt: float) -> void:
	var out := global_position - ring_round
	out.y = 0.0
	var way := out.normalized().cross(Vector3.UP) * _strafe
	_vel = _vel.move_toward((way - out.normalized() * clampf(out.length() - 5.0, -1.0, 1.0)) * 1.7, 12.0 * dt)
	_face = atan2(_vel.x, _vel.z) if _vel.length() > 0.3 else _yaw_to(ring_round)
	model.loop("Walking_A", 1.0)


func _hurt(d: float) -> void:
	super(minf(d, maxf(hp - least, 0.0)) if least > 0.0 else d)


func _die() -> void:
	super()
	Sfx.play_at("yelp", global_position, -4.0, 0.12, 1.9 if _shy() else 0.6 if kind == "alpha" else 1.0)

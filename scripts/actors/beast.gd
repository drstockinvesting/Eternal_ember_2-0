class_name Beast
extends Foe
## An animal (Story.BEASTS). Fights like any foe, on four legs. Shy ones only keep out of reach.

const TAKES := {"growl": 3, "snarl": 3, "bite": 3, "yelp": 3}       ## how many of each there are, to choose from by chance

var held := false             ## stands where it is and does nothing: the story has it
var quarry := Vector3.INF     ## what it has cornered: it keeps its place and has eyes for nothing else until it is struck
var _bolt_t := 0.0
var _post := Vector3.ZERO      # its place in the ring
var _snap_t := 0.0
var _growl_t := randf_range(1.5, 5.0)
var _home := Vector3.ZERO
static var _hush := 0.0       # until then the pack leaves idle growls to whoever growled last, or seven of them never stop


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


## Its voice. Takes are in assets/audio (howl, growl, snarl, bite, yelp; alpha_* for the great wolf), made by tools/gen_sounds.py and cut_sounds.py.
func _call(what: String, vol := 0.0, pitch_var := 0.07) -> void:
	if kind == "rat":
		if what == "yelp": Sfx.play_at("squeak", global_position, vol, 0.12)
		return
	Sfx.play_at("%s%s%d" % ["alpha_" if kind == "alpha" and what != "yelp" else "", what, randi_range(1, TAKES[what])], global_position, vol, pitch_var, 0.6 if kind == "alpha" and what == "yelp" else 1.0)


## A sound made in passing, a good deal quieter than any blow.
func _mutter(what: String, vol: float) -> void:
	var now := Time.get_ticks_msec() * 0.001
	if now < _hush: return
	_hush = now + 1.1
	_call(what, vol)


## Throws its head back. The takes of a howl are the story's to play.
func howl(speed := 1.0) -> void:
	model.play("Howl", speed, 0.15)
	_snap_t = 2.6 / speed + randf_range(0.5, 2.0)


func _begin(a: Dictionary) -> void:
	super(a)
	_call("snarl", -9.0 if kind == "alpha" else -14.0)


## The jaws, instead of a blade's whistle.
func _swing_sound() -> void: _call("bite", -8.0)
func _mercy() -> float: return 1.0          # not of the tower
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
		_growl_t -= dt
		if _growl_t <= 0.0:
			_growl_t = randf_range(3.5, 8.0)
			_mutter("growl", -15.0)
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
		var what: String = ["growl", "snarl", "bite"][randi() % 3]
		_mutter(what, {"growl": -16.0, "snarl": -17.0, "bite": -14.0}[what])
	elif model.anim.current_animation not in ["Bite", "Howl"]: model.loop("Idle_Combat", 1.2)


## Only now does it turn on whoever struck it.
func take_hit(dmg: float, crit: bool, o: Dictionary) -> float:
	if quarry != Vector3.INF:
		quarry = Vector3.INF
		_cd = randf_range(0.7, 1.2)
		_call("snarl", -12.0)
	var left := super(dmg, crit, o)
	if alive and state == S.STAGGER and kind == "wolf" and randf() < 0.4: _call("yelp", -14.0)
	return left


func _die() -> void:
	super()
	_call("yelp", -9.0)

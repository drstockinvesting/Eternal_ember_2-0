class_name Player
extends CharacterBody3D
## Player combat controller: data-driven combos (Moves), cancels, dodge/parry, skills, style ranking.

signal died
signal floored               ## deathless, and beaten down to the last breath

enum S { MOVE, ATTACK, DODGE, GUARD, HURT, SKILL, FLASK, DEAD, SCRIPTED }
const LEECH_MAX := 0.015        ## most of your health one hit can give back through life steal
const RANKS: Array[String] = ["", "D", "C", "B", "A", "S", "SS", "SSS"]
const RANK_AT: Array[float] = [0.0, 40.0, 110.0, 200.0, 310.0, 440.0, 590.0, 760.0]
const GRAVITY := 30.0
const BUFFER := 0.28
const DODGE_COST := 20.0
const PARRY_WINDOW := 0.2
const PERFECT_DODGE := 0.2
const EMBER_TIME := 10.0
const HAVEN_TIME := 20.0        ## Gravewalker's strength outlasts the hazard room by this long
const CHARGE_EVERY := 6.0       ## Stormglass
const STEPS := 4                ## takes of a footfall on each kind of ground
const STEP_VOL := -12.5         ## three quarters as loud as the -10 dB they used to be
const READY_EVERY := 10.0       ## Duskblade

var hp := 100.0
var stamina := 100.0
var gauge := 0.0
var flasks := 3
var state := S.MOVE
var st := 0.0                ## time in state
var face := 0.0              ## model yaw (forward = +Z)
var model := ActorModel.new()
var move_id := ""
var move := {}
var ember_t := 0.0
var cds: Array[float] = [0.0, 0.0]
var style := 0.0
var combo := 0
var control := true
var walk := Vector3.ZERO      ## scripted stroll while control is off (stairs)
var god := false             ## tests only
var calm := false            ## no fighting here: only running, jumping and rolling
var deathless := false       ## the story needs the hero: beaten down, up again

var _at := 0.0               # animation-time cursor of current move
var _hit_i := 0
var _chain := {"L": "", "H": ""}
var _chain_t := 0.0
var _buf := ""
var _buf_t := 0.0
var _heavy_hold := -1.0
var _light_hold := 0.0
var _vel := Vector3.ZERO     # planar velocity
var _vy := 0.0
var _air_dodge := true
var _iframes := 0.0
var _stam_wait := 0.0
var _combo_t := 0.0
var _recent: Array[String] = []
var _dodge_dir := Vector3.ZERO
var _perfect_done := false
var _land_hit := false
var _skill := ""
var _skill_i := 0
var _skill_foe: Foe
var _heal_pending := 0.0
var _empower := 0.0          # one-shot damage bonus for next hit
var _crit_t := 0.0           # Stormdancer
var in_hazard := false       ## set every frame by the dungeon
var _haven_t := 0.0          # Gravewalker
var _charged := false        # Stormglass
var _charge_t := 0.0
var _skill_x := 1.0          # what the skill under way is multiplied by
var _air_hits := 0           # Skybreaker: hits landed since leaving the ground
var _ready_t := 0.0          # Duskblade
var _warlord := 0
var _warlord_t := 0.0
var _undying_used := false
var _riposte_t := 0.0
var _gear_key := ""
var root_t := 0.0               ## feet held fast by a room hazard: dodge or jump to tear free
var drag := 1.0                 ## set every frame by room hazards: how fast the ground lets the hero move
var drift := Vector3.ZERO       ## set every frame by a boss that draws the hero in
var regen := 1.0                ## the same for stamina recovery
var _step_t := 0.0
var _was_air := false
var _lunge := Vector3.ZERO
var _lunge_t := 0.0


func _ready() -> void:
	collision_layer = 2
	collision_mask = 1 | 8 | 16
	floor_snap_length = 0.3
	var c := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.45
	cap.height = 1.9
	c.shape = cap
	c.position.y = 0.95
	add_child(c)
	add_child(model)
	Game.player = self
	Game.profile_changed.connect(refresh_gear)
	refresh_gear()
	restore()


func restore() -> void:
	hp = Game.stats.hp
	stamina = Game.stats.stamina
	flasks = max_flasks()
	_undying_used = false


func max_flasks() -> int:
	return 3 + mini(3, int((Game.profile.max_floor - 1) / 3.0))


func refresh_gear() -> void:
	var eq: Dictionary = Game.profile.equip
	var ch: Dictionary = eq.get("chest", {})
	var helm: Dictionary = eq.get("helm", {})
	var w := Game.active_weapon()
	var key := str([ch.get("uid"), helm.get("uid"), w.get("uid"), w.get("plus"), ch.get("plus")])
	hp = minf(hp, Game.stats.hp)
	if key == _gear_key:
		return
	_gear_key = key
	var clip := model.anim.current_animation if model.anim else "Idle"
	model.rim = Color(0.5, 0.36, 0.22)
	var look: Dictionary = Folk.LOOKS.get(ch.get("look", ""), {})       # clothes of the story, until other armour is put on
	model.dye = look.get("dye", Color(1, 1, 1, 0))
	model.setup(ch.get("model", "Knight"))
	for part: String in look.get("off", []): model.strip(part)
	if not helm.is_empty() and helm.rarity >= Loot.RARE:
		model.set_tint(Color.WHITE.lerp(Loot.COLORS[helm.rarity], 0.45), "helmet")
	if not ch.is_empty() and ch.rarity >= Loot.MAGIC:
		model.set_tint(Loot.COLORS[ch.rarity].lerp(Color.WHITE, 0.25), "cape")
	var tint := Color.WHITE
	var glow := Color.BLACK
	var trail := Color(1.0, 0.72, 0.42)
	if not w.is_empty():
		if w.rarity >= Loot.RARE:
			trail = Loot.COLORS[w.rarity]
			tint = Color.WHITE.lerp(trail, 0.3)
		if w.rarity >= Loot.EPIC or w.plus >= 5:
			glow = trail * (0.25 + 0.05 * w.plus)
		model.equip(w.model, false, tint, glow)
		model.equip(w.model if w.cls == "twin" else "", true, tint, glow)
	model.add_trail({"sword": 1.5, "great": 2.0, "twin": 1.1}[Game.weapon_class()], trail)
	model.play(clip if clip != "" else "Idle")


func in_combat() -> bool:
	return not Game.foes.is_empty()


func rank() -> int:
	for i in range(RANK_AT.size() - 1, 0, -1):
		if style >= RANK_AT[i]:
			return i
	return 0


## Seconds an unleashed Ember lasts.
func ember_time() -> float:
	return EMBER_TIME * (1.5 if Game.set_active("cinder", 5) else 1.0)


func _haven() -> bool:
	return _haven_t > 0.0 and Game.set_active("grave", 5)


## Pit Warlord at full stacks: tougher, and steady on the feet.
func _unbowed() -> bool:
	return _warlord >= 10 and Game.set_active("warlord", 5)


func _free_dodge() -> bool:
	return _crit_t > 0.0 and Game.set_active("storm", 5)


func _parry_window() -> float:
	return PARRY_WINDOW * (1.5 if Game.set_active("vanguard", 5) else 1.0)


## What sets leave of the damage the hero takes.
func _ward(hazard: bool) -> float:
	var m := 0.75 if _unbowed() else 1.0
	if hazard: return m * (0.75 if Game.set_active("grave", 2) else 1.0)
	return m * (0.8 if _haven() else 1.0)


func airborne() -> bool:
	return not is_on_floor()


# --- input -------------------------------------------------------------------
func _wish() -> Vector3:
	if not control:
		return walk
	var v := Controls.move_vector()
	return Game.camera.basis_flat() * Vector3(v.x, 0, v.y) if Game.camera else Vector3(v.x, 0, v.y)


func buffer(a: String) -> void:
	_buf = a
	_buf_t = BUFFER


func _read_input(dt: float) -> void:
	_buf_t -= dt
	if _buf_t <= 0.0:
		_buf = ""
	if not control or state == S.DEAD:
		return
	for a in ["light", "dodge", "guard", "jump", "skill1", "skill2", "ember", "flask", "swap"] if not calm else ["dodge", "jump"]:
		if Input.is_action_just_pressed(a):
			buffer(a)
	if calm: return
	# Hold LIGHT: keeps the combo going (thumb-friendly on phones).
	if Input.is_action_pressed("light"):
		_light_hold += dt
		if _light_hold > 0.3 and _buf == "":
			buffer("light")
	else:
		_light_hold = 0.0
	# HEAVY: tap = heavy, hold = launcher, toward distant target = stinger, airborne = plunge.
	if Input.is_action_just_pressed("heavy"):
		if airborne():
			buffer("heavy")
		else:
			var t := pick_target(_wish(), 10.0)
			var w := _wish()
			if t and w.length() > 0.6 and _gap(t) > 3.6 and w.normalized().dot(_to(t)) > 0.7:
				buffer("stinger")
			else:
				_heavy_hold = 0.0
	if _heavy_hold >= 0.0:
		_heavy_hold += dt
		if not Input.is_action_pressed("heavy"):
			buffer("heavy")
			_heavy_hold = -1.0
		elif _heavy_hold > 0.19:
			buffer("launch")
			_heavy_hold = -1.0
	if Input.is_action_just_pressed("lock"):
		toggle_lock()


func toggle_lock() -> void:
	if Game.camera.lock:
		Game.camera.lock = null
		return
	Game.camera.lock = pick_target(-Game.camera.basis_flat().z, 20.0)
	if Game.camera.lock:
		Sfx.play("ui")


func _take(a: String) -> bool:
	if _buf == a:
		_buf = ""
		return true
	return false


# --- main loop -----------------------------------------------------------------
func _physics_process(dt: float) -> void:
	_read_input(dt)
	st += dt
	_tick_timers(dt)
	match state:
		S.MOVE: _st_move(dt)
		S.ATTACK: _st_attack(dt)
		S.DODGE: _st_dodge(dt)
		S.GUARD: _st_guard(dt)
		S.HURT: _st_hurt(dt)
		S.SKILL: _st_skill(dt)
		S.FLASK: _st_flask(dt)
		S.DEAD, S.SCRIPTED: _vel = _vel.move_toward(Vector3.ZERO, 30.0 * dt)
	# Integrate
	if is_on_floor() and _vy <= 0.0:
		_vy = -1.0
		_air_dodge = true
		if _was_air:
			_was_air = false
			Sfx.play("land", -6.0)
			Game.fx.burst(global_position, Color(0.4, 0.36, 0.32), 5, 2.5, 1.2, 0.3)
	else:
		_was_air = true
		_vy = maxf(_vy - GRAVITY * dt, -32.0)        # the same while attacking: a jump lasts as long either way
	if _lunge_t > 0.0:
		_lunge_t -= dt
		velocity = _lunge
	else:
		velocity = _vel
	velocity += _separation()
	if not Game.set_active("grave"): velocity *= drag
	velocity += drift
	drift = Vector3.ZERO
	if root_t > 0.0 and state != S.DODGE: velocity = Vector3.ZERO
	velocity.y = _vy
	move_and_slide()
	# A plunge falls half a metre per frame and can end up wedged inside the floor slab.
	if global_position.y < -0.05 and Game.main and Game.main.world and Game.main.world.solid_ground(global_position):
		global_position.y = 0.0
		_vy = -1.0
	model.rotation.y = lerp_angle(model.rotation.y, face, 1.0 - exp(-24.0 * dt))


func _separation() -> Vector3:
	if state == S.DODGE:
		return Vector3.ZERO
	var push := Vector3.ZERO
	for f in Game.foes:
		var d := global_position - f.global_position
		if absf(d.y) > 1.5: continue
		d.y = 0.0
		var need := f.radius + 0.5
		if d.length() < need and d.length() > 0.01:
			push += d.normalized() * (need - d.length()) * 9.0
	return push.limit_length(6.0)


func _tick_timers(dt: float) -> void:
	_iframes = maxf(0.0, _iframes - dt)
	root_t = maxf(0.0, root_t - dt)
	_chain_t = maxf(0.0, _chain_t - dt)
	_riposte_t = maxf(0.0, _riposte_t - dt)
	_crit_t = maxf(0.0, _crit_t - dt)
	_charge_t = maxf(0.0, _charge_t - dt)
	_ready_t = maxf(0.0, _ready_t - dt)
	_haven_t = HAVEN_TIME if in_hazard else maxf(0.0, _haven_t - dt)
	if state != S.DEAD and _haven(): heal(Game.stats.hp * 0.01 * dt, false)
	if is_on_floor() and state != S.ATTACK: _air_hits = 0
	if _chain_t <= 0.0 and state != S.ATTACK:
		_chain = {"L": "", "H": ""}
	for i in 2:
		cds[i] = maxf(0.0, cds[i] - dt)
	_stam_wait -= dt
	if _stam_wait <= 0.0 and state != S.GUARD:
		stamina = minf(Game.stats.stamina, stamina + 48.0 * (1.0 if Game.set_active("grave") else regen) * dt)
	_combo_t -= dt
	if _combo_t <= 0.0:
		combo = 0
	if style > 0.0:
		style = maxf(0.0, style - (9.0 + style * 0.055) * dt * (1.0 if _combo_t > 0.0 else 3.0))
	if _warlord_t > 0.0:
		_warlord_t -= dt
		if _warlord_t <= 0.0: _warlord = 0
	if ember_t > 0.0:
		ember_t -= dt
		gauge = 100.0 * maxf(ember_t, 0.0) / ember_time()
		if randf() < dt * 30.0:
			Game.fx.burst(global_position + Vector3(randf_range(-0.4, 0.4), randf_range(0.2, 1.8), randf_range(-0.4, 0.4)), Color(1.0, 0.4, 0.1), 1, 1.0, 1.5, 0.5, Vector3.UP, 30.0, -4.0)
		if ember_t <= 0.0:
			Sfx.play("fire", -4.0)


func _set_state(s: S) -> void:
	state = s
	st = 0.0
	if s != S.ATTACK and s != S.SKILL and model.trail:
		model.trail.active = false


func _st_move(dt: float) -> void:
	if _try_actions(true, true):
		return
	var w := _wish()
	var spd: float = 7.0 * (1.0 + Game.stats.move) * (1.15 if ember_t > 0.0 else 1.0)
	_vel = _vel.move_toward(w * spd, (60.0 if w.length() > 0.1 else 45.0) * dt * (0.5 if airborne() else 1.0))
	if airborne():
		if model.anim.current_animation not in ["Jump_Start", "Jump_Idle"] or not model.anim.is_playing():
			model.loop("Jump_Idle")
		if w.length() > 0.2: face = atan2(w.x, w.z)
	elif _vel.length() > 0.8:
		var lock := Game.camera.lock if Game.camera else null
		if lock and _gap(lock) < 9.0:
			var to := _to(lock)
			face = atan2(to.x, to.z)
			var side := _vel.normalized().dot(to.cross(Vector3.UP))
			var fwd := _vel.normalized().dot(to)
			if fwd < -0.5: model.loop("Walking_Backwards", 2.2)
			elif absf(side) > 0.7: model.loop("Running_Strafe_Right" if side > 0.0 else "Running_Strafe_Left", 1.1)
			else: model.loop("Running_A", 1.15)
		else:
			face = atan2(_vel.x, _vel.z)
			model.loop("Running_A", clampf(_vel.length() / 6.0, 0.6, 1.5))
		_step_t -= dt * _vel.length()
		if _step_t <= 0.0:
			_step_t = 2.4
			_footfall()
	else:
		model.loop("2H_Melee_Idle" if in_combat() and Game.weapon_class() == "great" else "Idle")


func _footfall() -> void:
	var on: String = Game.main.world.underfoot(global_position) if Game.main and Game.main.world else "stone"
	Sfx.variant("step_%s" % on, STEPS, STEP_VOL)


## Shared action router. attack=can start attacks, evade=can dodge/guard/jump.
func _try_actions(attack: bool, evade: bool) -> bool:
	if evade:
		if _buf == "dodge":
			if (is_on_floor() or _air_dodge) and (stamina > 4.0 or _free_dodge()):
				_buf = ""
				_dodge()
				return true
			elif stamina <= 4.0:
				_buf = ""
				Sfx.play("deny", -6.0)
		if is_on_floor() and (_take("guard") or (state == S.MOVE and control and not calm and Input.is_action_pressed("guard") and stamina > 5.0 and _buf == "")):
			_guard()
			return true
		if _buf == "jump" and is_on_floor():
			_buf = ""
			_jump()
			return true
	if _take("swap"):
		swap_weapon()
	if _buf == "ember" and gauge >= 100.0 and ember_t <= 0.0:
		_buf = ""
		_ember_form()
		return true
	if not attack:
		return false
	for i in 2:
		if _buf == "skill%d" % (i + 1):
			_buf = ""
			if _use_skill(i):
				return true
	if _buf == "flask" and is_on_floor():
		_buf = ""
		if flasks > 0 and hp < Game.stats.hp:
			_set_state(S.FLASK)
			_heal_pending = 1.0
			model.play("Use_Item", 1.9)
			return true
		Sfx.play("deny", -6.0)
	if _buf in ["light", "heavy", "launch", "stinger"]:
		var a := _buf
		_buf = ""
		_attack_from(a)
		return true
	return false


# --- attacks -------------------------------------------------------------------
func _attack_from(a: String) -> void:
	var id := ""
	if airborne():
		id = "plunge" if a != "light" else (_chain.L if _chain.L.begins_with("A") else "A1")
	elif a == "light":
		var stunned := pick_target(_wish(), 7.0)
		if _riposte_t > 0.0 and stunned and stunned.vulnerable():
			id = "riposte"
			_riposte_t = 0.0
		elif state == S.DODGE:
			id = "dash"
		else:
			id = _chain.L if _chain.L != "" and not _chain.L.begins_with("A") else "L1"
	elif a == "heavy":
		id = _chain.H if _chain.H != "" and _chain.H != "plunge" else "H1"
	else:
		id = a
	if not Moves.has(Game.weapon_class(), id):   # chain carried over from a longer moveset by a mid-combo swap
		id = "sweep"
	start_move(id)


func start_move(id: String) -> void:
	move = Moves.fetch(Game.weapon_class(), id)
	move_id = id
	if not move.air: _air_hits = 0
	_set_state(S.ATTACK)
	_at = move.f
	_hit_i = 0
	_land_hit = false
	_chain = {"L": "", "H": ""}
	var spd := _atk_speed()
	model.play(move.a, move.s * spd, 0.07, move.f)
	model.trail.active = true
	var w := _wish()
	var t := pick_target(w, 5.0 + move.lunge)
	if t:
		var to := _to(t)
		face = atan2(to.x, to.z)
		var gap := _gap(t) - 1.1
		var tth: float = maxf(absf((move.hits[0] - move.f) / (move.s * spd)), 0.05)
		if gap > 0.1 and move.lunge > 0.0:
			_lunge = to * (minf(gap, move.lunge) / tth)
			_lunge_t = tth
	else:
		if w.length() > 0.2: face = atan2(w.x, w.z)
		var f := Vector3(sin(face), 0, cos(face))
		_lunge = f * minf(move.lunge, 1.2) * 5.0
		_lunge_t = 0.12 if move.lunge > 0.0 else 0.0
	if id == "stinger":
		_lunge_t = maxf(_lunge_t, 0.12)
		Game.camera.kick(5.0)
	_vel = Vector3.ZERO
	if id == "plunge":
		_vy = minf(_vy, 5.0)
	Sfx.play("swing_heavy" if move.heavy else "swing%d" % randi_range(1, 3), -5.0)


func _atk_speed() -> float:
	return 1.0 + Game.stats.haste + (0.15 if ember_t > 0.0 else 0.0)


func _st_attack(dt: float) -> void:
	var spd: float = move.s * _atk_speed()
	var dirn := signf(spd)
	if move_id == "plunge" and not _land_hit:
		# Hang on the wind-up pose, dive, strike on landing.
		if st > 0.13: _vy = -30.0
		_at = minf(_at + spd * dt, 0.6)
		if _at >= 0.6: model.anim.speed_scale = 0.0
		if is_on_floor() and st > 0.1 or st > 1.5:
			_land_hit = true
			model.anim.speed_scale = 1.0
			_at = move.hits[0]
			model.play(move.a, spd, 0.02, _at)
		else:
			if _buf == "dodge" and _air_dodge: _try_actions(false, true)
			return
	else:
		_at += spd * dt
	while _hit_i < move.hits.size() and (_at - move.hits[_hit_i]) * dirn >= 0.0:
		_strike()
		_hit_i += 1
	_vel = _vel.move_toward(Vector3.ZERO, 40.0 * dt)
	var can_cancel: bool = (_at - move.c) * dirn >= 0.0
	var in_startup: bool = _hit_i == 0 and st < 0.05
	if can_cancel:
		_chain = {"L": move.L, "H": move.H}
		_chain_t = 0.5
		if _try_actions(true, true): return
		if _wish().length() > 0.5 and (_at - lerpf(move.c, move.e, 0.45)) * dirn >= 0.0:
			_end_attack()
			return
	elif not in_startup and _buf in ["dodge", "guard", "swap", "ember"]:
		if _try_actions(false, true): return      # defensive cancels are always available: DMC, not Souls
	elif _hit_i > 0 and _buf == "jump" and combo > 0:
		if _try_actions(false, true): return      # jump-cancel on hit
	if (_at - move.e) * dirn >= 0.0:
		_end_attack()


func _end_attack() -> void:
	model.anim.speed_scale = 1.0
	_set_state(S.MOVE)


func _strike() -> void:
	var fwd := Vector3(sin(face), 0, cos(face))
	var any := false
	var reach: float = move.r
	var cos_arc := cos(deg_to_rad(move.arc * 0.5))
	if move_id == "launch" and Game.has_power("gravity"):
		reach = 7.0
		cos_arc = -1.0
		Game.fx.ring(global_position, 7.0, Color(0.6, 0.3, 1.0))
	var before := mini(_air_hits, 10)
	var list := Game.foes.duplicate()
	for f: Foe in list:
		var d := f.global_position - global_position
		if absf(d.y) > 2.6 + (1.5 if move.air else 0.0): continue
		d.y = 0.0
		if d.length() - f.radius > reach: continue
		if d.length() > 0.7 and fwd.dot(d.normalized()) < cos_arc: continue
		any = true
		var kb: Vector3 = (d.normalized() if d.length() > 0.1 else fwd) * move.kb
		if reach > move.r: kb = -d * 1.6
		deal(f, move.dmg, {"id": move_id, "kb": kb, "up": move.up, "pz": move.pz, "heavy": move.heavy})
	if Game.main: Game.main.world_strike(global_position, fwd, reach, cos_arc)
	if move.ring > 0.0:
		Game.fx.ring(global_position + fwd * 0.8, move.ring, Color(1.0, 0.6, 0.25))
		Game.fx.burst(global_position + fwd, Color(0.8, 0.5, 0.3), 14, 8.0, 1.4, 0.4, Vector3.UP, 80.0, 16.0)
		Game.camera.jolt(0.28)
		Sfx.play("explode", -9.0, 0.1, 1.3)
	if move.fin and _hit_i == move.hits.size() - 1 and Game.has_power("wave"):
		_shoot_wave(1.2, 0.0)
	if move_id == "plunge" and Game.set_active("sky", 5):
		Game.fx.ring(global_position, 6.0, Color(0.7, 0.9, 1.0))
		area(global_position, 6.0, 2.5 + 0.25 * before, {"id": "shockwave", "proc": true, "pz": 30.0, "kbf": 8.0})
	if move_id == "plunge": _air_hits = 0
	if any:
		Game.hitstop(0.085 if move.heavy or move.fin else 0.035)
		Game.camera.jolt(0.2 if move.heavy or move.fin else 0.08)
		if move.heavy: Game.camera.kick(2.5)
		Game.vibrate(28 if move.heavy else 10)
		if move_id == "launch" and Input.is_action_pressed("heavy"):
			_vy = 10.6
			_was_air = true


## Central outgoing-damage path. mult is relative to weapon damage.
func deal(f: Foe, mult: float, o: Dictionary) -> float:
	if not is_instance_valid(f) or not f.alive:
		return 0.0
	var s := Game.stats
	var dmg: float = s.damage * mult * randf_range(0.94, 1.06)
	if o.get("skill", false): dmg *= 1.0 + s.skill_dmg
	if ember_t > 0.0: dmg *= 1.3
	if _warlord > 0: dmg *= 1.0 + 0.06 * _warlord
	if Game.set_active("dusk"): dmg *= 1.0 + 0.05 * rank()
	var aloft: bool = not o.get("proc", false) and (airborne() or (state == S.ATTACK and move.air))
	if aloft and Game.set_active("sky"): dmg *= 1.4
	if Game.has_power("berserk"): dmg *= 1.0 + 0.5 * (1.0 - hp / s.hp)
	if _empower > 0.0 and not o.get("proc", false):
		dmg *= 1.0 + _empower
		_empower = 0.0
		Game.fx.ring(f.global_position, 2.4, Color(1, 0.8, 0.4))
	var crit: bool = o.get("crit", false) or _crit_t > 0.0 or randf() < s.crit
	if crit: dmg *= 1.0 + s.crit_dmg
	dmg *= 1.0 + s.fire * 0.5
	var done := f.take_hit(dmg, crit, o)
	if done <= 0.0:
		return 0.0
	if s.fire > 0.0: f.ignite(dmg * minf(s.fire, 1.5) * 0.5)
	var ls: float = s.lifesteal + (0.02 if ember_t > 0.0 else 0.0)
	# Weapons outgrow health on deep floors; without a ceiling a few swings there would refill the bar.
	if ls > 0.0: heal(minf(minf(done, f.max_hp) * ls, s.hp * LEECH_MAX), false)
	if aloft: _air_hits += 1
	if not o.get("proc", false):
		add_style(o.get("id", "?"), 9.0 + mult * 5.0)
		if crit and Game.has_power("chain"): _chain_lightning(f)
	return done


func add_style(id: String, amount: float) -> void:
	combo += 1
	_combo_t = 2.6
	Game.profile.best_combo = maxi(Game.profile.best_combo, combo)
	# Repeating the same move is worth far less: variety drives the rank.
	var fresh := 1.0
	for r in _recent:
		if r == id: fresh *= 0.55
	_recent.push_back(id)
	if _recent.size() > 6: _recent.pop_front()
	var before := rank()
	style = minf(style + amount * fresh, 900.0)
	if ember_t <= 0.0:
		gauge = minf(100.0, gauge + (0.9 + amount * fresh * 0.045) * (1.0 + Game.stats.gauge) * (1.5 if Game.set_active("cinder") else 1.0))
	if rank() > before and rank() >= 5 and _ready_t <= 0.0 and Game.set_active("dusk", 5):
		_ready_t = READY_EVERY
		cds = [0.0, 0.0]
		Game.hud.number(global_position + Vector3.UP * 2.4, "SKILLS READY", Color(0.75, 0.6, 1.0), 1.0)
	if rank() > before and rank() >= 3:
		Sfx.play("upgrade", -12.0, 0.0, 0.8 + rank() * 0.1)


func pick_target(dir: Vector3, maxd: float) -> Foe:
	if Game.camera and is_instance_valid(Game.camera.lock) and Game.camera.lock.alive and _gap(Game.camera.lock) < maxd + 4.0:
		return Game.camera.lock
	var best: Foe = null
	var bs := 1e9
	var d := dir.normalized() if dir.length() > 0.3 else Vector3(sin(face), 0, cos(face))
	for f in Game.foes:
		var g := _gap(f)
		if g > maxd: continue
		var sc := g - 3.2 * d.dot(_to(f)) * (1.4 if dir.length() > 0.3 else 0.8)
		if sc < bs:
			bs = sc
			best = f
	return best


func _to(f: Node3D) -> Vector3:
	var d := f.global_position - global_position
	d.y = 0.0
	return d.normalized()


func _gap(f: Foe) -> float:
	var d := f.global_position - global_position
	d.y = 0.0
	return d.length() - f.radius


func swap_weapon() -> void:
	var o := "weapon2" if Game.profile.active == "weapon1" else "weapon1"
	if not Game.profile.equip.has(o): return
	Game.profile.active = o
	Game.recompute()
	Sfx.play("chain", -10.0, 0.05, 1.3)
	Game.fx.burst(model.hand_r.global_position, Color(1, 0.8, 0.5), 8, 4.0)
	if combo > 0:
		add_style("swap" + o, 14.0)
		if Game.has_power("swap"): _empower = 0.9


# --- defence -------------------------------------------------------------------
func _jump() -> void:
	root_t = 0.0
	_set_state(S.MOVE)
	_vy = 11.0
	_was_air = true
	global_position.y += 0.03
	model.play("Jump_Start", 1.6, 0.06, 0.12)
	Sfx.play("jump", -8.0)


func _dodge() -> void:
	root_t = 0.0
	var w := _wish()
	_dodge_dir = w.normalized() if w.length() > 0.2 else -Vector3(sin(face), 0, cos(face))
	if not _free_dodge(): stamina = maxf(0.0, stamina - DODGE_COST)
	_stam_wait = 0.55
	if airborne():
		_air_dodge = false
		_vy = 2.5
	_iframes = 0.3
	_perfect_done = false
	_heavy_hold = -1.0
	_lunge_t = 0.0
	model.anim.speed_scale = 1.0
	_set_state(S.DODGE)
	if w.length() > 0.2:
		face = atan2(_dodge_dir.x, _dodge_dir.z)
		model.play("Dodge_Forward", 1.05, 0.04)
	else:
		model.play("Dodge_Backward", 1.05, 0.04)
	Sfx.play("dodge", -6.0)
	Game.fx.burst(global_position + Vector3.UP * 0.3, Color(0.5, 0.4, 0.35), 6, 3.0, 1.2, 0.3)


func _st_dodge(dt: float) -> void:
	_vel = _dodge_dir * lerpf(17.0, 5.0, clampf(st / 0.36, 0.0, 1.0)) * (1.0 + Game.stats.move * 0.5)
	if st > 0.2 and _buf in ["light", "heavy", "launch", "stinger", "skill1", "skill2", "guard", "jump"]:
		if _try_actions(true, true): return
	if st > 0.3 and _buf == "dodge" and _try_actions(false, true): return
	if st > 0.38:
		_set_state(S.MOVE)
		_vel = _dodge_dir * 5.0


func _guard() -> void:
	_heavy_hold = -1.0
	_lunge_t = 0.0
	model.anim.speed_scale = 1.0
	_set_state(S.GUARD)
	model.play("Block", 2.2, 0.04)


func _st_guard(dt: float) -> void:
	_vel = _vel.move_toward(_wish() * 2.6, 40.0 * dt)
	var t := pick_target(Vector3.ZERO, 8.0)
	if t:
		face = atan2(_to(t).x, _to(t).z)
	if st > 0.15 and model.anim.current_animation == "Block": model.loop("Blocking")
	if _buf != "" and _buf != "guard" and st > 0.08 and _try_actions(true, _buf != "guard"): return
	if _buf == "guard": # re-tap refreshes the perfect window, at a stamina price that stops mashing
		_buf = ""
		if st > _parry_window() + 0.08 and stamina > 12.0:
			stamina -= 9.0
			st = 0.0
	if not Input.is_action_pressed("guard") and st > 0.22:
		_set_state(S.MOVE)


## Returns "dodged" | "parried" | "blocked" | "hit".
func take_hit(dmg: float, from: Vector3, o: Dictionary) -> String:
	var r := _resolve_hit(dmg, from, o)
	Game.count(r)
	return r


func _resolve_hit(dmg: float, from: Vector3, o: Dictionary) -> String:
	if state == S.DEAD or state == S.SCRIPTED or god and not o.get("force", false):
		return "dodged"
	var foe: Foe = o.get("foe")
	var wave: bool = o.get("wave", false) and state == S.DODGE      # a wave is jumped, not dodged
	if state == S.DODGE and _iframes > 0.0 and not wave:
		if not _perfect_done and st < PERFECT_DODGE:
			_perfect_dodge()
		return "dodged"
	if _iframes > 0.0 and not wave:
		return "dodged"
	var to := from - global_position
	to.y = 0.0
	var fwd := Vector3(sin(face), 0, cos(face))
	if state == S.GUARD and not o.get("red", false) and (to.length() < 0.5 or fwd.dot(to.normalized()) > -0.2):
		if st < _parry_window():
			_perfect_guard(foe)
			return "parried"
		dmg *= Game.armor_mult(o.get("level", 1)) * _ward(false)
		stamina -= dmg * 0.75 * minf(1.0, 500.0 / Game.stats.hp) + 8.0      # deep floors deal thousands; stamina stays in the hundreds
		_stam_wait = 0.9
		model.play("Block_Hit", 1.6, 0.03)
		Sfx.play("block", -3.0)
		Game.fx.hit(global_position + Vector3.UP * 1.2 + fwd * 0.6, Color(1, 0.8, 0.5), false)
		Game.camera.shake(0.2)
		_vel = -fwd * 5.0
		if stamina <= 0.0:
			stamina = 0.0
			Sfx.play("break")
			Game.hud.number(global_position + Vector3.UP * 2.2, "GUARD BROKEN", Color(1, 0.4, 0.3), 1.1)
			_set_state(S.HURT)
			_iframes = 0.2
			model.play("Hit_B", 0.8, 0.05)
			return "blocked"
		if not Game.set_active("vanguard", 5): _damage(dmg * 0.12)
		return "blocked"
	var share: bool = o.get("share", false)
	dmg *= _ward(share)
	if share:       # a share of health passes armour by
		Game.count("hazard", dmg)
		_charge()
	else: dmg *= Game.armor_mult(o.get("level", 1))
	_damage(dmg)
	Sfx.play("hurt", -2.0)
	Game.fx.hit(global_position + Vector3.UP * 1.1, Color(1.0, 0.15, 0.1), true)
	Game.camera.shake(0.5)
	Game.vibrate(45)
	Game.hud.hurt_flash()
	model.flash(Color(1, 0.2, 0.1, 0.8))
	if not Game.set_active("dusk", 5): style *= 0.55
	combo = 0
	if state in [S.DEAD, S.SCRIPTED]:
		return "hit"
	if ember_t <= 0.0 and not (state == S.SKILL and _skill == "storm") and not _unbowed() and not (share and Game.set_active("grave")):
		_lunge_t = 0.0
		model.anim.speed_scale = 1.0
		_set_state(S.HURT)
		_iframes = 0.5
		_vel = -to.normalized() * (8.0 if o.get("red", false) else 4.5)
		model.play("Hit_A", 1.5, 0.04)
	else:
		_iframes = 0.35
	return "hit"


func _damage(d: float) -> void:
	hp -= d
	Game.count("dmg", d)
	if hp <= 0.0:
		if deathless:
			hp = 1.0
			knock_down(-Vector3(sin(face), 0, cos(face)) * 4.0)
			floored.emit()
			return
		if Game.has_power("undying") and not _undying_used:
			_undying_used = true
			hp = Game.stats.hp * 0.35
			_iframes = 1.5
			Game.fx.explosion(global_position, 6.0)
			Game.hud.banner("LAST COAL", Color(1, 0.55, 0.2))
			return
		hp = 0.0
		_die()


## Room hazards that wear the hero down: no stagger, no dodging it. Returns the health lost.
func sap(share: float) -> float:
	if god or state in [S.DEAD, S.SCRIPTED]: return 0.0
	var lost: float = Game.stats.hp * share * _ward(true)
	Game.count("hazard", lost)
	_damage(lost)
	_charge()
	return lost


## Stormglass drinks in a hazard's bite or a narrow escape, and gives it back with the next skill.
func _charge() -> void:
	if _charged or _charge_t > 0.0 or not Game.set_active("glass", 5): return
	_charged = true
	_charge_t = CHARGE_EVERY
	Sfx.play("zap", -8.0)
	Game.fx.ring(global_position, 2.4, Color(0.6, 0.8, 1.0))


## Dragged across the floor to a point.
func haul(to: Vector3, t: float) -> void:
	if god or state == S.DEAD: return
	var d := to - global_position
	d.y = 0.0
	_lunge = d / t
	_lunge_t = t


func root(t: float) -> void:
	if god or state == S.DEAD or Game.set_active("grave"): return
	root_t = maxf(root_t, t)


## Thrown to the ground with speed v, there for `lie` seconds, then up again with a share of health back.
func knock_down(v: Vector3, lie := 1.1, back := 0.45) -> void:
	_set_state(S.SCRIPTED)
	_lunge_t = 0.0
	_heavy_hold = -1.0
	_buf = ""
	_vel = v
	ember_t = 0.0
	model.anim.speed_scale = 1.0
	model.play("Death_A", 1.4, 0.05)
	Sfx.play("land", 0.0, 0.05, 0.7)
	while state == S.SCRIPTED and st < 0.55 + lie: await get_tree().physics_frame
	if state != S.SCRIPTED: return
	model.play("Death_A", -1.1, 0.05)
	while state == S.SCRIPTED and st < 1.3 + lie: await get_tree().physics_frame
	if state != S.SCRIPTED: return
	hp = maxf(hp, Game.stats.hp * back)
	stamina = Game.stats.stamina
	_iframes = 1.4
	_set_state(S.MOVE)


func _die() -> void:
	_set_state(S.DEAD)
	ember_t = 0.0
	model.anim.speed_scale = 1.0
	model.play("Death_B", 1.0, 0.05)
	Sfx.play("death")
	Game.camera.lock = null
	died.emit()


func _perfect_dodge() -> void:
	_perfect_done = true
	_iframes = maxf(_iframes, 0.5)
	Game.slow_foes(1.7)
	stamina = minf(Game.stats.stamina, stamina + 35.0)
	add_style("perfect_dodge", 45.0)
	Sfx.play("perfect_dodge", 0.0)
	Game.hud.banner("EMBER TIME", Color(0.55, 0.8, 1.0))
	Game.hud.slow_tint(1.7)
	Game.fx.ring(global_position, 5.0, Color(0.4, 0.7, 1.0), 0.6)
	Game.camera.kick(8.0)
	Game.vibrate(20)
	if Game.set_active("storm"): _crit_t = maxf(_crit_t, 5.0)
	_charge()
	if Game.has_power("dodge_nova"): area(global_position, 5.0, 2.2, {"id": "nova", "proc": true, "pz": 30.0, "kbf": 8.0})


func _perfect_guard(foe: Foe) -> void:
	stamina = minf(Game.stats.stamina, stamina + 30.0)
	_iframes = 0.35
	_riposte_t = 2.2
	add_style("parry", 55.0)
	gauge = minf(100.0, gauge + 8.0) if ember_t <= 0.0 else gauge
	Sfx.play("parry")
	Game.hitstop(0.12)
	Game.camera.shake(0.5)
	Game.camera.kick(-6.0)
	Game.vibrate(35)
	var p := global_position + Vector3(sin(face), 1.2, cos(face))
	Game.fx.hit(p, Color(1.0, 0.85, 0.4), true)
	Game.fx.ring(global_position, 3.0, Color(1.0, 0.8, 0.4))
	Game.hud.banner("PERFECT GUARD", Color(1.0, 0.82, 0.4))
	model.play("Block_Attack", 2.0, 0.03, 0.25)
	if is_instance_valid(foe): foe.parried()
	if Game.has_power("parry_heal"):
		heal(Game.stats.hp * 0.12)
		if ember_t <= 0.0: gauge = minf(100.0, gauge + 15.0)
	if Game.set_active("vanguard"):
		area(global_position, 6.0, 2.5, {"id": "nova", "proc": true, "pz": 40.0, "kbf": 6.0})
		_empower = 1.0


func _st_hurt(dt: float) -> void:
	_vel = _vel.move_toward(Vector3.ZERO, 24.0 * dt)
	if st > 0.18 and _buf == "dodge" and _try_actions(false, true): return
	if st > (0.75 if stamina <= 0.0 else 0.36): _set_state(S.MOVE)


func _st_flask(dt: float) -> void:
	_vel = _vel.move_toward(_wish() * 2.4, 40.0 * dt)
	if _heal_pending > 0.0 and st > 0.42:
		_heal_pending = 0.0
		flasks -= 1
		heal(Game.stats.hp * 0.45)
		Sfx.play("heal")
		Game.fx.burst(global_position + Vector3.UP, Color(1.0, 0.7, 0.25), 18, 3.0, 1.4, 0.7, Vector3.UP, 60.0, -3.0)
	if _buf == "dodge" and _try_actions(false, true): return
	if st > 0.72: _set_state(S.MOVE)


func heal(n: float, show := true) -> void:
	var b := hp
	hp = minf(Game.stats.hp, hp + n)
	Game.count("heal" if show else "leech", hp - b)
	if show and hp - b >= 1.0:
		Game.hud.number(global_position + Vector3.UP * 2.2, "+" + Loot.short(hp - b), Color(0.45, 1.0, 0.5), 1.0)


# --- skills ----------------------------------------------------------------------
func _ember_form() -> void:
	ember_t = ember_time()
	_iframes = 0.6
	_set_state(S.MOVE)
	Sfx.play("ignite")
	Game.hitstop(0.15)
	Game.camera.jolt(0.5)
	Game.fx.explosion(global_position, 7.0)
	Game.hud.banner("EMBER ASCENDANT", Color(1.0, 0.5, 0.15))
	model.play("Cheer", 1.8)
	area(global_position, 7.0, 1.5, {"id": "ember", "pz": 60.0, "kbf": 10.0})
	if Game.set_active("cinder", 5):
		for f: Foe in Game.foes:       # alight first, so that those it kills explode
			if _gap(f) < 8.0: f.ignite(Game.stats.damage * 0.8)
		area(global_position, 8.0, 3.0, {"id": "ember", "proc": true, "pz": 20.0, "kbf": 6.0})


func _skill_mult(id: String) -> float:
	return Skills.ACTIVE[id].dmg * Skills.rank_mult(Game.profile.skills.get(id, 1)) * _skill_x


func _use_skill(i: int) -> bool:
	var id: String = Game.profile.slots[i]
	if id == "" or cds[i] > 0.0 or Game.profile.skills.get(id, 0) < 1:
		Sfx.play("deny", -8.0)
		return false
	_skill_foe = pick_target(_wish(), 16.0)
	if id == "blink" and _skill_foe == null:
		Sfx.play("deny", -8.0)
		return false
	cds[i] = Skills.ACTIVE[id].cd * (1.0 - Game.stats.cdr)
	Game.train(id, Skills.ACTIVE[id].cd)
	_skill = id
	_skill_i = 0
	_skill_x = 2.0 if _charged else 1.0
	_set_state(S.SKILL)
	_vel = Vector3.ZERO
	if _skill_foe:
		var to := _to(_skill_foe)
		face = atan2(to.x, to.z)
	match id:
		"wave": model.play("2H_Melee_Attack_Slice", 1.6, 0.06, 0.1)
		"nova": model.play("Spellcast_Raise", 1.6, 0.06, 0.1)
		"hook": model.play("Throw", 1.9, 0.06, 0.35)
		"storm": model.loop("2H_Melee_Attack_Spinning", 1.7)
		"meteor": model.play("Spellcast_Raise", 1.3, 0.06)
		"blink":
			Game.fx.burst(global_position + Vector3.UP, Color(0.5, 0.45, 0.5), 20, 4.0, 2.0, 0.5)
			var b := _skill_foe.global_position + _to(_skill_foe) * (_skill_foe.radius + 1.2)
			if Game.main == null or Game.main.walkable(b): global_position = Vector3(b.x, maxf(global_position.y, _skill_foe.global_position.y), b.z)
			reset_physics_interpolation()
			_vy = 1.0
			var to := _to(_skill_foe)
			face = atan2(to.x, to.z)
			model.rotation.y = face
			model.play("1H_Melee_Attack_Slice_Horizontal", 1.5, 0.02, 0.1)
			_iframes = 0.35
			Sfx.play("perfect_dodge", -6.0, 0.05, 1.5)
	model.trail.active = id in ["wave", "storm", "blink"]
	if _charged: _discharge()
	return true


func _st_skill(dt: float) -> void:
	var done := 0.5
	match _skill:
		"wave":
			if _step(0.16):
				var n := 3 if Game.profile.skills.wave >= 5 else 1
				for k in n: _shoot_wave(_skill_mult("wave"), (k - (n - 1) * 0.5) * 0.3)
			done = 0.36
		"nova":
			if _step(0.2):
				Game.fx.explosion(global_position, 6.5)
				Sfx.play("explode")
				Game.camera.jolt(0.38)
				area(global_position, 6.5, _skill_mult("nova"), {"id": "nova", "skill": true, "pz": 45.0, "kbf": 11.0, "burn": true})
			done = 0.5
		"hook":
			if _step(0.14): _hook()
			done = 0.38
		"storm":
			_vel = _vel.move_toward(_wish() * 6.5, 60.0 * dt)
			face += dt * 20.0
			if st > 0.12 + _skill_i * 0.16:
				_skill_i += 1
				area(global_position, 3.6, _skill_mult("storm"), {"id": "storm", "skill": true, "pz": 9.0, "kbf": -2.5})
				Sfx.play("swing%d" % randi_range(1, 3), -8.0)
			if st > 0.3 and _buf == "dodge" and _try_actions(false, true): return
			done = 2.0
		"meteor":
			if _step(0.3): _meteor()
			done = 0.6
		"blink":
			if _step(0.1) and is_instance_valid(_skill_foe):
				deal(_skill_foe, _skill_mult("blink"), {"id": "blink", "skill": true, "crit": true, "pz": 40.0, "heavy": true, "kb": _to(_skill_foe) * 2.0})
				Game.hitstop(0.07)
			done = 0.34
	if _skill != "storm":
		_vel = Vector3.ZERO
		if _skill_i > 0 and st > done * 0.7 and _try_actions(true, true): return
	if st >= done:
		_set_state(S.MOVE)


func _step(t: float) -> bool:
	if _skill_i == 0 and st >= t:
		_skill_i = 1
		return true
	return false


func area(pos: Vector3, r: float, mult: float, o: Dictionary) -> int:
	var n := 0
	if o.get("proc", false):
		Game.fx.explosion(pos, r)
		Sfx.play_at("explode", pos, -6.0)
	for f: Foe in Game.foes.duplicate():
		var d := f.global_position - pos
		d.y = 0.0
		if d.length() - f.radius < r:
			var oo := o.duplicate()
			oo["kb"] = d.normalized() * o.get("kbf", 4.0)
			deal(f, mult, oo)
			if o.get("burn", false): f.ignite(Game.stats.damage * 0.8)
			n += 1
	if n > 0 and not o.get("proc", false):
		Game.hitstop(0.05)
	return n


func _shoot_wave(mult: float, angle: float) -> void:
	var dir := Vector3(sin(face + angle), 0, cos(face + angle))
	Projectile.spawn(get_parent(), global_position + Vector3.UP * 1.0 + dir * 0.8, dir * 19.0, {"friendly": true, "mult": mult, "kind": "wave", "life": 0.95, "radius": 1.7})
	Sfx.play("fire", -4.0)


func _hook() -> void:
	Sfx.play("chain", -2.0)
	var fwd := Vector3(sin(face), 0, cos(face))
	var list := Game.foes.filter(func(f: Foe) -> bool: return _gap(f) < 14.0 and _to(f).dot(fwd) > 0.55)
	list.sort_custom(func(a: Foe, b: Foe) -> bool: return _gap(a) < _gap(b))
	var n := 0
	for f: Foe in list.slice(0, 3):
		Game.fx.burst(f.global_position + Vector3.UP, Color(1.0, 0.7, 0.3), 8, 4.0)
		deal(f, _skill_mult("hook"), {"id": "hook", "skill": true, "pz": 30.0, "heavy": true, "kb": Vector3.ZERO})
		if not f.alive: continue
		if f.heavy_body():
			if n == 0:
				_lunge = _to(f) * maxf(0.0, _gap(f) - 1.0) / 0.18
				_lunge_t = 0.18
		else:
			f.yank(global_position + fwd * 1.8)
		n += 1


func _meteor() -> void:
	var pos := global_position + Vector3(sin(face), 0, cos(face)) * 6.0
	if is_instance_valid(_skill_foe): pos = _skill_foe.global_position
	pos.y = 0.0
	var mult := _skill_mult("meteor")
	Game.fx.telegraph(pos, 5.0, 0.8, Color(1.0, 0.6, 0.2))
	Projectile.spawn(get_parent(), pos + Vector3(6, 22, 4), Vector3(-6, -22, -4) / 0.8, {"friendly": true, "kind": "meteor", "life": 0.8, "mult": mult, "radius": 5.0, "ghost": true})
	Sfx.play("fire")


func _chain_lightning(src: Foe) -> void:
	var n := 0
	for f: Foe in Game.foes.duplicate():
		if f != src and n < 3 and f.global_position.distance_to(src.global_position) < 7.0:
			Game.fx.burst(f.global_position + Vector3.UP * 1.2, Color(0.5, 0.7, 1.0), 10, 7.0, 1.0, 0.25)
			deal(f, 0.45, {"id": "chain", "proc": true, "pz": 4.0, "crit": false})
			n += 1
	if n > 0: Sfx.play("zap", -8.0)


func _discharge() -> void:
	_charged = false
	var near := Game.foes.filter(func(f: Foe) -> bool: return _gap(f) < 12.0)
	near.sort_custom(func(a: Foe, b: Foe) -> bool: return _gap(a) < _gap(b))
	for f: Foe in near.slice(0, 4):
		RoomHazard.bolt(get_parent(), f.global_position)
		Game.fx.explosion(f.global_position, 1.6, Color(0.5, 0.72, 1.0))
		deal(f, 1.5, {"id": "bolt", "proc": true, "pz": 14.0})
	Sfx.play("zap", -2.0)


func on_kill(f: Foe) -> void:
	if _free_dodge(): _crit_t = minf(10.0, _crit_t + 1.5)
	add_style("kill_" + f.kind, 12.0)
	for id: String in Skills.PASSIVE: Game.train(id, Skills.KILL_XP)
	if Game.set_active("warlord"):
		_warlord = mini(10, _warlord + 1)
		_warlord_t = 8.0
	var burning := f.burning()
	var p := f.global_position
	if (Game.has_power("corpse") and randf() < 0.35) or (burning and Game.set_active("cinder")):
		get_tree().create_timer(0.12).timeout.connect(func() -> void:
			if is_inside_tree(): area(p, 4.0, 1.5, {"id": "corpse", "proc": true, "pz": 16.0, "kbf": 6.0}))


func teleport(p: Vector3, yaw: float) -> void:
	global_position = p
	face = yaw
	model.rotation.y = yaw
	_vel = Vector3.ZERO
	_vy = 0.0
	_lunge_t = 0.0
	root_t = 0.0
	drag = 1.0
	regen = 1.0
	in_hazard = false
	_set_state(S.MOVE)
	reset_physics_interpolation()


func buffs() -> Array:
	var b := []
	if _crit_t > 0.0: b.append(["Stormdancer", _crit_t / (10.0 if Game.set_active("storm", 5) else 5.0), Color(0.5, 0.75, 1.0)])
	if _warlord > 0: b.append(["Warlord x%d" % _warlord, _warlord_t / 8.0, Color(1.0, 0.5, 0.3)])
	if _haven(): b.append(["Gravewalker", _haven_t / HAVEN_TIME, Color(0.72, 0.85, 0.55)])
	if _charged: b.append(["Charged", 1.0, Color(0.6, 0.8, 1.0)])
	if _air_hits > 0 and Game.set_active("sky", 5): b.append(["Plunge +%d%%" % (25 * mini(_air_hits, 10)), 1.0, Color(0.7, 0.9, 1.0)])
	if _empower > 0.0: b.append(["Empowered", 1.0, Color(1.0, 0.8, 0.4)])
	if _riposte_t > 0.0: b.append(["Riposte ready", _riposte_t / 2.2, Color(1.0, 0.85, 0.4)])
	return b

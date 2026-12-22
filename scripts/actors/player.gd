class_name Player
extends CharacterBody3D
## The Ember Knight. Fast melee combat: light/heavy combo trees, dash strike,
## dodge with i-frames (perfect dodge = slow-mo), block, parry into riposte,
## lock-on and a cooldown skill.

enum State { MOVE, ATTACK, DODGE, BLOCK, STAGGER, DEAD }

const GRAVITY := 24.0
const TURN_SPEED := 16.0
const ACCEL := 40.0
const BLOCK_MOVE_MULT := 0.35
const LOCK_RANGE := 18.0
const AUTO_AIM_RANGE := 5.5
const AUTO_AIM_ANGLE := 75.0
const STAMINA_DELAY := 0.5
const HIT_INVULN := 0.35
const STAGGER_TIME := 0.3
const GUARD_BREAK_TIME := 0.9
const COMBO_RESET := 2.0
const RADIUS := 0.4

var state: int = State.MOVE
var stats: Dictionary = {}
var hp := 100.0
var stamina := 100.0
var camera_rig: Node3D = null
var lock_target: Node3D = null
var facing := Vector3(0, 0, -1)
var rng := RandomNumberGenerator.new()

# Attack state
var current_move := ""
var move_data: Dictionary = {}
var attack_time := 0.0
var attack_phase := 0  # 0 windup, 1 active, 2 recovery
var skill_cooldown := 0.0
var combo_count := 0
var combo_timer := 0.0

# Input buffer
var buffered := ""
var buffer_timer := 0.0
## Tests can drive the player without real input.
var test_move := Vector2.ZERO
var test_block := false

# Defense state
var dodge_time := 0.0
var dodge_dir := Vector3.ZERO
var since_dodge := 99.0
var perfect_dodge_used := false
var block_time := 0.0
var riposte_timer := 0.0
var stagger_time := 0.0
var invuln_timer := 0.0
var stamina_delay := 0.0

# Visuals
var visual: Node3D
var body_mat: StandardMaterial3D
var weapon_pivot: Node3D
var weapon_mat: StandardMaterial3D
var shield: MeshInstance3D
var _swing_tween: Tween
var _spinning := false


func _ready() -> void:
	add_to_group("player")
	collision_layer = 2
	collision_mask = 1
	rng.randomize()
	_build_visuals()
	refresh_stats(true)
	Events.stats_changed.connect(func() -> void: refresh_stats(false))


func refresh_stats(full_heal: bool = false) -> void:
	var old_max := float(stats.get("max_hp", 0.0))
	stats = GameState.player_stats()
	var max_hp := float(stats["max_hp"])
	if full_heal:
		hp = max_hp
		stamina = float(stats["max_stamina"])
	else:
		hp = minf(max_hp, hp + maxf(0.0, max_hp - old_max))
		stamina = minf(stamina, float(stats["max_stamina"]))
	_update_weapon_color()


func max_hp() -> float:
	return float(stats.get("max_hp", 100.0))


func max_stamina() -> float:
	return float(stats.get("max_stamina", 100.0))


func is_alive() -> bool:
	return state != State.DEAD


func is_invulnerable() -> bool:
	return state == State.DODGE and dodge_time >= AttackData.DODGE_IFRAME_START and dodge_time <= AttackData.DODGE_IFRAME_END


## Queue an action press ("light", "heavy", "dodge", "skill").
func queue_input(kind: String) -> void:
	buffered = kind
	buffer_timer = AttackData.INPUT_BUFFER


# ------------------------------------------------------------------ loop

func _physics_process(delta: float) -> void:
	if state == State.DEAD:
		velocity.x = 0.0
		velocity.z = 0.0
		_apply_gravity(delta)
		move_and_slide()
		return
	_read_input()
	_tick_timers(delta)
	_validate_lock()
	match state:
		State.MOVE:
			_state_move(delta)
		State.ATTACK:
			_state_attack(delta)
		State.DODGE:
			_state_dodge(delta)
		State.BLOCK:
			_state_block(delta)
		State.STAGGER:
			_state_stagger(delta)
	_apply_gravity(delta)
	move_and_slide()
	_update_visual(delta)
	GameState.style.tick(delta)


func _read_input() -> void:
	if Input.is_action_just_pressed("attack_light"):
		queue_input("light")
	if Input.is_action_just_pressed("attack_heavy"):
		queue_input("heavy")
	if Input.is_action_just_pressed("dodge"):
		queue_input("dodge")
	if Input.is_action_just_pressed("skill"):
		queue_input("skill")
	if Input.is_action_just_pressed("lock_on"):
		toggle_lock()
	if Input.is_action_just_pressed("lock_next"):
		cycle_lock()


func _block_held() -> bool:
	return test_block or Input.is_action_pressed("block")


func _tick_timers(delta: float) -> void:
	buffer_timer -= delta
	if buffer_timer <= 0.0:
		buffered = ""
	skill_cooldown = maxf(0.0, skill_cooldown - delta)
	riposte_timer = maxf(0.0, riposte_timer - delta)
	invuln_timer = maxf(0.0, invuln_timer - delta)
	since_dodge += delta
	combo_timer -= delta
	if combo_timer <= 0.0:
		combo_count = 0
	stamina_delay -= delta
	if stamina_delay <= 0.0 and state != State.ATTACK and state != State.DODGE:
		var regen := float(stats.get("stamina_regen", 35.0))
		if state == State.BLOCK:
			regen *= 0.3
		stamina = minf(max_stamina(), stamina + regen * delta)


func get_move_input() -> Vector3:
	var v := test_move
	if v == Vector2.ZERO:
		v = Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	if v.length() < 0.05:
		return Vector3.ZERO
	var b := camera_rig.global_transform.basis if camera_rig else Basis.IDENTITY
	var forward := Vector3(-b.z.x, 0.0, -b.z.z).normalized()
	var right := Vector3(b.x.x, 0.0, b.x.z).normalized()
	var dir := right * v.x - forward * v.y
	return dir.limit_length(1.0)


func _state_move(delta: float) -> void:
	var dir := get_move_input()
	var speed := float(stats.get("move_speed", 6.5))
	_accelerate(dir * speed, delta)
	if lock_target:
		_face_toward(lock_target.global_position)
	elif dir.length() > 0.1:
		facing = dir.normalized()
	if _block_held():
		_enter_block()
		return
	_consume_buffer_idle()


func _consume_buffer_idle() -> void:
	match buffered:
		"light":
			_clear_buffer()
			if riposte_timer > 0.0:
				start_attack("riposte")
			elif since_dodge < AttackData.DASH_ATTACK_WINDOW:
				start_attack("dash_strike")
			else:
				start_attack("light_1")
		"heavy":
			_clear_buffer()
			start_attack("riposte" if riposte_timer > 0.0 else "heavy_1")
		"dodge":
			_clear_buffer()
			start_dodge()
		"skill":
			_clear_buffer()
			if skill_cooldown <= 0.0:
				start_attack("ember_nova")
			else:
				Events.toast("Ember Nova recharging", Color(1, 0.6, 0.3))


func _clear_buffer() -> void:
	buffered = ""
	buffer_timer = 0.0


# ------------------------------------------------------------------ attacks

func start_attack(id: String) -> bool:
	var m := AttackData.get_move(id)
	if m.is_empty():
		return false
	var cost := float(m.get("stamina", 0.0))
	if cost > 0.0 and stamina <= 0.0:
		Events.toast("Out of stamina", Color(1, 0.9, 0.3))
		state = State.MOVE
		return false
	stamina = maxf(0.0, stamina - cost)
	stamina_delay = STAMINA_DELAY
	state = State.ATTACK
	current_move = id
	move_data = m
	attack_time = 0.0
	attack_phase = 0
	if id == "riposte":
		riposte_timer = 0.0
	if m.has("cooldown"):
		skill_cooldown = float(m["cooldown"])
	_aim_attack()
	_play_swing(m)
	return true


func _aim_attack() -> void:
	if lock_target:
		_face_toward(lock_target.global_position, true)
		return
	var dir := get_move_input()
	var aim := dir.normalized() if dir.length() > 0.1 else facing
	var best: Node3D = null
	var best_d := INF
	for e in get_tree().get_nodes_in_group("enemies"):
		var n := e as Node3D
		if n == null or not n.has_method("is_alive") or not n.is_alive():
			continue
		var d := global_position.distance_to(n.global_position)
		if d < AUTO_AIM_RANGE and d < best_d and CombatMath.in_arc(global_position, aim, n.global_position, AUTO_AIM_RANGE, AUTO_AIM_ANGLE * 2.0):
			best = n
			best_d = d
	if best:
		_face_toward(best.global_position, true)
	else:
		facing = aim


func _state_attack(delta: float) -> void:
	var spd := float(stats.get("attack_speed", 1.0))
	attack_time += delta * spd
	var windup := float(move_data["windup"])
	var active := float(move_data["active"])
	var recovery := float(move_data["recovery"])
	# Lunge forward during windup and active frames, stop short of the target.
	var lunge := float(move_data.get("lunge", 0.0))
	if attack_time < windup + active and lunge > 0.0:
		var close := _nearest_enemy_distance_ahead() < 1.4
		var k := 1.0 - attack_time / (windup + active)
		var v := Vector3.ZERO if close else facing * lunge * k
		velocity.x = v.x
		velocity.z = v.z
	else:
		_accelerate(Vector3.ZERO, delta)
	if attack_phase == 0 and attack_time >= windup:
		attack_phase = 1
		_apply_hits()
	if attack_phase == 1 and attack_time >= windup + active:
		attack_phase = 2
	if attack_phase == 2:
		# Cancels: dodge any time in recovery, combo follow-ups if the tree allows.
		if buffered == "dodge":
			_clear_buffer()
			start_dodge()
			return
		if buffered == "light" or buffered == "heavy":
			var nxt := AttackData.next_move(current_move, buffered)
			if nxt != "":
				_clear_buffer()
				start_attack(nxt)
				return
	if attack_time >= windup + active + recovery:
		state = State.MOVE
		current_move = ""
		move_data = {}


func _nearest_enemy_distance_ahead() -> float:
	var best := INF
	for e in get_tree().get_nodes_in_group("enemies"):
		var n := e as Node3D
		if n and CombatMath.in_arc(global_position, facing, n.global_position, 3.0, 60.0):
			best = minf(best, global_position.distance_to(n.global_position))
	return best


func _apply_hits() -> void:
	var m := move_data
	var reach := float(m["reach"])
	var arc := float(m["arc"])
	var landed := 0
	for e in get_tree().get_nodes_in_group("enemies"):
		var n := e as Node3D
		if n == null or not n.is_alive():
			continue
		var r := float(n.get("radius")) if n.get("radius") != null else 0.5
		if CombatMath.in_arc(global_position, facing, n.global_position, reach + r, arc):
			var hit := CombatMath.roll_hit(stats, float(m["damage"]), rng, bool(m.get("force_crit", false)))
			n.take_damage(float(hit["amount"]), float(m["poise"]), bool(hit["crit"]), self)
			hp = minf(max_hp(), hp + float(stats.get("life_on_hit", 0.0)))
			GameState.style.register_hit(current_move, float(m["style"]))
			Events.hit_landed.emit(n, float(hit["amount"]), bool(hit["crit"]))
			landed += 1
	# Attacks also bat enemy projectiles back.
	for p in get_tree().get_nodes_in_group("enemy_projectiles"):
		var pn := p as Node3D
		if pn and CombatMath.in_arc(global_position + Vector3.UP, facing, pn.global_position, reach + 0.5, arc):
			pn.reflect(self)
			GameState.style.register_event(25.0)
	if landed > 0:
		combo_count += landed
		combo_timer = COMBO_RESET
		GameState.hitstop(0.04 + 0.015 * minf(landed, 4))
		Events.camera_shake.emit(float(m.get("shake", 0.08)) + 0.04 * landed)
	elif m.has("shake"):
		Events.camera_shake.emit(float(m["shake"]) * 0.5)


# ------------------------------------------------------------------ defense

func start_dodge() -> void:
	if stamina <= 0.0:
		Events.toast("Out of stamina", Color(1, 0.9, 0.3))
		state = State.MOVE
		return
	stamina = maxf(0.0, stamina - AttackData.DODGE_STAMINA)
	stamina_delay = STAMINA_DELAY
	var dir := get_move_input()
	dodge_dir = dir.normalized() if dir.length() > 0.1 else -facing
	if dir.length() > 0.1 and not lock_target:
		facing = dodge_dir
	state = State.DODGE
	dodge_time = 0.0
	perfect_dodge_used = false
	current_move = ""
	_reset_weapon_pose()
	var t := create_tween()
	t.tween_property(visual, "scale", Vector3(1.15, 0.6, 1.15), 0.08)
	t.tween_property(visual, "scale", Vector3.ONE, 0.3)


func _state_dodge(delta: float) -> void:
	dodge_time += delta
	var k := 1.0 - dodge_time / AttackData.DODGE_DURATION
	var v := dodge_dir * AttackData.DODGE_SPEED * sqrt(maxf(k, 0.0))
	velocity.x = v.x
	velocity.z = v.z
	# Light attack in the back half of a dodge becomes a Dash Strike.
	if buffered == "light" and dodge_time > AttackData.DODGE_DURATION * 0.45:
		_clear_buffer()
		since_dodge = 0.0
		start_attack("dash_strike")
		return
	if dodge_time >= AttackData.DODGE_DURATION:
		state = State.MOVE
		since_dodge = 0.0


func _enter_block() -> void:
	state = State.BLOCK
	block_time = 0.0
	_reset_weapon_pose()
	shield.visible = true


func _state_block(delta: float) -> void:
	block_time += delta
	var dir := get_move_input()
	_accelerate(dir * float(stats.get("move_speed", 6.5)) * BLOCK_MOVE_MULT, delta)
	if lock_target:
		_face_toward(lock_target.global_position)
	elif dir.length() > 0.1:
		facing = facing.slerp(dir.normalized(), clampf(delta * 6.0, 0.0, 1.0)).normalized()
	if not _block_held():
		shield.visible = false
		state = State.MOVE
		return
	if buffered != "":
		shield.visible = false
		state = State.MOVE
		_consume_buffer_idle()


func _state_stagger(delta: float) -> void:
	stagger_time -= delta
	_accelerate(Vector3.ZERO, delta * 0.5)
	if stagger_time <= 0.0:
		state = State.MOVE


func _stagger(duration: float) -> void:
	state = State.STAGGER
	stagger_time = duration
	current_move = ""
	shield.visible = false
	_reset_weapon_pose()


## Called by enemies and projectiles. Returns "hit", "blocked", "parried",
## "dodged" or "immune".
func take_hit(amount: float, attacker: Node3D = null, unblockable: bool = false) -> String:
	if state == State.DEAD:
		return "immune"
	if is_invulnerable():
		if not perfect_dodge_used:
			perfect_dodge_used = true
			GameState.style.register_event(40.0)
			GameState.slowmo(0.35, 0.4)
			Events.perfect_dodge.emit()
		return "dodged"
	if invuln_timer > 0.0:
		return "immune"
	var from_front := attacker == null or CombatMath.in_arc(global_position, facing, attacker.global_position, 999.0, 160.0)
	if state == State.BLOCK and from_front and not unblockable:
		if block_time <= AttackData.PARRY_WINDOW:
			riposte_timer = AttackData.RIPOSTE_WINDOW
			GameState.style.register_event(60.0)
			GameState.hitstop(0.12)
			Events.camera_shake.emit(0.3)
			Events.parry_success.emit()
			if attacker and attacker.has_method("on_parried"):
				attacker.on_parried(self)
			return "parried"
		stamina -= amount * AttackData.BLOCK_STAMINA_PER_DAMAGE
		stamina_delay = STAMINA_DELAY
		if stamina <= 0.0:
			stamina = 0.0
			Events.toast("Guard broken!", Color(1, 0.4, 0.3))
			_apply_damage(amount * 0.6)
			if state != State.DEAD:
				_stagger(GUARD_BREAK_TIME)
		else:
			_apply_damage(amount * AttackData.BLOCK_DAMAGE_TAKEN)
		return "blocked"
	_apply_damage(CombatMath.mitigate(amount, float(stats.get("damage_reduction", 0.0))))
	GameState.style.take_damage()
	invuln_timer = HIT_INVULN
	if state != State.DEAD:
		_stagger(STAGGER_TIME)
		if attacker:
			var away := global_position - attacker.global_position
			away.y = 0.0
			velocity += away.normalized() * 5.0
	return "hit"


func _apply_damage(d: float) -> void:
	hp -= d
	Events.player_damaged.emit(d)
	Events.camera_shake.emit(0.25)
	_flash(Color(1, 0.1, 0.1))
	if hp <= 0.0:
		hp = 0.0
		die()


func heal(amount: float) -> void:
	hp = minf(max_hp(), hp + amount)


func die() -> void:
	state = State.DEAD
	lock_target = null
	shield.visible = false
	var t := create_tween()
	t.tween_property(visual, "rotation:x", deg_to_rad(-85.0), 0.6).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	Events.player_died.emit()


func respawn(at: Vector3) -> void:
	global_position = at
	velocity = Vector3.ZERO
	visual.rotation = Vector3.ZERO
	refresh_stats(true)
	state = State.MOVE
	invuln_timer = 2.0
	riposte_timer = 0.0
	skill_cooldown = 0.0
	Events.player_respawned.emit()


# ------------------------------------------------------------------ lock-on

func toggle_lock() -> void:
	if lock_target:
		lock_target = null
	else:
		lock_target = _find_lock_target(null)


func cycle_lock() -> void:
	if lock_target == null:
		lock_target = _find_lock_target(null)
		return
	var nxt := _find_lock_target(lock_target)
	if nxt:
		lock_target = nxt


func _find_lock_target(exclude: Node3D) -> Node3D:
	var cam_fwd := facing
	if camera_rig:
		var b := camera_rig.global_transform.basis
		cam_fwd = Vector3(-b.z.x, 0.0, -b.z.z).normalized()
	var best: Node3D = null
	var best_score := INF
	for e in get_tree().get_nodes_in_group("enemies"):
		var n := e as Node3D
		if n == null or n == exclude or not n.is_alive():
			continue
		var to := n.global_position - global_position
		to.y = 0.0
		var d := to.length()
		if d > LOCK_RANGE:
			continue
		var angle := rad_to_deg(cam_fwd.angle_to(to.normalized())) if d > 0.1 else 0.0
		var score := d + angle * 0.08
		if score < best_score:
			best_score = score
			best = n
	return best


func _validate_lock() -> void:
	if lock_target == null:
		return
	if not is_instance_valid(lock_target) or not lock_target.is_alive() or global_position.distance_to(lock_target.global_position) > LOCK_RANGE * 1.3:
		lock_target = _find_lock_target(null)


# ------------------------------------------------------------------ helpers

func _accelerate(target_vel: Vector3, delta: float) -> void:
	var h := Vector3(velocity.x, 0.0, velocity.z).move_toward(target_vel, ACCEL * delta)
	velocity.x = h.x
	velocity.z = h.z


func _apply_gravity(delta: float) -> void:
	if not is_on_floor():
		velocity.y -= GRAVITY * delta
	else:
		velocity.y = -0.5


func _face_toward(p: Vector3, snap: bool = false) -> void:
	var to := p - global_position
	to.y = 0.0
	if to.length() > 0.05:
		facing = to.normalized()
	if snap:
		_update_visual(1.0)


# ------------------------------------------------------------------ visuals

func _build_visuals() -> void:
	var col := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = RADIUS
	cap.height = 1.8
	col.shape = cap
	col.position = Vector3(0, 0.9, 0)
	add_child(col)

	visual = Node3D.new()
	add_child(visual)
	body_mat = Visuals.mat(Color(0.25, 0.26, 0.3), Color.BLACK, 0.0, 0.6, 0.4)
	var body := Visuals.capsule(0.38, 1.7, body_mat)
	body.position = Vector3(0, 0.85, 0)
	visual.add_child(body)
	var visor := Visuals.box(Vector3(0.36, 0.08, 0.1), Visuals.mat(Color(1, 0.5, 0.1), Color(1, 0.45, 0.05), 3.0))
	visor.position = Vector3(0, 1.48, -0.32)
	visual.add_child(visor)
	var pauldron := Visuals.box(Vector3(0.95, 0.18, 0.4), Visuals.mat(Color(0.35, 0.3, 0.28), Color.BLACK, 0.0, 0.7, 0.5))
	pauldron.position = Vector3(0, 1.3, 0)
	visual.add_child(pauldron)

	weapon_pivot = Node3D.new()
	weapon_pivot.position = Vector3(0.45, 1.1, -0.1)
	visual.add_child(weapon_pivot)
	weapon_mat = Visuals.mat(Color(0.8, 0.8, 0.85), Color(0.8, 0.8, 0.8), 0.6, 0.8, 0.3)
	var blade := Visuals.box(Vector3(0.07, 0.12, 1.35), weapon_mat)
	blade.position = Vector3(0, 0, -0.8)
	weapon_pivot.add_child(blade)
	var guard := Visuals.box(Vector3(0.3, 0.08, 0.08), Visuals.mat(Color(0.4, 0.3, 0.15)))
	guard.position = Vector3(0, 0, -0.1)
	weapon_pivot.add_child(guard)
	_reset_weapon_pose()

	shield = Visuals.box(Vector3(0.8, 1.0, 0.08), Visuals.unshaded(Color(0.4, 0.8, 1.0), 0.35))
	shield.position = Vector3(0, 1.0, -0.6)
	shield.visible = false
	visual.add_child(shield)


func _update_weapon_color() -> void:
	if weapon_mat == null:
		return
	var w: Item = GameState.inventory.equipped.get(Item.Slot.WEAPON)
	var c := w.color() if w else Color(0.8, 0.8, 0.8)
	weapon_mat.emission = c
	weapon_mat.emission_energy_multiplier = 0.6 + 0.4 * float(w.rarity if w else 0)


func _update_visual(delta: float) -> void:
	if visual == null:
		return
	var target_yaw := atan2(-facing.x, -facing.z)
	if not _spinning:
		visual.rotation.y = lerp_angle(visual.rotation.y, target_yaw, clampf(TURN_SPEED * delta, 0.0, 1.0))
	if body_mat:
		var glow := riposte_timer > 0.0
		body_mat.emission_enabled = glow
		if glow:
			body_mat.emission = Color(1.0, 0.8, 0.2)
			body_mat.emission_energy_multiplier = 1.5


func _flash(c: Color) -> void:
	if body_mat == null:
		return
	body_mat.emission_enabled = true
	body_mat.emission = c
	body_mat.emission_energy_multiplier = 2.0
	var t := create_tween()
	t.tween_interval(0.1)
	t.tween_callback(func() -> void: body_mat.emission_enabled = false)


func _reset_weapon_pose() -> void:
	if _swing_tween and _swing_tween.is_valid():
		_swing_tween.kill()
	_spinning = false
	if weapon_pivot:
		weapon_pivot.rotation = Vector3(deg_to_rad(-20.0), deg_to_rad(25.0), 0.0)
		weapon_pivot.position = Vector3(0.45, 1.1, -0.1)
	if visual:
		visual.scale = Vector3.ONE


## Procedural swing so each move reads differently with placeholder art.
func _play_swing(m: Dictionary) -> void:
	_reset_weapon_pose()
	var spd := float(stats.get("attack_speed", 1.0))
	var w := float(m["windup"]) / spd
	var a := float(m["active"]) / spd
	var r := float(m["recovery"]) / spd
	_swing_tween = create_tween()
	var p := weapon_pivot
	match str(m.get("swing", "right")):
		"right":
			_swing_tween.tween_property(p, "rotation", Vector3(deg_to_rad(-5), deg_to_rad(95), 0), w)
			_swing_tween.tween_property(p, "rotation", Vector3(deg_to_rad(-5), deg_to_rad(-95), 0), a)
		"left":
			_swing_tween.tween_property(p, "rotation", Vector3(deg_to_rad(-5), deg_to_rad(-95), 0), w)
			_swing_tween.tween_property(p, "rotation", Vector3(deg_to_rad(-5), deg_to_rad(95), 0), a)
		"thrust":
			_swing_tween.tween_property(p, "position", Vector3(0.3, 1.1, 0.4), w)
			_swing_tween.parallel().tween_property(p, "rotation", Vector3.ZERO, w)
			_swing_tween.tween_property(p, "position", Vector3(0.2, 1.1, -0.7), a)
		"overhead":
			_swing_tween.tween_property(p, "rotation", Vector3(deg_to_rad(95), 0, 0), w)
			_swing_tween.tween_property(p, "rotation", Vector3(deg_to_rad(-60), 0, 0), a)
		"rising":
			_swing_tween.tween_property(p, "rotation", Vector3(deg_to_rad(-60), 0, 0), w)
			_swing_tween.tween_property(p, "rotation", Vector3(deg_to_rad(110), 0, 0), a)
		"spin":
			_swing_tween.tween_property(p, "rotation", Vector3(0, deg_to_rad(90), 0), w)
			var start_yaw := visual.rotation.y
			_swing_tween.tween_callback(func() -> void: _spinning = true)
			_swing_tween.tween_method(func(v: float) -> void: visual.rotation.y = v, start_yaw, start_yaw - TAU, a)
			_swing_tween.tween_callback(func() -> void: _spinning = false)
	_swing_tween.tween_interval(r * 0.4)
	_swing_tween.tween_property(p, "rotation", Vector3(deg_to_rad(-20), deg_to_rad(25), 0), r * 0.6)
	_swing_tween.parallel().tween_property(p, "position", Vector3(0.45, 1.1, -0.1), r * 0.6)

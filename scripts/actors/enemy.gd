class_name Enemy
extends CharacterBody3D
## Generic mob driven by an archetype from EnemyArchetypes.
## Readable telegraphs: red glow = blockable, white glow = unblockable (dodge it).

enum State { SPAWNING, CHASE, WINDUP, ACTIVE, RECOVER, STAGGER, DEAD }

const GRAVITY := 24.0
const SPAWN_TIME := 0.7
const ACTIVE_TIME := 0.18
const MAX_ATTACKERS := 3
const SEPARATION_RADIUS := 1.3

var type_id := "husk"
var def: Dictionary = {}
var display_name := ""
var wave := 1
var elite := false
var boss := false
var elite_affix := ""
var max_hp := 40.0
var hp := 40.0
var damage := 8.0
var speed := 3.5
var poise_max := 20.0
var poise := 20.0
var radius := 0.5
var size_scale := 1.0

var state: int = State.SPAWNING
var state_time := 0.0
var attack_cd := 1.0
var stagger_duration := 0.6
var unblockable_attack := false
var has_hit := false
var lunge_vel := Vector3.ZERO
var strafe_sign := 1.0
var facing := Vector3(0, 0, 1)
var target: Node3D = null
var rng := RandomNumberGenerator.new()

var visual: Node3D
var body_mat: StandardMaterial3D
var hp_label: Label3D
var _flash_until := 0


## Configure before adding to the tree.
func setup(id: String, wave_number: int, is_elite: bool = false, is_boss: bool = false) -> void:
	type_id = id
	def = EnemyArchetypes.get_type(id).duplicate()
	wave = wave_number
	elite = is_elite or is_boss
	boss = is_boss
	rng.randomize()
	max_hp = float(def["hp"]) * CombatMath.wave_hp_mult(wave)
	damage = float(def["damage"]) * CombatMath.wave_damage_mult(wave)
	speed = float(def["speed"])
	poise_max = float(def["poise"])
	size_scale = float(def["scale"])
	display_name = str(def["name"])
	if elite:
		elite_affix = EnemyArchetypes.ELITE_AFFIXES[rng.randi_range(0, EnemyArchetypes.ELITE_AFFIXES.size() - 1)]
		max_hp *= 3.0
		damage *= 1.35
		size_scale *= 1.2
		display_name = "%s %s" % [elite_affix, display_name]
		match elite_affix:
			"Blazing":
				damage *= 1.3
			"Ironhide":
				poise_max *= 2.0
				max_hp *= 1.3
			"Swift":
				speed *= 1.35
	if boss:
		max_hp *= 5.0
		damage *= 1.3
		poise_max *= 2.0
		size_scale *= 1.35
		display_name = "Warden of Cinders"
	hp = max_hp
	poise = poise_max
	radius = 0.45 * size_scale
	strafe_sign = 1.0 if rng.randf() < 0.5 else -1.0
	attack_cd = rng.randf_range(0.6, 1.4)


func _ready() -> void:
	if def.is_empty():
		setup(type_id, wave)
	add_to_group("enemies")
	collision_layer = 4
	collision_mask = 1
	_build_visuals()
	visual.scale = Vector3.ONE * 0.01
	create_tween().tween_property(visual, "scale", Vector3.ONE, SPAWN_TIME).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func is_alive() -> bool:
	return state != State.DEAD


func behavior() -> String:
	return str(def.get("behavior", "melee"))


func _physics_process(delta: float) -> void:
	if state == State.DEAD:
		return
	if target == null or not is_instance_valid(target):
		target = get_tree().get_first_node_in_group("player") as Node3D
	state_time += delta
	attack_cd -= delta
	var desired := Vector3.ZERO
	match state:
		State.SPAWNING:
			if state_time >= SPAWN_TIME:
				_set_state(State.CHASE)
		State.CHASE:
			desired = _chase()
		State.WINDUP:
			_track_target(delta, 0.6)
			if state_time >= _windup_time():
				_set_state(State.ACTIVE)
				_begin_attack()
		State.ACTIVE:
			_active(delta)
			if state_time >= ACTIVE_TIME:
				lunge_vel = Vector3.ZERO
				_set_state(State.RECOVER)
		State.RECOVER:
			if state_time >= float(def["recovery"]):
				_set_state(State.CHASE)
		State.STAGGER:
			if state_time >= stagger_duration:
				_set_state(State.CHASE)
	desired += _separation() * 2.0
	var h := Vector3(velocity.x, 0, velocity.z)
	if state == State.ACTIVE and lunge_vel != Vector3.ZERO:
		h = lunge_vel
	else:
		h = h.move_toward(desired, 30.0 * delta)
	velocity.x = h.x
	velocity.z = h.z
	if not is_on_floor():
		velocity.y -= GRAVITY * delta
	else:
		velocity.y = -0.5
	move_and_slide()
	_update_visual(delta)


func _set_state(s: int) -> void:
	state = s
	state_time = 0.0
	if s != State.WINDUP and body_mat:
		if Time.get_ticks_msec() > _flash_until:
			_set_glow(Color.BLACK, 0.0)


func _windup_time() -> float:
	var w := float(def["windup"])
	if elite_affix == "Swift":
		w *= 0.8
	return w


func _player_alive() -> bool:
	return target != null and target.has_method("is_alive") and target.is_alive()


func _chase() -> Vector3:
	if not _player_alive():
		return Vector3.ZERO
	var to := target.global_position - global_position
	to.y = 0.0
	var dist := to.length()
	var dir := to.normalized() if dist > 0.01 else Vector3.ZERO
	facing = dir if dir != Vector3.ZERO else facing
	var reach := float(def["reach"])
	var move := Vector3.ZERO
	if behavior() == "ranged":
		var pref := float(def.get("preferred_range", 9.0))
		if dist > pref + 2.0:
			move = dir * speed
		elif dist < pref - 3.0:
			move = -dir * speed
		else:
			move = dir.cross(Vector3.UP) * strafe_sign * speed * 0.6
	else:
		if dist > reach * 0.85:
			move = dir * speed
		else:
			move = dir.cross(Vector3.UP) * strafe_sign * speed * 0.3
	if attack_cd <= 0.0 and dist <= reach + 0.2:
		if _active_attackers() < MAX_ATTACKERS or behavior() == "ranged":
			_start_windup()
		else:
			attack_cd = 0.3
	return move


func _active_attackers() -> int:
	var n := 0
	for e in get_tree().get_nodes_in_group("enemies"):
		if e != self and (e.state == State.WINDUP or e.state == State.ACTIVE) and e.behavior() != "ranged":
			n += 1
	return n


func _start_windup() -> void:
	_set_state(State.WINDUP)
	has_hit = false
	unblockable_attack = behavior() == "heavy" and rng.randf() < 0.35 or (boss and rng.randf() < 0.5)
	if unblockable_attack:
		_set_glow(Color(1, 1, 1), 2.5)
	else:
		_set_glow(Color(1, 0.1, 0.05), 2.0)


func _track_target(delta: float, lock_fraction: float) -> void:
	# Track early in the windup, commit to the direction late so dodges work.
	if not _player_alive() or state_time > _windup_time() * lock_fraction:
		return
	var to := target.global_position - global_position
	to.y = 0.0
	if to.length() > 0.05:
		facing = facing.slerp(to.normalized(), clampf(delta * 8.0, 0.0, 1.0)).normalized()


func _begin_attack() -> void:
	attack_cd = float(def["cooldown"]) * (0.7 if elite_affix == "Swift" else 1.0) + rng.randf_range(0.0, 0.5)
	match behavior():
		"ranged":
			_fire_projectile()
		"lunger":
			lunge_vel = facing * float(def.get("lunge", 8.0))
		_:
			if behavior() == "heavy":
				Events.camera_shake.emit(0.2)
			_try_hit()


func _active(_delta: float) -> void:
	if behavior() == "lunger" and not has_hit:
		_try_hit()


func _try_hit() -> void:
	if has_hit or not _player_alive():
		return
	if CombatMath.in_arc(global_position, facing, target.global_position, float(def["reach"]) + 0.4, float(def["arc"])):
		has_hit = true
		var result: String = target.take_hit(damage, self, unblockable_attack)
		if result == "hit" and elite_affix == "Vampiric":
			hp = minf(max_hp, hp + damage * 0.5)
			_update_label()


func _fire_projectile() -> void:
	if not _player_alive():
		return
	var p := Projectile.new()
	p.damage = damage
	p.source = self
	get_parent().add_child(p)
	var from := global_position + Vector3(0, 1.2 * size_scale, 0) + facing * 0.6
	p.global_position = from
	var aim := (target.global_position + Vector3(0, 1.0, 0)) - from
	p.velocity = aim.normalized() * float(def.get("projectile_speed", 12.0))


func _separation() -> Vector3:
	var push := Vector3.ZERO
	for e in get_tree().get_nodes_in_group("enemies"):
		if e == self:
			continue
		var d: Vector3 = global_position - e.global_position
		d.y = 0.0
		var l := d.length()
		if l < SEPARATION_RADIUS and l > 0.001:
			push += d.normalized() * (SEPARATION_RADIUS - l)
	if target:
		var dp := global_position - target.global_position
		dp.y = 0.0
		if dp.length() < radius + 0.6 and dp.length() > 0.001:
			push += dp.normalized() * 1.5
	return push


# ------------------------------------------------------------------ damage

func take_damage(amount: float, poise_damage: float, crit: bool, _attacker: Node3D) -> void:
	if state == State.DEAD:
		return
	hp -= amount
	Visuals.damage_number(get_parent(), global_position + Vector3(0, 1.8 * size_scale, 0), amount, crit)
	_flash(Color(1, 1, 1))
	if hp <= 0.0:
		die()
		return
	poise -= poise_damage
	if poise <= 0.0:
		poise = poise_max
		_stagger(1.0 if behavior() == "heavy" else 0.6)
		if _attacker:
			var away := global_position - _attacker.global_position
			away.y = 0.0
			velocity += away.normalized() * (2.0 if behavior() == "heavy" else 5.0)
	_update_label()


func on_parried(_by: Node3D) -> void:
	_stagger(1.4)
	_flash(Color(1, 0.85, 0.2))
	Visuals.damage_number(get_parent(), global_position + Vector3(0, 2.0 * size_scale, 0), 0, false, Color(1, 0.85, 0.2))


func _stagger(duration: float) -> void:
	lunge_vel = Vector3.ZERO
	stagger_duration = duration
	_set_state(State.STAGGER)


func die() -> void:
	state = State.DEAD
	remove_from_group("enemies")
	collision_layer = 0
	var xp := int(def["xp"]) * (3 if elite else 1) * (5 if boss else 1)
	Events.enemy_killed.emit(self, xp)
	var t := create_tween()
	t.tween_property(visual, "scale", Vector3(1.3, 0.05, 1.3), 0.35).set_trans(Tween.TRANS_QUAD)
	t.tween_callback(queue_free)


# ------------------------------------------------------------------ visuals

func _build_visuals() -> void:
	var col := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = radius
	cap.height = 1.7 * size_scale
	col.shape = cap
	col.position = Vector3(0, 0.85 * size_scale, 0)
	add_child(col)
	visual = Node3D.new()
	add_child(visual)
	var c: Color = def["color"]
	body_mat = Visuals.mat(c, Color.BLACK, 0.0, 0.1, 0.8)
	var body := Visuals.capsule(0.42 * size_scale, 1.6 * size_scale, body_mat)
	body.position = Vector3(0, 0.8 * size_scale, 0)
	visual.add_child(body)
	var eye_color := Color(1, 0.3, 0.1) if behavior() != "ranged" else Color(0.8, 0.4, 1.0)
	var eyes := Visuals.box(Vector3(0.3, 0.07, 0.08) * size_scale, Visuals.mat(eye_color, eye_color, 3.0))
	eyes.position = Vector3(0, 1.35 * size_scale, 0.36 * size_scale)
	visual.add_child(eyes)
	match behavior():
		"heavy":
			var arm := Visuals.box(Vector3(0.35, 0.35, 1.1) * size_scale, Visuals.mat(c.darkened(0.3)))
			arm.position = Vector3(0.55, 0.9, 0.3) * size_scale
			visual.add_child(arm)
		"lunger":
			for side in [-1.0, 1.0]:
				var claw := Visuals.box(Vector3(0.06, 0.06, 0.6) * size_scale, Visuals.mat(Color(1, 0.7, 0.3), Color(1, 0.5, 0.1), 1.5))
				claw.position = Vector3(0.35 * side, 0.9, 0.4) * size_scale
				visual.add_child(claw)
		"ranged":
			var orb := Visuals.sphere(0.15 * size_scale, Visuals.mat(Color(0.9, 0.4, 1.0), Color(0.8, 0.3, 1.0), 3.0), 8)
			orb.position = Vector3(0.4, 1.3, 0.3) * size_scale
			visual.add_child(orb)
	if elite:
		var ring := Visuals.cylinder(0.9 * size_scale, 0.04, Visuals.unshaded(Color(1, 0.8, 0.2) if not boss else Color(1, 0.3, 0.1), 0.6))
		ring.position = Vector3(0, 0.05, 0)
		visual.add_child(ring)
	hp_label = Visuals.label("", Color(1, 0.85, 0.3) if elite else Color(1, 1, 1), 40 if not boss else 56)
	hp_label.position = Vector3(0, 2.1 * size_scale + 0.2, 0)
	add_child(hp_label)
	_update_label()


func _update_label() -> void:
	if hp_label == null:
		return
	var bars := 10
	var filled := clampi(ceili(hp / max_hp * bars), 0, bars)
	var bar := "[" + "#".repeat(filled) + "-".repeat(bars - filled) + "]"
	hp_label.text = (display_name + "\n" + bar) if elite else bar


func _update_visual(delta: float) -> void:
	var yaw := atan2(facing.x, facing.z)
	visual.rotation.y = lerp_angle(visual.rotation.y, yaw, clampf(delta * 10.0, 0.0, 1.0))
	if state == State.WINDUP:
		# Lean back during windup so the telegraph reads even without the glow.
		visual.rotation.x = lerpf(visual.rotation.x, deg_to_rad(-12.0), clampf(delta * 8.0, 0.0, 1.0))
	elif state == State.STAGGER:
		visual.rotation.x = lerpf(visual.rotation.x, deg_to_rad(-20.0), clampf(delta * 10.0, 0.0, 1.0))
	else:
		visual.rotation.x = lerpf(visual.rotation.x, 0.0, clampf(delta * 10.0, 0.0, 1.0))


func _set_glow(c: Color, energy: float) -> void:
	if body_mat == null:
		return
	body_mat.emission_enabled = energy > 0.0
	body_mat.emission = c
	body_mat.emission_energy_multiplier = energy


func _flash(c: Color) -> void:
	_flash_until = Time.get_ticks_msec() + 90
	_set_glow(c, 1.6)
	var t := create_tween()
	t.tween_interval(0.09)
	t.tween_callback(func() -> void:
		if state == State.WINDUP:
			_set_glow(Color(1, 1, 1) if unblockable_attack else Color(1, 0.1, 0.05), 2.0)
		else:
			_set_glow(Color.BLACK, 0.0))

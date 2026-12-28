class_name BossPart
extends Foe
## Something a boss puts into the room to be struck: a pillar it may hide in, a false copy, a bloom. It falls to a number of blows,
## however strong the hero is.

var owner_boss: Boss
var what := ""
var real := false               ## the pillar the boss is in
var blows := 3
var _t := 0.0
var _node: Node3D
var _shot := 0.0
var _aim := false
var _mm := {}


static func make(b: Boss, kind_of: String, hits: int) -> BossPart:
	var f := BossPart.new()
	f.owner_boss = b
	f.what = kind_of
	f.blows = hits
	f.kind = kind_of
	f.level = b.level
	f.data = {"name": "", "hp": 1.0, "dmg": 0.0, "speed": b.data.speed * 0.5, "poise": 1.0, "embers": 0, "scale": 1.0, "ranged": 8.0, "attacks": []}
	return f


func _ready() -> void:
	collision_layer = 4
	collision_mask = 1 | 8 | 16
	max_hp = blows
	hp = blows
	poise = 1.0
	radius = {"pillar": 1.1, "copy": 0.8, "bloom": 0.75}[what]
	state = S.CHASE
	var c := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = radius * 0.9
	cap.height = 3.0
	c.shape = cap
	c.position.y = 1.5
	add_child(c)
	add_child(model)
	Game.foes.append(self)
	match what:
		"copy":
			var d := owner_boss.data
			model.dye = d.get("dye", model.dye)
			model.setup(d.model, d.tint)
			model.scale = Vector3.ONE * d.scale
			var lit: bool = owner_boss.flame != null         # the candle tells them apart, else the glow
			model.equip(d.weapon, false, Color.WHITE if lit else Boss.COLD)
			model.equip(d.get("weapon_l", ""), true)
			Boss.dress(model, d, not lit)
			model.loop("Idle_Combat")
			_shot = randf_range(1.6, 3.4)
			_strafe = [-1.0, 1.0][randi() % 2]
		_:
			_node = Art.node({"pillar": "boss_pillar" if owner_boss.kind == "abbess" else "boss_pillar_glass", "bloom": "boss_bloom"}[what], "prop")
			add_child(_node)
			_node.rotation.y = randf() * TAU
			_node.scale = Vector3.ONE * 0.05
			var tw := create_tween()
			tw.tween_property(_node, "scale", Vector3.ONE * (1.0 if what == "pillar" else 0.7), 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	Game.fx.burst(global_position + Vector3.UP * 0.5, _colour(), 16, 6.0, 1.8, 0.5, Vector3.UP, 80.0)


func _colour() -> Color:
	return Color(0.75, 0.95, 0.35) if what == "bloom" else owner_boss.data.bolt


func max_poise() -> float: return 1.0
func title() -> String: return ""
func heavy_body() -> bool: return true
func ignite(_total: float) -> void: pass
func shock(_share: float, _stagger := true) -> void: pass
func parried() -> void: pass
func yank(_to: Vector3) -> void: take_hit(1.0, false, {})


func _physics_process(real_dt: float) -> void:
	var dt := real_dt * Game.foe_time
	_t += dt
	show_bar = maxf(0.0, show_bar - real_dt)
	if not is_instance_valid(owner_boss) or not owner_boss.alive:
		vanish()
		return
	match what:
		"bloom":           # swells as it ripens
			_node.scale = _node.scale.move_toward(Vector3.ONE * lerpf(0.7, 1.25, minf(_t / Boss.BLOOM_TIME, 1.0)), dt * 2.0)
			if randf() < dt * 7.0:
				var to := owner_boss.global_position - global_position
				Game.fx.burst(global_position + Vector3.UP * 1.6, _colour(), 1, minf(to.length(), 14.0), 1.4, 1.0, (to + Vector3.UP * 2.0).normalized(), 3.0, 0.0)
			if _t > Boss.BLOOM_TIME:
				owner_boss.bloomed(self)
				vanish()
		"copy": _pretend(dt)


## A copy walks about and shoots like the real one.
func _pretend(dt: float) -> void:
	model.anim.speed_scale = Game.foe_time
	var p := Game.player
	var to := p.global_position - global_position
	to.y = 0.0
	_face = atan2(to.x, to.z)
	model.rotation.y = lerp_angle(model.rotation.y, _face, 1.0 - exp(-12.0 * dt))
	_shot -= dt
	if _aim:
		velocity = Vector3.ZERO
		if _shot <= 0.0:
			_aim = false
			_shot = randf_range(2.4, 4.0)
			var from := global_position + Vector3.UP * 1.15 + _fwd() * 0.9
			var base := (p.global_position + Vector3.UP - from).normalized()
			for i in 3: _shoot(from, base.rotated(Vector3.UP, (i - 1) * 0.2) * 12.0, owner_boss.damage_value() * 0.5, "bolt", owner_boss.data.bolt)
			Sfx.play_at("bolt", global_position, -6.0)
		return
	if _shot <= 0.0 and p.state != Player.S.DEAD:
		_aim = true
		_shot = 0.75
		model.play("Spellcast_Shoot", 0.4)
		Game.fx.burst(model.hand_r.global_position + Vector3.UP * 0.3, Color(1.0, 0.9, 0.55), 2, 0.05, 7.0, 0.22, Vector3.UP, 180.0, 0.0)
		return
	var d := to.length()
	velocity = (to.normalized().cross(Vector3.UP) * _strafe * 0.7 + to.normalized() * clampf((d - 8.0) * 0.3, -0.8, 0.8)).limit_length(1.0) * data.speed * Game.foe_time
	move_and_slide()
	global_position.y = 0.0
	if get_slide_collision_count() > 0: _strafe = -_strafe
	model.loop("Walking_A", 1.0)


## Heavy blows count twice. Returns no damage: there is nothing to leech from it.
func take_hit(_dmg: float, _crit: bool, o: Dictionary) -> float:
	if not alive: return 0.0
	blows -= 2 if o.get("heavy", false) else 1
	hp = maxf(blows, 0.0)
	show_bar = 3.0
	var pos := global_position + Vector3.UP * 1.3
	Game.fx.hit(pos, _colour(), true)
	Sfx.play_at("hit_heavy" if what == "pillar" else "hit2", pos, -2.0)
	if _node:
		var tw := create_tween()
		tw.tween_property(_node, "position:x", 0.12, 0.03)
		tw.tween_property(_node, "position:x", 0.0, 0.08)
	if blows <= 0: _shatter()
	return 0.0


func _hurt(_d: float) -> void: vanish()


func _shatter() -> void:
	alive = false
	Game.fx.burst(global_position + Vector3.UP * 1.4, _colour(), 30, 9.0, 2.4, 0.7, Vector3.UP, 120.0, 12.0)
	Sfx.play_at("break", global_position)
	owner_boss.part_fell(self)
	_leave()


func vanish() -> void:
	if not alive: return
	alive = false
	Game.fx.burst(global_position + Vector3.UP, _colour(), 14, 5.0, 1.8, 0.5)
	_leave()


func _leave() -> void:
	Game.foes.erase(self)
	if is_instance_valid(owner_boss): owner_boss.parts.erase(self)
	queue_free()

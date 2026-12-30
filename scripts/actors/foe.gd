class_name Foe
extends CharacterBody3D
## Every enemy. Behaviour comes from Foes data; attack tokens keep crowds fair. Bosses add to it in boss.gd.

signal died(foe: Foe)

enum S { SPAWN, CHASE, ATTACK, STAGGER, AIR, DOWN, STUN, DEAD }
const GRAV := 26.0

var kind := "minion"
var data := {}
var level := 1
var hp := 30.0
var max_hp := 30.0
var poise := 8.0
var radius := 0.55
var alive := true
var boss := false
var elite: Array[String] = []
var epithet := ""             ## a name of its own, for the Keepers of room hazards
var state := S.SPAWN
var st := 0.0
var phase := 0
var model := ActorModel.new()
var show_bar := 0.0

var _vel := Vector3.ZERO
var _vy := 0.0
var _kb := Vector3.ZERO
var _face := 0.0
var _cd := 1.0
var _atk := {}
var _atk_i := 0
var _atk_spd := 1.0
var _glint := false
var _marks: Array = []
var _strafe := 1.0
var _strafe_t := 0.0
var _poise_t := 0.0
var _burn := 0.0
var _burn_t := 0.0
var _blink_t := 5.0
var _stag := 0.45
var _spd := 1.0
var _last := ""
var _chain := 0              # consecutive ground staggers
var _armor := 0.0            # "fights back": immune to flinch while > 0
var _chain_t := 0.0
var _zones: Array = []      # delayed ground hits {pos, r, t, dmg}


static func create(k: String, lvl: int, elites: Array[String] = [], is_boss := false) -> Foe:
	var f: Foe = Boss.new() if is_boss else Foe.new()
	f.kind = k
	f.boss = is_boss
	f.data = Bosses.ALL[k] if is_boss else Foes.MOBS[k]
	f.level = lvl
	f.elite = elites
	return f


func _ready() -> void:
	collision_layer = 4
	collision_mask = 1 | 8 | 16
	var sc: float = data.scale * (1.28 if not elite.is_empty() else 1.0)
	radius = 0.5 * sc
	max_hp = data.hp * Foes.hp_scale(level) * (3.4 if not elite.is_empty() else 1.0) * (7.0 if boss else 1.3)
	hp = max_hp
	poise = max_poise()
	var c := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = minf(0.45 * sc, 0.8)
	cap.height = 1.9 * sc
	c.shape = cap
	c.position.y = cap.height * 0.5
	add_child(c)
	add_child(model)
	var tint: Color = data.get("tint", Color.WHITE)
	if not elite.is_empty():
		tint = Color.WHITE.lerp(Foes.ELITE[elite[0]].color, 0.65)
	model.dye = data.get("dye", model.dye)
	model.setup(data.model, tint)
	model.scale = Vector3.ONE * sc
	model.equip(data.get("weapon", ""))
	model.equip(data.get("weapon_l", data.get("shield", "")), true)
	model.add_trail(1.6, Color(1.0, 0.3, 0.15))
	if "frenzied" in elite: _spd = 1.35
	_strafe = [-1.0, 1.0][randi() % 2]
	_cd = randf_range(0.5, 1.6)
	Game.foes.append(self)
	if data.model.begins_with("Skeleton"):
		model.play("Spawn_Ground_Skeletons" if randf() < 0.0 else "Skeletons_Awaken_Standing" if randf() < 0.5 else "Spawn_Ground", 1.4, 0.0)
	else:
		model.play("Taunt_Longer" if boss else "Idle", 1.0, 0.0)
	if not self is Beast: Game.fx.burst(global_position + Vector3.UP * 0.4, Color(0.9, 0.4, 0.15), 12, 5.0, 1.5, 0.5)
	if is_instance_valid(Game.player):
		_face = _yaw_to(Game.player.global_position)
		model.rotation.y = _face


func _exit_tree() -> void:
	Game.foes.erase(self)


func max_poise() -> float:
	return data.poise * Foes.poise_scale(level) * (2.4 if not elite.is_empty() else 1.0) * (1.6 if "warded" in elite else 1.0)


func title() -> String:
	if epithet != "": return epithet
	if elite.is_empty(): return data.name
	return "%s %s" % [" ".join(elite.map(func(e: String) -> String: return Foes.ELITE[e].name)), data.name]


func heavy_body() -> bool:
	return boss or (data.poise > 30.0 and state not in [S.STAGGER, S.STUN, S.AIR, S.DOWN]) or not elite.is_empty()


func vulnerable() -> bool:
	return state == S.STUN


func burning() -> bool:
	return _burn_t > 0.0


func ignite(total: float) -> void:
	_burn = maxf(_burn, total / 3.0)
	_burn_t = 3.0


func damage_value() -> float:
	return data.dmg * (1.7 if boss else 2.0) * Foes.dmg_scale(level) * (1.3 if not elite.is_empty() else 1.0) * _mercy()


func _mercy() -> float: return 1.0 if boss else Foes.mercy(level)


func _yaw_to(p: Vector3) -> float:
	return atan2(p.x - global_position.x, p.z - global_position.z)


func _goto(s: S) -> void:
	if state == S.ATTACK and s != S.ATTACK: _cancel_marks()
	state = s
	st = 0.0
	model.trail.active = false


func _cancel_marks() -> void:
	for m: Dictionary in _marks: m.cancel = true
	_marks.clear()


# --- for bosses to fill in ---------------------------------------------------------
func _tick(_dt: float) -> void: pass                 ## every frame while alive
func _mark(_w: float) -> void: pass                  ## warns of an attack of a kind not known here
func _special(_dmg: float) -> void: pass             ## such an attack lands
func _steer(_w: float, _dt: float) -> bool: return false     ## moves during an attack; true = done
func _follow_up() -> bool: return false              ## at the end of an attack: true = another one has begun


## Whether an attack keeps the direction it was aimed in.
func _aimed() -> bool:
	return _atk.kind == "leap" or (_atk.red and boss and _atk.kind == "melee")


# --- loop --------------------------------------------------------------------------
func _physics_process(real_dt: float) -> void:
	var ts := Game.foe_time
	var dt := real_dt * ts
	st += dt
	if boss and alive: Game.count("boss_s", dt)
	show_bar = maxf(0.0, show_bar - real_dt)
	_run_zones(dt)
	if not alive:
		if st > 1.3:
			position.y -= dt * 1.6
			if st > 2.4: queue_free()
			return
		_vy -= GRAV * dt
		_kb = _kb.move_toward(Vector3.ZERO, 10.0 * dt)
		velocity = (_kb + Vector3(0, _vy, 0)) * ts
		move_and_slide()
		return
	model.anim.speed_scale = ts
	_cd -= dt
	_armor -= dt
	_chain_t -= dt
	_poise_t -= dt
	if _poise_t <= 0.0 and state != S.STUN: poise = max_poise()
	if _burn_t > 0.0:
		_burn_t -= dt
		_hurt(_burn * dt)
		if randf() < dt * 14.0:
			Game.fx.burst(global_position + Vector3(randf_range(-0.3, 0.3), randf_range(0.4, 1.6), randf_range(-0.3, 0.3)) * model.scale.x, Color(1.0, 0.45, 0.1), 1, 1.0, 1.8, 0.4, Vector3.UP, 20.0, -5.0)
		if not alive: return
	_tick(dt)
	if not alive: return
	match state:
		S.SPAWN:
			_vel = Vector3.ZERO
			if st > (2.2 if boss else 0.85): _goto(S.CHASE)
		S.CHASE: _chase(dt)
		S.ATTACK: _attack(dt)
		S.STAGGER:
			_vel = Vector3.ZERO
			if st > _stag: _goto(S.CHASE)
		S.STUN:
			_vel = Vector3.ZERO
			if st > _stag:
				poise = max_poise()
				_goto(S.CHASE)
		S.AIR:
			_vel = Vector3.ZERO
			if is_on_floor() and st > 0.12 and _vy <= 0.0:
				_goto(S.DOWN)
				Sfx.play_at(_thud(), global_position, -8.0)
				Game.fx.burst(global_position, Color(0.45, 0.4, 0.35), 8, 3.5, 1.3, 0.35)
		S.DOWN:
			_vel = Vector3.ZERO
			if st > 0.55: _goto(S.CHASE)
	if is_on_floor() and _vy <= 0.0: _vy = -1.0
	else: _vy -= GRAV * dt * (0.62 if state == S.AIR else 1.0)
	_kb = _kb.move_toward(Vector3.ZERO, (26.0 if is_on_floor() else 9.0) * dt)
	velocity = (_vel + _kb + _crowd()) * ts
	velocity.y = _vy * ts
	move_and_slide()
	model.rotation.y = lerp_angle(model.rotation.y, _face, 1.0 - exp(-12.0 * dt))


func _crowd() -> Vector3:
	var push := Vector3.ZERO
	for f in Game.foes:
		if f == self: continue
		var d := global_position - f.global_position
		d.y = 0.0
		var need := radius + f.radius + 0.35
		var l := d.length()
		if l < need and l > 0.01: push += d / l * (need - l) * 5.0 * (0.2 if boss else 1.0)
	return push.limit_length(4.0)


func _token(ranged: bool) -> bool:
	if boss or not elite.is_empty(): return true
	var n := 0
	for f in Game.foes:
		if f != self and f.state == S.ATTACK and f.data.has("ranged") == ranged and not f.boss: n += 1
	return n < Foes.attackers(level, ranged)


func _chase(dt: float) -> void:
	var p := Game.player
	if p.state == Player.S.DEAD:
		_vel = Vector3.ZERO
		model.loop("Idle_Combat")
		return
	var to := p.global_position - global_position
	to.y = 0.0
	var d := to.length()
	var gap := d - radius * 0.6
	var dir := to / maxf(d, 0.01)
	_face = atan2(to.x, to.z)
	var ranged: bool = data.has("ranged")
	if "blinking" in elite:
		_blink_t -= dt
		if _blink_t <= 0.0:
			_blink_t = randf_range(4.0, 7.0)
			_blink(p.global_position)
	if _cd <= 0.0 and _token(ranged):
		var a := _choose(gap)
		if not a.is_empty():
			_begin(a)
			return
	_strafe_t -= dt
	if _strafe_t <= 0.0:
		_strafe_t = randf_range(1.0, 2.6)
		_strafe = -_strafe if randf() < 0.6 else _strafe
	var side := dir.cross(Vector3.UP) * _strafe
	var spd: float = data.speed * _spd * (1.2 if phase > 0 else 1.0)
	var want := Vector3.ZERO
	if ranged:
		var r: float = data.ranged
		if d < r * 0.55: want = -dir * 0.8 + side * 0.4
		elif d > r * 1.15: want = dir
		else: want = side * 0.55
	elif _cd <= 0.0 or d > 6.5 or boss:
		want = dir if gap > 1.9 else Vector3.ZERO     # closing in to strike
		if gap < 5.0 and gap > 1.9 and not boss: want += side * 0.25
	else:
		want = side * 0.5 + dir * clampf((d - 4.0) * 0.4, -0.7, 0.7)   # circling, waiting for a token
	_vel = _vel.move_toward(want.limit_length(1.0) * spd, 26.0 * dt)
	var v := _vel.length()
	if v < 0.4: model.loop("Idle_Combat" if not boss else "2H_Melee_Idle")
	elif _vel.normalized().dot(dir) < -0.4: model.loop("Walking_Backwards", 1.4)
	elif v > spd * 0.7: model.loop("Running_A" if not kind == "minion" else "Running_C", clampf(v / 5.0, 0.7, 1.5))
	else: model.loop("Walking_A", clampf(v / 2.2, 0.7, 1.8))


func _choose(gap: float) -> Dictionary:
	var ok: Array[Dictionary] = []
	var total := 0.0
	for raw: Dictionary in data.attacks:
		var a := Foes.attack(raw)
		if gap > a.max or gap < a.min or a.phase > phase: continue
		if a.kind == "summon" and Game.foes.size() > 5: continue
		if a.id == _last: a.w *= 0.35
		ok.append(a)
		total += a.w
	var r := randf() * total
	for a in ok:
		r -= a.w
		if r <= 0.0: return a
	return {}


func _begin(a: Dictionary) -> void:
	Game.count("swings")
	_goto(S.ATTACK)
	_atk = a
	_last = a.id
	_atk_i = 0
	_glint = false
	_atk_spd = _spd * (1.18 if phase > 0 else 1.0)
	_vel = Vector3.ZERO
	var w: float = a.wind / _atk_spd
	_atk.wind_r = w
	model.play(a.anim, (a.hit[0] - a.from) / w, 0.12, a.from)
	var red := Color(1.0, 0.16, 0.06)
	match a.kind:
		"slam": _marks.append(Game.fx.telegraph(global_position + _fwd() * a.lunge, a.reach, w, red))
		"leap":
			_atk.target = _clamp_pt(Game.player.global_position)
			_marks.append(Game.fx.telegraph(_atk.target, a.reach, w, red))
		"melee":
			if a.red and boss: _marks.append(Game.fx.telegraph(global_position, a.reach + a.lunge, w, red, _face, a.arc))
		_: _mark(w)


func _fwd() -> Vector3:
	return Vector3(sin(_face), 0, cos(_face))


func _clamp_pt(p: Vector3) -> Vector3:
	p.y = 0.0
	return p


func _attack(dt: float) -> void:
	var p := Game.player
	var w: float = _atk.wind_r
	if st < w - 0.16 and not _aimed():
		_face = lerp_angle(_face, _yaw_to(p.global_position), 1.0 - exp(-9.0 * dt))
	if not _glint and st > w - 0.38:
		# The tell: gold = guardable, red = dodge only.
		_glint = true
		var c := Color(1.0, 0.15, 0.08) if _atk.red else Color(1.0, 0.9, 0.55)
		Game.fx.burst(model.hand_r.global_position + Vector3.UP * 0.3, c, 2, 0.05, (7.0 if _atk.red else 5.0) * model.scale.x, 0.22, Vector3.UP, 180.0, 0.0)
		if _atk.red or boss: Sfx.play_at("telegraph", global_position, -4.0, 0.03, 0.8 if _atk.red else 1.2)
		model.trail.active = _atk.kind in ["melee", "slam", "leap"]
	_vel = Vector3.ZERO
	if _steer(w, dt): pass
	elif _atk.kind == "leap":
		if st > w - 0.55 and st < w:
			var d: Vector3 = _atk.target - global_position
			d.y = 0.0
			_vel = d / maxf(w - st, 0.05)
			_vel = _vel.limit_length(34.0)
			if _vy <= 0.0 and is_on_floor(): _vy = 0.275 * GRAV
	elif _atk.lunge > 0.0 and st > w - 0.24 and st < w + 0.02:
		var gap := (p.global_position - global_position).length() - radius
		if gap > 1.0 or _atk.id == "thrust": _vel = _fwd() * _atk.lunge / 0.24
	elif _atk.kind == "melee" and _atk.hit.size() > 2 and st < w + (_atk.hit[-1] - _atk.hit[0]):
		_vel = (p.global_position - global_position).limit_length(1.0) * 4.0   # whirlwinds chase
		_vel.y = 0.0
	while _atk_i < _atk.hit.size() and st >= w + (_atk.hit[_atk_i] - _atk.hit[0]) / _atk_spd:
		if _atk_i == 0: model.play(_atk.anim, 1.25 * _atk_spd, 0.0, _atk.hit[0])
		_fire()
		_atk_i += 1
		if state != S.ATTACK: return    # parried
	if st > w + (_atk.hit[-1] - _atk.hit[0]) / _atk_spd + _atk.end:
		_marks.clear()
		if _follow_up(): return
		_cd = _atk.cd * randf_range(0.8, 1.3) / _atk_spd * (1.0 if boss else 1.15)
		_goto(S.CHASE)


func _fire() -> void:
	Game.count("strikes")
	var p := Game.player
	var dmg: float = damage_value() * _atk.dmg
	match _atk.kind:
		"melee":
			_swing_sound()
			var d := p.global_position - global_position
			var dy := d.y
			d.y = 0.0
			if d.length() < _atk.reach + 0.35 and dy < 1.6 * model.scale.x and _fwd().dot(d.normalized()) > cos(deg_to_rad(_atk.arc * 0.5)):
				_land(p.take_hit(dmg, global_position, {"foe": self, "red": _atk.red, "level": level}))
		"slam", "leap":
			var c: Vector3 = _atk.target if _atk.kind == "leap" else global_position + _fwd() * 0.3
			Game.fx.ring(c, _atk.reach + 0.5, Color(1.0, 0.4, 0.15))
			Game.fx.burst(c, Color(0.7, 0.45, 0.3), 22, 10.0, 1.8, 0.5, Vector3.UP, 80.0, 18.0)
			Sfx.play_at("explode", global_position, -2.0)
			Game.camera.shake(0.55)
			_area_hit(c, _atk.reach, dmg)
		"shot":
			var from := global_position + Vector3.UP * 1.15 + _fwd() * 0.8
			_shoot(from, (p.global_position + Vector3.UP - from).normalized() * 21.0, dmg, "arrow", Color(1.0, 0.7, 0.4))
			Sfx.play_at("bolt", global_position, -4.0, 0.08, 0.7)
		"volley":
			var from := global_position + Vector3.UP * 1.15 + _fwd() * 0.9
			var base := (p.global_position + Vector3.UP - from).normalized()
			for i in int(_atk.n):
				_shoot(from, base.rotated(Vector3.UP, (i - (_atk.n - 1) * 0.5) * 0.2) * 12.5, dmg, "bolt", data.get("bolt", Color(1.0, 0.35, 0.12)))
			Sfx.play_at("bolt", global_position)
		"zone": _zone(_clamp_pt(p.global_position), 2.5, 0.85, dmg)
		"zones":
			_zone(_clamp_pt(p.global_position), 2.6, 0.9, dmg)
			for i in int(_atk.n) - 1:
				var a := randf() * TAU
				_zone(_clamp_pt(p.global_position) + Vector3(sin(a), 0, cos(a)) * randf_range(3.0, 9.0), 2.6, randf_range(0.8, 1.5), dmg)
		"rings":
			for i in int(_atk.n):   # expanding shockwaves: dodge through or jump over each one
				_zones.append({"pos": _clamp_pt(global_position), "r": 0.0, "t": i * 0.75, "dmg": dmg, "ring": true, "hit": false, "fx": false})
			Game.camera.shake(0.6)
			Sfx.play_at("explode", global_position)
		"summon":
			Sfx.play_at("roar", global_position, -6.0, 0.05, 1.5)
			if Game.main: Game.main.summon(global_position, int(_atk.n), level)
		_: _special(dmg)


func _land(res: String) -> void:
	if res == "hit" and "vampiric" in elite:
		hp = minf(max_hp, hp + max_hp * 0.08)
		Game.hud.number(global_position + Vector3.UP * 2.4, "+", Color(0.9, 0.2, 0.5), 1.2)


func _shoot(from: Vector3, v: Vector3, dmg: float, k: String, c: Color) -> void:
	Projectile.spawn(get_parent(), from, v, {"dmg": dmg, "kind": k, "color": c, "level": level, "foe": self, "life": 3.0})


func _area_hit(c: Vector3, r: float, dmg: float) -> void:
	var d := Game.player.global_position - c
	if d.y < 1.2 and Vector2(d.x, d.z).length() < r + 0.2:
		_land(Game.player.take_hit(dmg, c, {"foe": self, "red": true, "level": level}))


func _zone(pos: Vector3, r: float, t: float, dmg: float) -> void:
	Game.fx.telegraph(pos, r, t)
	_zones.append({"pos": pos, "r": r, "t": t, "dmg": dmg, "ring": false})


func _run_zones(dt: float) -> void:
	for i in range(_zones.size() - 1, -1, -1):
		var z: Dictionary = _zones[i]
		z.t -= dt
		if z.t > 0.0: continue
		if z.ring:
			if not z.fx:
				z.fx = true
				z.disc = Game.fx.telegraph(z.pos, 1.0, 1.35, Color(1.0, 0.35, 0.1))
			z.r += 11.0 * dt
			z.disc.node.scale = Vector3(z.r, 1, z.r)
			var d: Vector3 = Game.player.global_position - z.pos
			if not z.hit and absf(Vector2(d.x, d.z).length() - z.r) < 0.7 and d.y < 0.7:
				z.hit = true
				Game.player.take_hit(z.dmg, z.pos, {"red": true, "level": level})
			if z.r > 14.5: _zones.remove_at(i)
		else:
			_zones.remove_at(i)
			Game.fx.explosion(z.pos, z.r)
			Sfx.play_at("explode", z.pos, -5.0, 0.1, 1.25)
			if alive or z.get("post", false): _area_hit(z.pos, z.r, z.dmg)


func _blink(p: Vector3) -> void:
	var a := randf() * TAU
	var t := p + Vector3(sin(a), 0, cos(a)) * 3.2
	if Game.main and not Game.main.walkable(t): return
	Game.fx.burst(global_position + Vector3.UP, Color(0.65, 0.4, 1.0), 14, 5.0, 1.6)
	global_position = Vector3(t.x, global_position.y, t.z)
	reset_physics_interpolation()
	Game.fx.burst(global_position + Vector3.UP, Color(0.65, 0.4, 1.0), 14, 5.0, 1.6)
	Sfx.play_at("perfect_dodge", global_position, -10.0, 0.1, 1.6)
	_cd = minf(_cd, 0.35)


# --- damage ------------------------------------------------------------------------
func take_hit(dmg: float, crit: bool, o: Dictionary) -> float:
	if not alive or (state == S.SPAWN and boss): return 0.0
	var heavy: bool = o.get("heavy", false)
	var pz: float = o.get("pz", 8.0) * data.get("steady", 1.0)
	var pos := global_position + Vector3.UP * 1.1 * model.scale.x
	if data.has("shield") and not heavy and not o.get("skill", false) and not o.get("proc", false) and state == S.CHASE \
			and _fwd().dot((Game.player.global_position - global_position).normalized()) > 0.3:
		dmg *= 0.3     # shield bearers shrug off light attacks from the front
		pz *= 0.5
		model.play("Block_Hit", 1.5, 0.04)
		Sfx.play_at("block", pos, -6.0)
	if "warded" in elite: dmg *= 0.75
	if state == S.STUN: dmg *= 1.3
	show_bar = 4.0
	Game.hud.number(pos + Vector3(randf_range(-0.4, 0.4), 0.9 * model.scale.x, 0), Loot.short(dmg), Color(1.0, 0.62, 0.15) if crit else Color(1, 0.96, 0.88), 1.45 if crit else (1.1 if heavy else 0.85))
	Game.fx.hit(pos, Color(1.0, 0.6, 0.25) if not crit else Color(1.0, 0.8, 0.2), heavy or crit)
	Sfx.play_at("crit" if crit else ("hit_heavy" if heavy else "hit%d" % randi_range(1, 3)), pos, -3.0)
	model.flash(Color(1, 0.9, 0.8, 0.75))
	_hurt(dmg)
	if not alive: 
		_kb = o.get("kb", Vector3.ZERO) * 1.5
		return dmg
	# Poise
	var up: float = o.get("up", 0.0)
	if state != S.STUN or not boss:
		poise -= pz
		_poise_t = 3.5
	var broken := poise <= 0.0 or state in [S.AIR, S.DOWN]
	if broken and _armor > 0.0 and state != S.AIR and up <= 0.0 and not heavy: broken = false
	if broken and not boss:
		_kb = o.get("kb", Vector3.ZERO) * (0.6 if not elite.is_empty() else 1.0)
		if up > 0.0 or state == S.AIR:
			_vy = maxf(up if elite.is_empty() else up * 0.8, 3.4)
			if state != S.AIR: _goto(S.AIR)
			model.play("Hit_B", 0.7, 0.03)
		else:
			# Nobody is a punching bag: after a few ground staggers they shrug it off and swing.
			# Launching, heavies and dodging through the counter are the answers.
			_chain = _chain + 1 if _chain_t > 0.0 else 1
			_chain_t = 1.1
			if _chain >= (4 if data.poise < 30.0 else 2):
				_chain = 0
				_armor = 1.6
				_cd = 0.0
			_goto(S.STAGGER)
			_stag = 0.55 if heavy else 0.42
			model.play("Hit_B" if heavy else "Hit_A", 1.3, 0.03)
		if elite.is_empty() and data.poise < 30.0: poise = 0.0
		else: poise = max_poise() * 0.6
	elif broken and state != S.STUN:
		_stun(3.6)
		Game.hud.banner("GUARD BROKEN", Color(1.0, 0.75, 0.3))
		Sfx.play("break")
		Game.hitstop(0.14)
	return dmg


## Loses a share of its health to a room hazard. A bolt staggers, a slow drain does not.
func shock(share: float, stagger := true) -> void:
	if not alive or state == S.SPAWN or boss: return
	show_bar = 4.0
	if stagger: model.flash(Color(0.8, 0.9, 1.0, 0.8))
	Game.hud.number(global_position + Vector3.UP * 2.0 * model.scale.x, Loot.short(max_hp * share), Hazards.EFFECTS.lightning.color, 0.9)
	_hurt(max_hp * share)
	if stagger and alive and elite.is_empty() and state in [S.CHASE, S.ATTACK]:
		_goto(S.STAGGER)
		_stag = 0.5
		model.play("Hit_A", 1.2, 0.03)


func _stun(t: float) -> void:
	_goto(S.STUN)
	_stag = t
	model.play("Hit_B", 0.45, 0.05)
	Game.fx.burst(global_position + Vector3.UP * 2.0 * model.scale.x, Color(1.0, 0.85, 0.4), 10, 3.0, 1.2, 0.7)


func parried() -> void:
	if not alive: return
	if boss:
		poise -= max_poise() * data.get("parry", 0.22)
		_poise_t = 5.0
		_goto(S.STUN)
		_stag = 1.0 if poise > 0.0 else 3.6
		model.play("Hit_B", 0.9, 0.03)
	else: _stun(2.2)


func yank(to: Vector3) -> void:
	_goto(S.STAGGER)
	_stag = 0.9
	var d := to - global_position
	d.y = 0.0
	_kb = d.normalized() * sqrt(2.0 * 26.0 * maxf(d.length(), 0.0))
	model.play("Hit_B", 0.8, 0.03)


func _swing_sound() -> void: Sfx.play_at("swing_heavy" if boss or data.poise > 30.0 else "swing%d" % randi_range(1, 3), global_position, -6.0)


## The sound of it hitting the floor.
func _thud() -> String: return "bones"


func _hurt(d: float) -> void:
	hp -= d
	if hp <= 0.0: _die()


func _die() -> void:
	alive = false
	Game.foes.erase(self)
	_goto(S.DEAD)
	collision_layer = 0
	_vy = maxf(_vy, 3.5)
	model.anim.speed_scale = 1.0
	model.play("Death_A" if not boss else "Death_B", 1.2, 0.04)
	Sfx.play_at(_thud(), global_position, -2.0)
	Game.fx.burst(global_position + Vector3.UP * model.scale.x, Color(1.0, 0.5, 0.15), 16, 6.0, 1.4, 0.6, Vector3.UP, 90.0, -2.0)
	if "molten" in elite:
		_zones.append({"pos": _clamp_pt(global_position), "r": 4.0, "t": 1.0, "dmg": damage_value() * 1.3, "ring": false, "post": true})
		Game.fx.telegraph(_clamp_pt(global_position), 4.0, 1.0)
	if boss:
		_zones.clear()
		Game.hitstop(0.35)
		Game.camera.shake(1.0)
		Sfx.play("roar", 0.0, 0.0, 0.7)
	elif not elite.is_empty(): Game.hitstop(0.12)
	Game.profile.kills += 1
	died.emit(self)
	Game.player.on_kill(self)

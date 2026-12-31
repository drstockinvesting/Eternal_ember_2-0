class_name Boss
extends Foe
## A boss: phases, attacks that come one after another, and the tricks only bosses have. What each of them does is in Bosses.ALL.

const RED := Color(1.0, 0.16, 0.06)
const COLD := Color(0.16, 0.16, 0.2)
const HIDE_TIME := 15.0          ## seconds in the ice before coming out unhurt
const CANDLE := 0.72             ## size of the candle
const DARK_TIME := 18.0
const BLOOM_TIME := 10.0         ## seconds a bloom needs to give its strength back
const BLOOM_HEAL := 0.04         ## of full health, each
const WAVE_SPEED := 10.0
const WAVE_DEPTH := 1.2          ## half of it
const TIPS := {
	"waves": "Waves cannot be dodged or guarded. JUMP over them.",
	"hide": "SHATTER the pillars. Watch which one the bolts come from.",
	"dark": "Only the real one carries a burning candle. STRIKE him to light the room.",
	"blooms": "CUT the blooms down before their strength flows back.",
	"heart": "The copies are cold. Only his own heart still burns.",
	"stance": "Hold back while his blade is raised. PERFECT GUARDS break his stance.",
	"hook": "Step out of the anchor's path, or be dragged in."}

static var _told := {}           # tips given since the game was started

var cuts: Array = []             ## shares of health where the next phase begins
var mode := ""                   ## "hide" or "dark" while a trick is under way
var parts: Array[BossPart] = []  ## pillars, copies or blooms that stand
var waves: Array[Dictionary] = []
var den := Vector3.ZERO          ## the pillar it hides in
var flame: Node3D                ## the candle in its hand
var _heart: OmniLight3D          # shines in the dark if there is no candle
var _mode_t := 0.0
var _beat := 0.0
var _beats := 0
var _again := {}                 # attack -> seconds until it may come again
var _dash := {}
var _lanes: Array[Dictionary] = []
var _breathing: Dictionary = {}


func _ready() -> void:
	cuts = Bosses.cuts(kind, level)
	super()
	dress(model, data)
	if data.get("weapon_l", "") == "boss_candle": flame = light_candle(model)
	for a: Dictionary in data.attacks:
		if a.get("every", 0.0) > 0.0: _again[a.id] = 3.0 if a.get("phase", 0) == 0 else 0.0
	if data.has("parry"): _tell("stance")


## `cold`: a false copy, whose shards do not burn.
static func dress(m: ActorModel, d: Dictionary, cold := false) -> void:
	if d.get("bare", false): m.strip("helmet")
	for bone: String in d.get("wear", {}): m.wear(bone, d.wear[bone], COLD if cold else Color.WHITE)


static func light_candle(m: ActorModel) -> Node3D:
	var n := Node3D.new()
	m.hand_l.add_child(n)
	n.position.y = 1.2 * CANDLE
	n.add_child(Game.fx.flame(0.55, Color(1.0, 0.6, 0.2)))
	var l := OmniLight3D.new()
	l.light_color = Color(1.0, 0.68, 0.34)
	l.light_energy = 5.0
	l.omni_range = 7.5
	n.add_child(l)
	return n


func _tell(what: String) -> void:
	if _told.has(what) or not TIPS.has(what): return
	_told[what] = true
	Game.hud.tip(TIPS[what])


func _world() -> Dungeon: return Game.main.world as Dungeon


## The room it fights in, on the ground plane.
func arena() -> Rect2:
	var d := _world()
	var id := d.room_at(global_position)
	var r: Rect2i = d.rooms[id if id >= 0 else d.current].rect
	return Rect2(Vector2(r.position) * World.T, Vector2(r.size) * World.T)


func _exit_tree() -> void:
	super()
	if mode == "dark" and Game.main.world: Game.main.world.blackout = false


# --- phases and choice -----------------------------------------------------------------
func _physics_process(real_dt: float) -> void:
	if mode == "hide" and alive:
		var dt := real_dt * Game.foe_time
		Game.count("boss_s", dt)
		_run_zones(dt)
		_run_waves(dt)
		_hidden(dt)
		return
	super(real_dt)


func _tick(dt: float) -> void:
	for id: String in _again: _again[id] -= dt
	_run_waves(dt)
	if mode == "dark":
		_mode_t += dt
		if _mode_t > DARK_TIME: _lights_on(false)
	if phase < cuts.size() and hp < max_hp * cuts[phase] and state in [S.CHASE, S.ATTACK] and mode == "" and not data.has("pair"): _enter_phase()


func _enter_phase(line := "") -> void:
	phase += 1
	_dash = {}
	_goto(S.SPAWN)
	st = 0.9
	model.play("Taunt", 0.8)
	Sfx.play("roar", 2.0)
	Game.camera.shake(1.0)
	Game.fx.explosion(global_position, 7.0, data.get("glow", data.tint))
	if line == "": line = "%s IS %s" % [data.name.split(",")[0].to_upper(), "ENRAGED" if phase == 1 else "DESPERATE"]
	Game.hud.banner(line, Color(1, 0.3, 0.2))
	poise = max_poise()


## The other of two that fight together, while it stands.
func partner() -> Boss:
	if not data.has("pair"): return null
	for f in Game.foes:
		if f != self and f is Boss and f.data.get("pair", "") == data.pair: return f
	return null


## Two at once take turns.
func _token(_ranged: bool) -> bool:
	var o := partner()
	return o == null or o.state != S.ATTACK


func _choose(gap: float) -> Dictionary:
	var ok: Array[Dictionary] = []
	var total := 0.0
	for raw: Dictionary in data.attacks:
		var a := Foes.attack(raw)
		if a.chained or gap > a.max or gap < a.min or a.phase > phase or phase >= a.until or _again.get(a.id, 0.0) > 0.0: continue
		if a.kind == "summon" and Game.foes.size() > 5: continue
		if a.kind == "blooms" and not parts.is_empty(): continue
		if mode == "dark" and a.kind != "volley": continue
		if a.id == _last: a.w *= 0.35
		ok.append(a)
		total += a.w
	var r := randf() * total
	for a in ok:
		r -= a.w
		if r <= 0.0: return a
	return {}


func _begin(a: Dictionary) -> void:
	if a.every > 0.0: _again[a.id] = a.every
	_dash = {}
	if a.blink: _step_behind()
	super(a)
	_tell("heart" if a.kind == "dark" and flame == null else a.kind)


func _follow_up() -> bool:
	if _atk.next == "" or Game.player.state == Player.S.DEAD: return false
	_begin(Bosses.attack(kind, _atk.next))
	return true


## Out of the shadows behind the hero.
func _step_behind() -> void:
	var p := Game.player
	for turn: float in [PI, PI * 0.75, -PI * 0.75, PI * 0.5, -PI * 0.5]:
		var t := p.global_position + Vector3(sin(p.face + turn), 0, cos(p.face + turn)) * 3.4
		if not _open(t): continue
		_vanish_to(t)
		return


func _vanish_to(t: Vector3) -> void:
	var c: Color = data.get("bolt", Color(0.65, 0.4, 1.0))
	Game.fx.burst(global_position + Vector3.UP, c, 16, 5.0, 1.8)
	global_position = Vector3(t.x, 0.0, t.z)
	reset_physics_interpolation()
	_face = _yaw_to(Game.player.global_position)
	model.rotation.y = _face
	Game.fx.burst(global_position + Vector3.UP, c, 16, 5.0, 1.8)
	Sfx.play_at("perfect_dodge", global_position, -8.0, 0.1, 1.5)


## Room to stand there: inside the arena, no pillar.
func _open(p: Vector3) -> bool:
	return arena().grow(-2.0).has_point(Vector2(p.x, p.z)) and _world()._free(p)


# --- attacks -----------------------------------------------------------------------------
func _aimed() -> bool:
	return super() or _atk.kind in ["lanes", "dash", "hook", "breath"]


func _mark(w: float) -> void:
	match _atk.kind:
		"lanes":
			_lanes = _lay_lanes()
			for l in _lanes: _marks.append(Game.fx.lane(l.from, l.yaw, l.len, _atk.width, w, RED))
		"dash", "hook":
			_lanes = [_lane_from(global_position, _face, _atk.len)]
			_marks.append(Game.fx.lane(global_position, _face, _lanes[0].len, _atk.width, w, RED))
		"breath": _marks.append(Game.fx.telegraph(global_position, _atk.reach, w, RED, _face, _atk.arc))
		"stance": Game.fx.rune(global_position, 2.6, Color(1.0, 0.85, 0.4), w)
		"hide", "dark", "waves": Game.fx.rune(global_position, 3.4, data.get("glow", Color(0.4, 0.9, 0.8)), w)
		"blooms": Game.fx.rune(global_position, 3.4, Color(0.6, 0.9, 0.3), w)


## A lane ends where the room does.
func _lane_from(from: Vector3, yaw: float, length: float) -> Dictionary:
	var a := arena()
	var d := Vector2(sin(yaw), cos(yaw))
	var p := Vector2(from.x, from.z)
	for axis in 2:
		if absf(d[axis]) > 0.001: length = minf(length, maxf(((a.end if d[axis] > 0.0 else a.position)[axis] - p[axis]) / d[axis], 1.0))
	while length > 1.0 and not _world().walkable(from + Vector3(d.x, 0, d.y) * (length - 0.3)): length -= 0.5      # a slanting side
	return {"from": Vector3(from.x, 0, from.z), "yaw": yaw, "len": length}


func _lay_lanes() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var n := int(_atk.n)
	if _atk.at == "hero":              # crossing where the hero stands
		var c := _clamp_pt(Game.player.global_position)
		var turn := randf() * PI
		for i in n:
			var yaw := turn + deg_to_rad(_atk.spread) * i / n
			var back := _lane_from(c, yaw + PI, _atk.len * 0.5)
			var on := _lane_from(c, yaw, _atk.len * 0.5)
			out.append({"from": c - Vector3(sin(yaw), 0, cos(yaw)) * back.len, "yaw": yaw, "len": back.len + on.len})
	else:
		for i in n: out.append(_lane_from(global_position, _face + deg_to_rad(_atk.spread) * (i / maxf(n - 1.0, 1.0) - 0.5), _atk.len))
	return out


func _in_lane(l: Dictionary, p: Vector3, width: float) -> bool:
	var d := (p - (l.from as Vector3)).rotated(Vector3.UP, -l.yaw)
	return d.z > -0.3 and d.z < l.len + 0.3 and absf(d.x) < width * 0.5 + 0.25


func _special(dmg: float) -> void:
	var p := Game.player
	match _atk.kind:
		"lanes":
			var struck := false
			for l in _lanes:
				_spikes(l, _atk.spikes)
				struck = struck or _in_lane(l, p.global_position, _atk.width)
			Game.camera.shake(0.55)
			Sfx.play_at("explode", global_position, -3.0, 0.05, 0.9)
			if struck and p.global_position.y < 1.2: _land(p.take_hit(dmg, _clamp_pt(p.global_position) - _fwd(), {"foe": self, "red": true, "level": level}))
		"dash":
			_dash = {"t": 0.0, "hit": false, "dmg": dmg, "len": maxf(_lanes[0].len - radius - 0.5, 0.5), "from": global_position}
			Sfx.play_at("swing_heavy", global_position, 0.0, 0.05, 0.8)
		"hook":
			_throw_chain(_lanes[0].len)
			Sfx.play_at("chain", global_position, 0.0, 0.05, 0.8)
			if _in_lane(_lanes[0], p.global_position, _atk.width) and p.global_position.y < 1.6:
				if p.take_hit(dmg, global_position, {"foe": self, "red": true, "level": level}) == "hit":
					p.haul(global_position + _fwd() * (radius + 1.6), 0.3)
					Sfx.play_at("hit_heavy", p.global_position)
			else: _atk.next = ""                     # nobody on the chain: nothing to strike at
		"breath":
			if _atk_i == 0: _breathing = Game.fx.telegraph(global_position, _atk.reach, (_atk.hit[-1] - _atk.hit[0]) / _atk_spd + 0.15, RED, _face, _atk.arc)
			for k in 2: Game.fx.burst(global_position + Vector3.UP * 1.5 + _fwd() * 1.4, Color(0.6, 0.85, 1.0), 16, 21.0, 3.0, 0.5, _fwd() - Vector3.UP * 0.1, _atk.arc * 0.4, 0.0)
			Sfx.play_at("fire", global_position, -4.0, 0.1, 1.7)
			var d := p.global_position - global_position
			d.y = 0.0
			if d.length() < _atk.reach + 0.3 and _fwd().dot(d.normalized()) > cos(deg_to_rad(_atk.arc * 0.5)) and p.global_position.y < 2.0:
				_land(p.take_hit(dmg, global_position, {"foe": self, "red": true, "level": level}))
		"march":
			for row in int(_atk.n):          # one row after the other, each further out
				var far := 3.4 * (row + 1)
				var count := mini(row + 2, 5)
				for i in count:
					var yaw := _face + deg_to_rad(_atk.spread) * (i / (count - 1.0) - 0.5)
					var c := _clamp_pt(global_position) + Vector3(sin(yaw), 0, cos(yaw)) * far
					if arena().has_point(Vector2(c.x, c.z)) and _world().walkable(c): _zone(c, 2.1, 0.75 + 0.26 * row, dmg)
		"cage":
			var c := _clamp_pt(p.global_position)
			for i in int(_atk.n):
				var a: float = TAU * i / _atk.n
				_zone(c + Vector3(sin(a), 0, cos(a)) * 4.6, 1.5, 0.95, dmg)
			_zone(c, 4.2, 2.1, dmg)
		"closing":
			var gap := randi() % int(_atk.n)
			for i in int(_atk.n):
				if (i - gap + int(_atk.n)) % int(_atk.n) < 3: continue           # the way out
				var a: float = TAU * i / _atk.n
				var from := p.global_position * Vector3(1, 0, 1) + Vector3(sin(a), 0, cos(a)) * 10.0 + Vector3.UP * 1.1
				if Game.main.walkable(from): _shoot(from, -Vector3(sin(a), 0, cos(a)) * 6.5, dmg, "bolt", data.bolt)
			Sfx.play_at("bolt", global_position)
		"waves": _send_waves(int(_atk.n), dmg)
		"blooms": _plant(int(_atk.n))
		"hide": _hide(int(_atk.n))
		"dark": _lights_out(int(_atk.n))


func _steer(w: float, dt: float) -> bool:
	match _atk.kind:
		"dash":
			if _dash.is_empty(): return true
			_dash.t += dt
			if _dash.t > 0.26: return true
			_vel = _fwd() * _dash.len / 0.26
			var p := Game.player.global_position
			var d := (p - global_position).rotated(Vector3.UP, -_face)
			if not _dash.hit and absf(d.x) < _atk.width * 0.5 + 0.25 and absf(d.z) < _dash.len / 0.26 * dt + radius + 0.8 and p.y < 1.8:
				_dash.hit = true
				_land(Game.player.take_hit(_dash.dmg, global_position - _fwd(), {"foe": self, "red": true, "level": level}))
			Game.fx.burst(global_position + Vector3.UP, data.get("bolt", Color(1.0, 0.8, 0.4)), 3, 1.0, 2.4, 0.3, Vector3.UP, 180.0, 0.0)
			return true
		"breath":
			if st > w and not _breathing.is_empty():         # follows the hero, slowly
				_face = rotate_toward(_face, _yaw_to(Game.player.global_position), 0.75 * dt)
				_breathing.node.rotation.y = _face
			return true
		"slam":
			if _atk.pull > 0.0 and st < w:
				var d := global_position - Game.player.global_position
				d.y = 0.0
				if d.length() > 1.5: Game.player.drift = d.normalized() * _atk.pull * Game.foe_time
				if randf() < dt * 40.0:
					var a := randf() * TAU
					Game.fx.burst(global_position + Vector3(sin(a), 0.1, cos(a)) * randf_range(5.0, 11.0), data.get("glow", Color(0.4, 0.95, 0.8)), 2, 7.0, 1.8, 0.7, -Vector3(sin(a), 0, cos(a)), 8.0, 0.0)
				return true
		"stance", "hide", "dark", "waves", "blooms", "lanes", "hook": return true
	return false


# --- what attacks leave in the room ---------------------------------------------------------
## Spikes shoot up along a lane and sink again.
func _spikes(l: Dictionary, piece: String) -> void:
	var n := maxi(1, int(l.len / 2.2))
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = Art.mesh(piece)
	mm.instance_count = n
	for i in n: mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, PI * (i % 2)), Vector3(0, 0, (i + 0.5) * l.len / n)))
	var m := MultiMeshInstance3D.new()
	m.multimesh = mm
	m.material_override = Art.material("prop")
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	get_parent().add_child(m)
	m.global_position = l.from
	m.rotation.y = l.yaw
	m.scale = Vector3(1, 0.05, 1)
	var tw := m.create_tween()
	tw.tween_property(m, "scale:y", 1.0, 0.08).set_ease(Tween.EASE_OUT)
	tw.tween_interval(0.45)
	tw.tween_property(m, "scale:y", 0.02, 0.4)
	tw.tween_callback(m.queue_free)
	for i in range(0, n, 2): Game.fx.burst(l.from + Vector3(sin(l.yaw), 0, cos(l.yaw)) * (i + 0.5) * l.len / n, Color(0.5, 0.45, 0.4), 6, 6.0, 1.6, 0.4, Vector3.UP, 60.0, 14.0)


func _throw_chain(length: float) -> void:
	var c := Art.node("boss_chain")
	get_parent().add_child(c)
	c.global_position = global_position + Vector3.UP * 0.7
	c.rotation.y = _face
	c.scale = Vector3(1.3, 1.3, 0.05)
	var weapon: Node3D = null
	for w in model.hand_r.get_children(): weapon = w
	if weapon: weapon.visible = false
	var tw := c.create_tween()
	tw.tween_property(c, "scale:z", length / 10.0, 0.09)
	tw.tween_interval(0.12)
	tw.tween_property(c, "scale:z", 0.05, 0.28)
	tw.tween_callback(func() -> void:
		if is_instance_valid(weapon): weapon.visible = true
		c.queue_free())


## Walls of water from one side of the room to the other. They travel on whatever becomes of him.
func _send_waves(n: int, dmg: float) -> void:
	var a := arena()
	var axis := randi() % 2
	var from_end := randf() < 0.5
	var here := Vector2(Game.player.global_position.x, Game.player.global_position.z) - a.position
	if here[axis] < 8.0: from_end = true          # never from right behind the hero
	elif here[axis] > a.size[axis] - 8.0: from_end = false
	for i in n: waves.append({"axis": axis, "back": from_end, "t": -i * 1.7, "dmg": dmg, "hit": false, "node": null, "mark": {}, "area": a})
	Sfx.play_at("roar", global_position, -6.0, 0.05, 0.6)


static var _crests := {}


static func _crest(c: Color) -> Mesh:
	if _crests.has(c): return _crests[c]
	var st_ := SurfaceTool.new()
	st_.begin(Mesh.PRIMITIVE_TRIANGLES)
	const N := 24
	var prof := [[-1.3, 0.0, 0.0], [-0.7, 0.45, 0.35], [-0.1, 0.95, 0.75], [0.35, 1.15, 1.0], [0.75, 0.95, 0.9], [0.6, 0.55, 0.5], [0.75, 0.0, 0.3]]
	for i in N:
		for k in prof.size() - 1:
			for q: Array in [[0, 0], [1, 0], [1, 1], [0, 0], [1, 1], [0, 1]]:
				var e: Array = prof[k + q[1]]
				var x := float(i + q[0]) / N - 0.5
				var lift := 1.0 + 0.16 * sin(x * 39.0) + 0.09 * sin(x * 91.0)
				st_.set_color(Color(c.lerp(Color(1, 1, 1), pow(e[2], 4.0) * 0.75), 0.35 + 0.5 * e[2]))
				st_.add_vertex(Vector3(x, e[1] * lift, e[0] + 0.1 * sin(x * 57.0)))
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.vertex_color_use_as_albedo = true
	st_.set_material(m)
	_crests[c] = st_.commit()
	return _crests[c]


func _run_waves(dt: float) -> void:
	for i in range(waves.size() - 1, -1, -1):
		var w := waves[i]
		w.t += dt
		if w.t < 0.0: continue
		var a: Rect2 = w.area
		var side: float = -1.0 if w.back else 1.0
		var start: float = a.end[w.axis] if w.back else a.position[w.axis]
		var wide: float = a.size[1 - w.axis]
		var yaw: float = (PI / 2 * side) if w.axis == 0 else (0.0 if side > 0.0 else PI)
		if w.node == null:
			var m := MeshInstance3D.new()
			m.mesh = _crest(data.get("glow", Color(0.12, 0.5, 0.48)))
			m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			get_parent().add_child(m)
			m.rotation.y = yaw
			m.scale = Vector3(wide, 0.05, 1.0)
			w.node = m
			w.mark = Game.fx.lane(Vector3.ZERO, yaw + PI / 2, wide, WAVE_DEPTH * 2.0, 99.0, Color(1.0, 0.35, 0.1))
			Sfx.play_at("fire", _wave_at(w, start), 0.0, 0.05, 0.6)
		# It gathers along the wall for a second, then goes.
		var gone := maxf(w.t - 1.0, 0.0) * WAVE_SPEED
		var at := _wave_at(w, start + side * gone)
		w.node.global_position = at
		w.node.scale.y = clampf(w.t, 0.05, 1.0) * 1.05
		w.node.scale.x = maxf(wide * _world().span(start + side * gone, w.axis, a), 0.1)
		w.mark.node.scale.z = w.node.scale.x * 0.5
		w.mark.mat.set_shader_parameter("size", Vector2(WAVE_DEPTH, w.node.scale.x * 0.5))
		w.mark.node.global_position = at + Vector3.UP * 0.12
		w.mark.mat.set_shader_parameter("progress", 1.0)
		if randf() < dt * 30.0: Game.fx.burst(at + (Vector3(0, 1.0, randf() - 0.5) if w.axis == 0 else Vector3(randf() - 0.5, 1.0, 0)) * Vector3(wide, 1, wide), Color(0.8, 1.0, 0.95) if not data.has("glow") else data.glow, 5, 4.0, 1.5, 0.5)
		var p := Game.player.global_position
		if not w.hit and gone > 0.0 and absf(p[0 if w.axis == 0 else 2] - (start + side * gone)) < WAVE_DEPTH and p.y < 0.65:
			var res := Game.player.take_hit(w.dmg, at, {"red": true, "wave": true, "level": level})
			w.hit = res == "hit"
		if gone > a.size[w.axis]: _drop_wave(i)


func _wave_at(w: Dictionary, along: float) -> Vector3:
	var c: Vector2 = (w.area as Rect2).get_center()
	return Vector3(along, 0, c.y) if w.axis == 0 else Vector3(c.x, 0, along)


func _drop_wave(i: int) -> void:
	if waves[i].node:
		waves[i].node.queue_free()
		waves[i].mark.cancel = true
	waves.remove_at(i)


# --- tricks ------------------------------------------------------------------------------------
## Free spots spread around the middle of the room.
func _spots(n: int, far: float) -> Array[Vector3]:
	var a := arena()
	var mid := Vector3(a.get_center().x, 0, a.get_center().y)
	far = minf(far, minf(a.size.x, a.size.y) * 0.5 - 2.5)
	var out: Array[Vector3] = []
	var turn := randf_range(-0.2, 0.2)
	for i in n:
		var yaw := turn + TAU * i / n
		for k in 6:                # nearer to the middle until it fits
			var q := mid + Vector3(sin(yaw), 0, cos(yaw)) * far * (1.0 - 0.13 * k)
			if _open(q) or k == 5:
				out.append(q)
				break
	return out


func _part(what: String, at: Vector3, hits: int) -> BossPart:
	var f := BossPart.make(self, what, hits)
	f.position = at
	get_parent().add_child(f)
	f.reset_physics_interpolation()
	parts.append(f)
	return f


func _clear_parts() -> void:
	for f in parts.duplicate():
		if is_instance_valid(f): f.vanish()
	parts.clear()


func _hide(n: int) -> void:
	mode = "hide"
	_mode_t = 0.0
	_beat = 1.6
	_beats = 0
	_cancel_marks()
	_vanish_to(global_position)
	model.visible = false
	collision_layer = 0
	if Game.camera.lock == self: Game.camera.lock = null
	var spots := _spots(n, 9.0)
	var real := randi() % spots.size()
	den = spots[real]
	global_position = den
	reset_physics_interpolation()
	for i in spots.size(): _part("pillar", spots[i], 3).real = i == real
	Game.foes.erase(self)            # only the pillars can be struck
	Game.camera.shake(0.7)
	Sfx.play("break", 0.0, 0.0, 0.7)
	_goto(S.CHASE)


## Bolts from the pillar it is in, eruptions under the hero.
func _hidden(dt: float) -> void:
	_mode_t += dt
	for id: String in _again: _again[id] -= dt
	if Game.player.state == Player.S.DEAD: return
	_beat -= dt
	var from := den + Vector3.UP * 2.0
	if _beat <= 0.55 and _beats % 2 == 0:
		_beats += 1
		Game.fx.burst(from, data.bolt, 5, 0.4, 9.0, 0.5, Vector3.UP, 180.0, 0.0)
		Sfx.play_at("telegraph", den, -2.0, 0.03, 1.3)
	if _beat <= 0.0:
		_beats += 1
		_beat = 2.3
		var to := (Game.player.global_position + Vector3.UP - from).normalized()
		for i in 5: _shoot(from + to * 1.6, to.rotated(Vector3.UP, (i - 2) * 0.22) * 12.0, damage_value() * 0.65, "bolt", data.bolt)
		Sfx.play_at("bolt", den)
		_zone(_clamp_pt(Game.player.global_position), 2.4, 1.0, damage_value() * 0.9)
	if _mode_t > HIDE_TIME: _come_out(false)


func _come_out(found: bool) -> void:
	mode = ""
	Game.foes.append(self)
	model.visible = true
	collision_layer = 4
	_clear_parts()
	_vy = 0.0
	Game.fx.explosion(global_position, 4.0, data.bolt)
	if found:
		_stun(3.4)
		Game.hud.banner("FOUND", Color(1.0, 0.8, 0.4))
	else:
		_goto(S.CHASE)
		_cd = 0.6


func _lights_out(n: int) -> void:
	mode = "dark"
	_mode_t = 0.0
	_world().blackout = true
	Sfx.play("perfect_dodge", 0.0, 0.0, 0.5)
	if Game.camera.lock == self: Game.camera.lock = null
	if flame == null:
		_heart = OmniLight3D.new()
		_heart.light_color = data.glow
		_heart.light_energy = 5.0
		_heart.omni_range = 8.0
		_heart.position.y = 1.4
		model.add_child(_heart)
	var c := _clamp_pt(Game.player.global_position)
	var ahead := -Game.camera.cam.global_basis.z
	var places: Array[Vector3] = []
	for i in n + 1:         # in a wide arc: none stands between the camera and the hero
		var a := atan2(ahead.x, ahead.z) + deg_to_rad(230.0) * (float(i) / n - 0.5) + randf_range(-0.12, 0.12)
		for k in 5:
			var q := c + Vector3(sin(a), 0, cos(a)) * (8.5 - k * 1.2)
			if _open(q) or k == 4:
				places.append(q if _open(q) else global_position)
				break
	var real := randi() % places.size()
	for i in places.size():
		if i == real: _vanish_to(places[i])
		else: _part("copy", places[i], 1)
	_cd = 1.2


func _lights_on(found: bool) -> void:
	mode = ""
	_world().blackout = false
	if _heart: _heart.queue_free()
	_heart = null
	_clear_parts()
	Sfx.play("ignite")
	if not found: return
	_stun(2.8)
	Game.hud.banner("FOUND", Color(1.0, 0.8, 0.4))


func _plant(n: int) -> void:
	for q in _spots(n, 9.5): _part("bloom", q, 3)
	Sfx.play_at("roar", global_position, -8.0, 0.05, 1.4)


## A pillar, copy or bloom has been cut down.
func part_fell(f: BossPart) -> void:
	parts.erase(f)
	match f.what:
		"pillar":
			if f.real: _come_out(true)      # at once, or the room would think itself empty
			else: _zone(_clamp_pt(f.global_position), 3.2, 0.8, damage_value() * 0.9)
		"copy": _zone(_clamp_pt(f.global_position), 3.0, 0.8, damage_value() * 0.9)


## A bloom has opened.
func bloomed(f: BossPart) -> void:
	parts.erase(f)
	hp = minf(max_hp, hp + max_hp * BLOOM_HEAL)
	Game.hud.number(global_position + Vector3.UP * 2.4 * model.scale.x, "+" + Loot.short(max_hp * BLOOM_HEAL), Color(0.5, 1.0, 0.4), 1.3)
	Game.fx.burst(global_position + Vector3.UP * 1.5, Color(0.6, 1.0, 0.3), 20, 4.0, 1.8, 0.8, Vector3.UP, 180.0, -2.0)
	Sfx.play_at("heal", global_position)


# --- damage --------------------------------------------------------------------------------------
func take_hit(dmg: float, crit: bool, o: Dictionary) -> float:
	if mode == "hide": return 0.0
	if state == S.ATTACK and _atk.kind == "stance" and not o.get("proc", false) and not o.get("skill", false) and alive:
		model.play("Block_Hit", 1.5, 0.03)
		Sfx.play_at("block", global_position, -2.0)
		Game.fx.hit(global_position + Vector3.UP * 2.0 + _fwd(), Color(1.0, 0.85, 0.4), true)
		_begin(Bosses.attack(kind, "answer"))
		return super(dmg * 0.2, crit, o)
	var done := super(dmg, crit, o)
	if alive and mode == "dark" and done > 0.0: _lights_on(true)
	return done


func _die() -> void:
	var other := partner()
	if mode == "dark": _world().blackout = false
	mode = ""
	_clear_parts()
	for i in range(waves.size() - 1, -1, -1): _drop_wave(i)
	super()
	if other: other.rage()


func rage() -> void:
	if not alive: return
	phase = 1 if Bosses.worse(level) else 0          # further up it goes one further
	_enter_phase("THE LAST SHADE RAGES")

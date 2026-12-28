class_name RoomHazard
extends Node3D
## One hazard filling one room. The Dungeon ticks it; data/hazards.gd says what the effects are and where they go.

const VENT_WARN := 1.15
const VENT_HOT := 0.55
const VENT_REST := 0.6
const VENT_HIT := 0.08
const GAS_FILL := 6.0            # seconds of breathing before it bites
const GAS_DRAIN := 0.05          # share of health per second once it does
const BOLT_EVERY := 2.3
const BOLT_WARN := 0.95
const BOLT_R := 2.3
const BOLT_HIT := 0.09
const BOLT_FOE := 0.15
const DARK_GRACE := 1.8
const DARK_DRAIN := 0.025
const TORCH_R := 5.2
const FROST_STILL := 2.6         # seconds to freeze standing still; swinging counts, but slowly
const FROST_SWING := 6.0
const FROST_HIT := 0.08
const FROST_REGEN := 0.4
const BLOOD_DRAIN := 0.012
const BLOOD_KILL := 0.03
const HANDS_EVERY := 3.0
const HANDS_WARN := 0.85
const HANDS_R := 1.8
const HANDS_HIT := 0.04
const HANDS_HOLD := 1.6
const HANDS_DRAIN := 0.02
const FLOOD_TIME := 18.0
const FLOOD_DEPTH := 0.95
const FLOOD_SLOW := 0.4

var kind := "fire"
var on := true
var meter := -1.0                # build-up shown on the HUD, -1 = this hazard has none
var rect := Rect2()              # the room, in metres
var spots: Array[Vector3] = []   # middles of the safe circles
var spot_r := 0.0
var _t := 0.0
var _pattern := 0
var _struck := false
var _marks: Array[Dictionary] = []       # bolts and hands on their way: {pos, t, player}
var _shown := 0.0                # health drained since the last number on screen
var _shown_t := 0.0
var _mats: Array[ShaderMaterial] = []
var _planes: Array[MeshInstance3D] = []
var _light := OmniLight3D.new()
var _flames: MultiMeshInstance3D
static var _bolt: ArrayMesh


static func create(k: String, room: Rect2, safe: Array[Vector3], rng: RandomNumberGenerator) -> RoomHazard:
	var z := RoomHazard.new()
	z.kind = k
	z.rect = room
	z.spots = safe
	z._t = rng.randf() * 1.5
	return z


func _ready() -> void:
	var c: Color = Hazards.EFFECTS[kind].color
	var mid := rect.get_center()
	match kind:
		"poison":
			spot_r = 2.7
			meter = 0.0
		"shadow": spot_r = TORCH_R
		"frost", "water": meter = 0.0
		"fire": _add_flames(c)
	var plane := QuadMesh.new()
	plane.size = rect.size
	plane.orientation = PlaneMesh.FACE_Y
	for i in (2 if kind == "poison" else 1):     # gas hangs at the knee as well as on the ground
		var m := MeshInstance3D.new()
		m.mesh = plane
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var sm := ShaderMaterial.new()
		sm.shader = load("res://shaders/hazard.gdshader")
		sm.set_shader_parameter("mode", Hazards.EFFECTS[kind].mode)
		sm.set_shader_parameter("color", c)
		sm.set_shader_parameter("size", rect.size)
		sm.set_shader_parameter("power", 1.0 if i == 0 else 0.55)
		var list: Array[Vector4] = []
		for s in spots.slice(0, 8): list.append(Vector4(s.x - rect.position.x, s.z - rect.position.y, spot_r, 0))
		sm.set_shader_parameter("spot_count", list.size())
		while list.size() < 8: list.append(Vector4.ZERO)
		sm.set_shader_parameter("spots", list)
		m.material_override = sm
		add_child(m)
		m.position = Vector3(mid.x, 0.07 + 0.75 * i, mid.y)
		_mats.append(sm)
		_planes.append(m)
	_light.light_color = c
	_light.light_energy = 0.0 if kind == "shadow" else 2.6
	_light.omni_range = maxf(rect.size.x, rect.size.y) * 0.62
	_light.position = Vector3(mid.x, 2.6, mid.y)
	add_child(_light)


func _add_flames(c: Color) -> void:
	_flames = MultiMeshInstance3D.new()
	var src := Game.fx.flame(1.0, Color(c, 0.7))       # low and thin enough to fight behind
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = src.mesh
	mm.instance_count = int(rect.size.x / World.T) * int(rect.size.y / World.T) * 2
	mm.visible_instance_count = 0
	_flames.multimesh = mm
	_flames.material_override = src.material_override
	_flames.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_flames.custom_aabb = AABB(Vector3(rect.position.x, 0, rect.position.y), Vector3(rect.size.x, 5, rect.size.y))
	add_child(_flames)
	src.free()


## Same rule as in shaders/hazard.gdshader.
func vent_on(x: int, y: int) -> bool:
	var k := x if _pattern < 2 else (y if _pattern < 4 else x + y)
	return (k + _pattern) % 2 == 0


func holds(p: Vector3) -> bool:
	return rect.has_point(Vector2(p.x, p.z))


func in_safe_spot(p: Vector3) -> bool:
	for s in spots:
		if Vector2(s.x - p.x, s.z - p.z).length() < spot_r: return true
	return false


## True while something is about to land on the hero (the test bot reacts to this).
func danger(p: Vector3) -> bool:
	if not on or not holds(p): return false
	if kind == "fire": return _t < VENT_WARN and _t > VENT_WARN - 0.18 and _under(p)
	for m in _marks:
		if m.t < 0.18 and Vector2(m.pos.x - p.x, m.pos.z - p.z).length() < (BOLT_R if kind == "lightning" else HANDS_R): return true
	return false


func _under(p: Vector3) -> bool:
	return vent_on(int((p.x - rect.position.x) / World.T), int((p.z - rect.position.y) / World.T))


func stop() -> void:
	on = false
	meter = -1.0
	_marks.clear()
	var tw := create_tween().set_parallel()
	for i in _mats.size():
		var m := _mats[i]
		tw.tween_method(func(v: float) -> void: m.set_shader_parameter("power", v), 1.0 if i == 0 else 0.55, 0.0, 1.2)
	tw.tween_property(_light, "light_energy", 0.0, 1.2)
	if kind == "water": tw.tween_property(_planes[0], "position:y", -0.1, 1.2)
	if _flames: _flames.multimesh.visible_instance_count = 0
	tw.chain().tween_callback(queue_free)


## Runs every physics frame while the hero is near. Ember Time slows hazards along with everything else.
func tick(real_dt: float, p: Player) -> void:
	if not on: return
	var dt := real_dt * Game.foe_time
	var at := p.global_position
	var inside := holds(at) and p.control and p.state != Player.S.DEAD
	match kind:
		"fire": _tick_fire(dt, p, inside)
		"poison":
			var clean := not inside or in_safe_spot(at)
			meter = clampf(meter + (-dt / 1.2 if clean else dt / GAS_FILL), 0.0, 1.0)
			if inside and meter >= 1.0: _drain(p, GAS_DRAIN * dt)
		"lightning": _tick_marks(dt, p, inside, BOLT_EVERY, BOLT_WARN, BOLT_R, 3)
		"shadow":
			_t = _t + dt if inside and not in_safe_spot(at) else 0.0
			if _t > DARK_GRACE: _drain(p, DARK_DRAIN * dt)
		"frost":
			if not inside: meter = maxf(0.0, meter - dt)
			else:
				p.regen = minf(p.regen, FROST_REGEN)
				var busy := p.state in [Player.S.ATTACK, Player.S.SKILL]
				var still := Vector2(p.velocity.x, p.velocity.z).length() < 1.4
				meter = clampf(meter + (dt / FROST_SWING if busy else (dt / FROST_STILL if still else -dt / 0.9)), 0.0, 1.0)
				if meter >= 1.0:
					meter = 0.0
					Game.fx.burst(at + Vector3.UP, Color(0.75, 0.95, 1.0), 24, 7.0, 1.6, 0.6)
					Sfx.play("break", -4.0, 0.05, 1.5)
					p.take_hit(Game.stats.hp * FROST_HIT, at, {"red": true, "share": true})
					p.root(1.0)
		"blood": if inside: _drain(p, BLOOD_DRAIN * dt)
		"hands":
			_tick_marks(dt, p, inside, HANDS_EVERY, HANDS_WARN, HANDS_R, 3)
			if inside and p.root_t > 0.0: _drain(p, HANDS_DRAIN * dt)
		"water":
			meter = clampf(meter + (dt / FLOOD_TIME if inside else -dt / (FLOOD_TIME * 0.5)), 0.0, 1.0)
			_planes[0].position.y = lerpf(0.05, FLOOD_DEPTH, meter)
			if inside and at.y < FLOOD_DEPTH * meter + 0.1: p.drag = minf(p.drag, 1.0 - FLOOD_SLOW * meter)
	_shown_t -= real_dt
	if _shown_t <= 0.0 and _shown >= 1.0:
		_shown_t = 0.6
		Game.hud.number(at + Vector3.UP * 2.0, "-" + Loot.short(_shown), Hazards.EFFECTS[kind].color, 0.8)
		_shown = 0.0


func _drain(p: Player, share: float) -> void:
	_shown += p.sap(share)


func _tick_fire(dt: float, p: Player, inside: bool) -> void:
	_t += dt
	var hot := _t >= VENT_WARN and _t < VENT_WARN + VENT_HOT
	var mat := _mats[0]
	mat.set_shader_parameter("warn", clampf(_t / VENT_WARN, 0.0, 1.0) if _t < VENT_WARN else 0.0)
	mat.set_shader_parameter("hot", 1.0 if hot else 0.0)
	if hot:
		if not _struck and inside and p.global_position.y < 1.3 and _under(p.global_position):
			_struck = p.take_hit(Game.stats.hp * VENT_HIT, p.global_position, {"red": true, "share": true}) == "hit"
		if _flames.multimesh.visible_instance_count == 0:
			var i := 0
			for x in int(rect.size.x / World.T):
				for y in int(rect.size.y / World.T):
					if not vent_on(x, y): continue
					for o: Vector2 in [Vector2(-0.6, -0.4), Vector2(0.6, 0.5)]:
						var s := randf_range(1.5, 2.2)
						var c := rect.position + (Vector2(x, y) + Vector2(0.5, 0.5)) * World.T + o
						_flames.multimesh.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3(s * 0.7, s, s)), Vector3(c.x, 0, c.y)))
						i += 1
			_flames.multimesh.visible_instance_count = i
			if inside: Sfx.play("fire", -7.0)
	elif _flames.multimesh.visible_instance_count > 0: _flames.multimesh.visible_instance_count = 0
	if _t >= VENT_WARN + VENT_HOT + VENT_REST:
		_t = 0.0
		_struck = false
		_pattern = (_pattern + 1) % 6
		mat.set_shader_parameter("pattern", _pattern)


## Bolts and hands: one comes for the hero, the rest land around them.
func _tick_marks(dt: float, p: Player, inside: bool, every: float, warn: float, r: float, n: int) -> void:
	if inside:
		_t += dt
		if _t >= every:
			_t = 0.0
			for i in n:
				var at := p.global_position
				if i > 0:
					var a := randf() * TAU
					at += Vector3(sin(a), 0, cos(a)) * randf_range(3.5, 9.0)
				at.y = 0.0
				if not rect.grow(-0.6).has_point(Vector2(at.x, at.z)): continue
				Game.fx.telegraph(at, r, warn, Hazards.EFFECTS[kind].color)
				_marks.append({"pos": at, "t": warn})
	for i in range(_marks.size() - 1, -1, -1):
		var m := _marks[i]
		m.t -= dt
		if m.t > 0.0: continue
		_marks.remove_at(i)
		var d := p.global_position - (m.pos as Vector3)
		var under := Vector2(d.x, d.z).length() < r
		if kind == "lightning": _strike(m.pos, p, under and d.y < 2.5)
		else: _grab(m.pos, p, under and d.y < 0.5)


func _strike(at: Vector3, p: Player, under: bool) -> void:
	bolt(self, at)
	Game.fx.explosion(at, BOLT_R, Hazards.EFFECTS.lightning.color)
	Sfx.play_at("zap", at, -1.0)
	if under: p.take_hit(Game.stats.hp * BOLT_HIT, at, {"red": true, "share": true})
	for f: Foe in Game.foes.duplicate():
		var d := f.global_position - at
		if Vector2(d.x, d.z).length() < BOLT_R + f.radius: f.shock(BOLT_FOE)


## The flash of a lightning strike, nothing more.
static func bolt(parent: Node3D, at: Vector3) -> void:
	var b := MeshInstance3D.new()
	b.mesh = _bolt_mesh()
	var sm := StandardMaterial3D.new()
	sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sm.cull_mode = BaseMaterial3D.CULL_DISABLED
	sm.albedo_color = Color(0.85, 0.93, 1.0)
	b.material_override = sm
	b.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	b.rotation.y = randf() * TAU
	parent.add_child(b)
	b.global_position = at
	b.create_tween().tween_callback(b.queue_free).set_delay(0.13)


static func _bolt_mesh() -> ArrayMesh:
	if _bolt: return _bolt
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var x := [0.0, 0.35, -0.25, 0.4, -0.15, 0.3]
	for side in 2:                    # two crossed ribbons, so it reads from every side
		for i in 5:
			var pts: Array[Vector3] = []
			for q: Vector2 in [Vector2(x[i] - 0.09, i), Vector2(x[i] + 0.09, i), Vector2(x[i + 1] + 0.09, i + 1), Vector2(x[i + 1] - 0.09, i + 1)]:
				pts.append(Vector3(q.x, q.y * 1.3, 0.0) if side == 0 else Vector3(0.0, q.y * 1.3, q.x))
			for k in [0, 1, 2, 0, 2, 3]: st.add_vertex(pts[k])
	_bolt = st.commit()
	return _bolt


func _grab(at: Vector3, p: Player, under: bool) -> void:
	var pale := StandardMaterial3D.new()
	pale.albedo_color = Color(0.62, 0.66, 0.5)
	pale.roughness = 0.9
	var claw := Node3D.new()
	add_child(claw)
	claw.position = at + Vector3.DOWN * 1.3
	for i in 9:                       # crooked fingers clawing inward
		var a := i * TAU / 9.0 + randf() * 0.4
		var m := MeshInstance3D.new()
		var cone := CylinderMesh.new()
		cone.top_radius = 0.02
		cone.bottom_radius = 0.11
		cone.height = randf_range(0.9, 1.4)
		cone.radial_segments = 5
		cone.rings = 1
		m.mesh = cone
		m.material_override = pale
		claw.add_child(m)
		var out := Vector3(sin(a), 0, cos(a))
		m.position = out * randf_range(0.7, 1.3) + Vector3.UP * 0.55
		m.basis = Basis(Vector3.UP.cross(out).normalized(), -0.55)
	var tw := claw.create_tween()
	tw.tween_property(claw, "position:y", 0.0, 0.1)
	tw.tween_interval(HANDS_HOLD * 0.7)
	tw.tween_property(claw, "position:y", -1.6, 0.4)
	tw.tween_callback(claw.queue_free)
	Game.fx.burst(at, Color(0.4, 0.36, 0.28), 14, 5.0, 1.6, 0.5, Vector3.UP, 70.0, 14.0)
	Sfx.play_at("bones", at, -3.0)
	if under and p.state != Player.S.DODGE and not p.airborne():
		_shown += p.sap(HANDS_HIT)
		p.root(HANDS_HOLD)

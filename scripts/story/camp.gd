class_name Camp
extends Outdoors
## The prince's hunting camp: a hilltop at dusk, home far off across the valley with the ember alight in its tower.
## North (-Z) the ground falls away; the way home leaves the hill on the right.

const FIRE := Vector3(0, 0, 0)
const HOME := Vector3(-14, -24, -290)               ## the fortress, seen but never reached
const FAR_SIZE := 0.42
const CROWN := HOME + Vector3(0, 288, -84) * FAR_SIZE  ## the ember, in the room at the top of its great tower
const WAY: Array[Vector2] = [Vector2(4, 58), Vector2(-3, 38), Vector2(1, 16), Vector2(6, 4), Vector2(18, -12), Vector2(34, -26), Vector2(58, -40)]
const ROAD := Vector3(32, 0, -24.5)                 ## far enough along it to leave

var _ember: Array[MeshInstance3D] = []              # its light in the tower
var _air: Environment


func _init() -> void: land = Rect2(-60, -60, 120, 140)


func _off_way(x: float, z: float) -> float:
	var p := Vector2(x, z)
	var d := 1e9
	for k in WAY.size() - 1: d = minf(d, p.distance_to(Geometry2D.get_closest_point_to_segment(p, WAY[k], WAY[k + 1])))
	return d


func height(x: float, z: float) -> float:
	var out := maxf(Vector2(x, z * 0.8 - 8.0).length() - 26.0, 0.0)
	var way := 1.0 - smoothstep(4.0, 16.0, _off_way(x, z))
	var y := _noise.get_noise_2d(x, z) * 6.0 * smoothstep(0.0, 26.0, out) * (1.0 - way)
	y -= smoothstep(-16.0, -110.0, z) * 24.0                                       # the valley
	y += smoothstep(30.0, 120.0, z) * 16.0 + smoothstep(60.0, 190.0, absf(x)) * 14.0 * (0.6 + _noise.get_noise_2d(x * 0.5, z * 0.5))
	y += _noise.get_noise_2d(x * 0.5 + 40.0, z * 0.5) * 9.0 * smoothstep(60.0, 150.0, -z) * smoothstep(60.0, 120.0, Vector2(x - HOME.x, z - HOME.z).length())
	var m := smoothstep(90.0, 420.0, -x - z * 0.1) + smoothstep(370.0, 540.0, -z) + 0.8 * smoothstep(120.0, 420.0, x)
	return y + m * (80.0 + 60.0 * absf(_noise.get_noise_2d(x * 0.6, z * 0.6 + 40.0)) + 22.0 * _noise.get_noise_2d(x * 2.0, z * 2.0))


func ground(x: float, z: float) -> Color:
	var path := maxf(1.0 - smoothstep(1.8, 4.4, _off_way(x, z)), 1.0 - smoothstep(3.5, 7.0, Vector2(x, z).length()))
	return Color(path, smoothstep(26.0, 60.0, height(x, z)) * 0.9, 0.0, 1.0)


func build() -> void:
	rng.seed = 5
	start("evening")
	for c in get_children(): if c is WorldEnvironment: _air = c.environment
	build_ground()
	for i in WAY.size() - 1:
		for k in 6:
			var p := WAY[i].lerp(WAY[i + 1], k / 6.0)
			keep_clear(p.x, p.y, 3.4)
	keep_clear(0, 0, 9.0)
	keep_clear(0, -26, 17.0)                        # nothing between the fire and home
	keep_clear(-6, -48, 20.0)
	spawn = at(-2.0, 33.0)
	put("camp", 0, 0, 0.0, 1.0, Vector3.ZERO)
	put("tent", -5.4, 1.6, 1.15, 1.0, Vector3(2.6, 2, 3.0))
	put("crates_stacked", -4.6, 5.4, 0.4, 0.9, Vector3(1.3, 1.8, 1.3))
	put("barrel_large", 4.9, 3.4, 0.0, 0.8, Vector3(1.0, 1.4, 1.0))
	box(Vector3(1.5, 1.2, 1.5), Transform3D(Basis.IDENTITY, FIRE + Vector3.UP * 0.6), props)
	blaze(at(0, 0, 0.1), 0.9, true)
	smoke(at(0, 0, 1.2), 1.3, 12.0, Color(0.5, 0.46, 0.46, 0.14), 8)
	# The hill's edges: a hero who runs off down the valley is on no road home
	box(Vector3(90, 30, 1), Transform3D(Basis.IDENTITY, Vector3(-32, 0, -19)), props)
	box(Vector3(1, 30, 110), Transform3D(Basis.IDENTITY, Vector3(-26, 0, 20)), props)
	box(Vector3(1, 30, 70), Transform3D(Basis.IDENTITY, Vector3(30, 0, 26)), props)
	box(Vector3(90, 30, 1), Transform3D(Basis.IDENTITY, Vector3(0, 0, 42)), props)
	_home()
	var wood := func(x: float, z: float) -> float: return smoothstep(9.0, 26.0, Vector2(x, z).length()) * clampf(0.6 + _noise.get_noise_2d(x * 1.4, z * 1.4) * 1.5, 0.05, 1.0) * (1.0 if z > -14.0 or absf(x) > 26.0 else 0.0)
	grow(["pine_a", "pine_b"], land.grow(-2.0), 330, wood, Vector3(0.6, 4, 0.6), Vector2(0.8, 1.35), "", 0.1)
	grow(["pine_a", "pine_b"], Rect2(-190, -330, 380, 480), 620, func(x: float, z: float) -> float:
		if land.has_point(Vector2(x, z)) or height(x, z) > 60.0 or Vector2(x - HOME.x, z - HOME.z).length() < 74.0 or (z > -130.0 and absf(x + 6.0) < 26.0): return 0.0
		return clampf(0.5 + _noise.get_noise_2d(x * 1.2, z * 1.2) * 2.0, 0.0, 1.0), Vector3.ZERO, Vector2(0.9, 1.5), "", 0.9)
	grow(["bush_a", "bush_b"], land.grow(-2.0), 70, func(_x: float, _z: float) -> float: return 1.0, Vector3.ZERO, Vector2(0.7, 1.3))
	grow(["boulder_a", "boulder_b"], land.grow(-2.0), 26, wood, Vector3(1.3, 1, 1.3), Vector2(0.6, 1.4), "", 0.1)
	grow(["grass"], land.grow(-2.0), 1900, func(_x: float, _z: float) -> float: return 1.0, Vector3.ZERO, Vector2(0.8, 1.6))
	grow(["flowers"], land.grow(-2.0), 120, func(_x: float, _z: float) -> float: return 1.0, Vector3.ZERO, Vector2(0.8, 1.4))
	flush()
	Sfx.music("music_hub")


## The fortress as the player saw it rise, smaller for being so far away.
func _home() -> void:
	var there := func(id: String, x: float, z: float, yaw := 0.0, to := "") -> void:
		put(id, HOME.x + x * FAR_SIZE, HOME.z + z * FAR_SIZE, yaw, FAR_SIZE, Vector3.ZERO, to)
	there.call("great_tower", 0, -84)
	there.call("tower_lantern", 0, -84, 0.0, "whole")
	there.call("tower_broken", 0, -84, 0.0, "burst")
	group("burst").visible = false
	there.call("keep", 0, 0)
	there.call("gatehouse", 0, 128)
	for k: float in [-1.0, 1.0]:
		for i in 6: there.call("rampart", k * (12.4 + i * 8.0), 128)
		for z: float in [128, 82, 38]: there.call("wall_tower", k * 60.0, z)
		for i in 15: there.call("rampart", k * 60.0, 12.0 + i * 8.0, k * PI / 2)
	for h: Array in [[-24, 60], [22, 64], [-40, 82], [38, 86], [-14, 96], [14, 98], [44, 54], [-46, 50], [30, 40], [-30, 36], [-14, 116], [14, 114], [32, 108], [-34, 106]]: there.call("house_a" if int(h[0]) % 4 else "house_b", h[0], h[1], h[0] * 0.3)
	_ember.append(_shine(CROWN, 14.0, Color(1.0, 0.84, 0.6, 1.0)))
	_ember.append(_shine(CROWN, 46.0, Color(1.0, 0.45, 0.13, 0.5)))


func _shine(p: Vector3, wide: float, c: Color) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2.ONE * wide
	m.mesh = q
	var mat: StandardMaterial3D = Game.fx.glow_mat(c).duplicate()
	m.material_override = mat
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(m)
	m.position = p
	return m


## The room at the top of the tower bursts. It is seen at once and heard a good while later. Nothing shows who or what did it.
func blast() -> void:
	for m in _ember: m.visible = false
	group("whole").visible = false          # behind the white of the flash
	group("burst").visible = true
	var white := _shine(CROWN, 40.0, Color(1.0, 0.95, 0.85, 1.0))
	var fire := _shine(CROWN, 80.0, Color(1.0, 0.5, 0.16, 0.95))
	var wave := _shine(CROWN, 80.0, Color(1.0, 0.36, 0.12, 0.4))
	var t := create_tween().set_parallel()
	t.tween_property(white, "scale", Vector3.ONE * 2.6, 0.12)
	t.tween_property(white.material_override, "albedo_color:a", 0.0, 0.9).set_delay(0.12)
	t.tween_property(fire, "scale", Vector3.ONE * 2.3, 0.9).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	t.tween_property(fire.material_override, "albedo_color:a", 0.0, 2.4).set_delay(0.5)
	t.tween_property(wave, "scale", Vector3(9.0, 1.1, 9.0), 1.3).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	t.tween_property(wave.material_override, "albedo_color:a", 0.0, 1.6)
	t.tween_property(_air, "ambient_light_energy", _air.ambient_light_energy * 2.4, 0.08)
	t.tween_property(_air, "ambient_light_energy", _air.ambient_light_energy, 1.6).set_delay(0.1)
	t.chain().tween_callback(func() -> void: for m: Node in [white, fire, wave]: m.queue_free())
	# Pieces of the room, trailing fire
	for i in 9:
		var bit := _shine(CROWN, randf_range(3.0, 6.0), Color(1.0, 0.6, 0.25, 1.0))
		var to := Vector3(randf_range(-1, 1), randf_range(0.1, 1.0), randf_range(-0.3, 0.3)).normalized() * randf_range(36.0, 84.0)
		var life := randf_range(1.5, 2.6)
		var b := create_tween()
		b.tween_method(func(k: float) -> void: bit.position = CROWN + to * (1.0 - pow(1.0 - k, 2.0)) + Vector3.DOWN * 52.0 * k * k, 0.0, 1.0, life)
		b.parallel().tween_property(bit.material_override, "albedo_color:a", 0.0, life).set_ease(Tween.EASE_IN)
		b.tween_callback(bit.queue_free)
	# What is left: a glow that is no longer gold, and smoke
	_shine(CROWN + Vector3.DOWN * 14.0, 34.0, Color(1.0, 0.2, 0.05, 0.4))
	for e: Array in [[Vector3(0, 0, 4), 38.0, 80.0, 16], [Vector3(-14, -84, 50), 20.0, 40.0, 9]]:
		var s := smoke(CROWN + e[0], e[1], e[2], Color(0.05, 0.035, 0.04, 0.62), e[3])
		s.preprocess = 0.0
		s.speed_scale = 1.8
		s.restart()

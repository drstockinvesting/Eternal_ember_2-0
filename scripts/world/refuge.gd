class_name Refuge
extends World
## A place of rest on the climb (data/refuges.gd): nobody fights here. The hero rests at its fire, wakes here after falling further up, and the first time
## meets whoever has held out here. Each has a build function of its own, named after its id.

## Floor plans, north on top. "." floor, "p" path, "j" boards over water, "~" nothing: the floor ends there and one can look out.
## "A" "<" ">" the stairs on, up through the north, west or east wall.   "B" the stairs one came up by, in the south wall; they take up the tile before it too.
const PLANS := {
	"quench": ["..A..", ".....", ".....", ".....", ".....", ".....", " ... ", " .B. "],
	"warm": [" ...A ", "......", "......", "......", " .... ", " ...  ", " .B.  "],
	"dock": ["   .A..   ", "~~......~~", "~~~~j~~~~~", "~~~~j~~~~~", "~~~~j~~~~~", "~~......~~", "  ......  ", "   ...    ", "   .B.    "],
	"candle": ["  A", "...", "...", "...", "...", ".B."],
	"chapel": [".....", "....>", ".....", ".....", ".....", ".....", " ... ", " ... ", " .B. "],
	"garden": [".A....", ".p....", ".p....", ".pp...", "..p...", "..p...", " .p.  ", " .B.  "],
	"servants": ["  A  ", "  .  ", "  ...", "  ...", "  .  ", "...  ", ".    ", ".    ", ".    ", "B    "],
	"balcony": ["~~~~~~~", "~.....~", " .....~", " <....~", " .....~", "  ...  ", "  .B.  "],
	"keeper": [" .A. ", " ... ", ".....", ".....", " ... ", " ... ", " .B. "],
}
const WATER := -0.55              ## how high it stands at the dock
const VALLEY := -95.0            ## how far below the balcony the kingdom lies

var n := 0
var info := {}
var spawn := Vector3.ZERO         ## where a hero wakes, beside the fire
var people := {}                  ## name -> ActorModel
var busy := false                 ## a conversation is going on
var met := false                  ## it has been had
var meet := Vector3.ZERO          ## who comes this close to this point starts it
var meet_r := 4.5
var shot := [Vector3.ZERO, Vector3.FORWARD]      ## from where the camera watches it, and what
var glance := {}                  ## line of the first meeting -> [from, to], where the camera looks while it is said
var _open := {}                   # tiles of the plan that are thin air or water
var _boards := {}                 # tiles of boards
var _door: Node3D                 # floor 11: what bars the way up
var _talk: Talk
var _age := 0.0
var _ripples: Array[StandardMaterial3D] = []


## from_above: the hero has come back down, so nothing can be barring the way.
func build(level: int, from_above := false) -> void:
	n = level
	info = Refuges.ALL[n]
	met = Game.profile.refuges.has(info.id)
	theme = Looks.make(info.look)
	theme["name"] = info.name
	rng.seed = 7000 + n
	dress.seed = 8000 + n
	setup_environment()
	_plan(PLANS[info.id])
	build_tiles()
	open_stairs("back")
	open_stairs("on")
	call("_" + info.id)
	if info.id == "quench" and not met and not from_above: _bar()
	else: _way_on()
	add_interactable(stairs.back * Vector3(0, 0, -4.0), "Descend", func() -> void: Game.main.open_menu("leave"), 5.2)
	flush()
	Sfx.music(info.get("music", "music_hub"))
	Sfx.ambience(info.sound)


func _plan(rows: Array) -> void:
	for y in rows.size():
		for x: int in (rows[y] as String).length():
			var c: String = rows[y][x]
			var t := Vector2i(x, y)
			if c == " ": continue
			if c == "~":
				_open[t] = true
				continue
			tiles[t] = -1 if c == "p" else 0
			if c == "j": _boards[t] = true
			match c:
				"A": plan_stairs("on", "up", t, Vector2i.UP)
				"<": plan_stairs("on", "up", t, Vector2i.LEFT)
				">": plan_stairs("on", "up", t, Vector2i.RIGHT)
				"B": plan_stairs("back", "down", t, Vector2i.DOWN)


func sheer(t: Vector2i, d: Vector2i) -> bool: return _open.has(t + d)


func floor_at(t: Vector2i) -> String: return "" if _boards.has(t) else theme.floor


func underfoot(p: Vector3) -> String:
	var t := tile_at(p)
	if _boards.has(t): return "wood"
	return "grass" if info.id == "garden" and tiles.get(t, -1) != -1 else super(p)


func _way_on() -> void:
	add_interactable(stairs.on * Vector3(0, 0, -2.5), "Climb", func() -> void: Game.main.open_menu("gate"), 5.0)


# --- who is here ----------------------------------------------------------------------------
func _process(dt: float) -> void:
	super(dt)
	_age += dt
	for i in _ripples.size(): _ripples[i].uv1_offset = Vector3(_age * 0.012, _age * 0.008, 0)
	if met or busy or _age < 1.0 or not is_instance_valid(Game.player): return
	var m: Node = Game.main
	if m == null or m._busy or m.in_title or m.menus.current != "" or Game.player.state != Player.S.MOVE: return
	var d := Game.player.global_position - meet
	if Vector2(d.x, d.z).length() < meet_r: _first()


## The first meeting, watched from the side.
func _first() -> void:
	var p := Game.player
	busy = true
	p.control = false
	p.walk = Vector3.ZERO
	Game.hud.release_touches()
	Game.hud.prompt = ""
	Game.camera.lock = null
	var turned := false
	_talk = Talk.stage(info.said, people, shot[0], shot[1], func(i: int) -> void:
		if not glance.has(i) and not turned: return
		turned = glance.has(i)
		var to: Array = glance.get(i, shot)
		Game.camera.show_from(to[0], to[1], 1.6))
	await _talk.finished
	_talk = null
	met = true
	Game.profile.refuges[info.id] = 1
	Game.save_game()
	Game.camera.follow(0.8)
	if _door: _unbar()
	for i in 2: await get_tree().physics_frame         # the press that ended it must not swing the sword as well
	Game.hud.visible = true
	p.control = true
	p._buf = ""
	busy = false


## Left in the middle of it, by way of the pause menu: it will be there again next time.
func _exit_tree() -> void:
	if not busy: return
	if is_instance_valid(_talk): _talk.queue_free()
	Game.hud.visible = true


func _person(who: String, looks: String, p: Vector3, yaw: float, clip := "Idle") -> ActorModel:
	var m := Folk.make(looks, clip)
	add_child(m)
	m.position = p
	m.rotation.y = yaw
	box(Vector3(0.9, 2, 0.9), Transform3D(Basis.IDENTITY, p + Vector3.UP))
	people[who] = m
	var called := "the " + who.substr(2) if who.begins_with("A ") else who[0].to_lower() + who.substr(1)
	add_interactable(p, "Talk to " + called, func() -> void:
		var d := Game.player.global_position - p
		m.rotation.y = atan2(d.x, d.z)
		_remark(m, info.after[who]), 2.7)
	return m


## Something the hero has a word to say about, once there has been a first time.
func _look_at(what: String, p: Vector3, r: float) -> void:
	add_interactable(p, "Look at " + what, func() -> void: _remark(Game.player.model, info.after[""]), r)


func _remark(m: Node3D, text: String) -> void:
	if not met: return
	Game.hud.say(m, text, 5.0)
	Sfx.play("ui", -8.0)


func _rest(p: Vector3, r := 3.0) -> void:
	add_interactable(p, info.rest, func() -> void: Game.main.open_menu("hearth"), r)


# --- building ----------------------------------------------------------------------------------
func _put(id: String, p: Vector3, yaw := 0.0, size := 1.0) -> void:
	batch(id, tile_at(p), Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * size), p))


## The same, and one cannot walk through it.
func _stand(id: String, p: Vector3, yaw: float, solid: Vector3, size := 1.0) -> void:
	_put(id, p, yaw, size)
	box(solid, Transform3D(Basis(Vector3.UP, yaw), p + Vector3.UP * solid.y * 0.5))


## Against the wall on side d of tile t, facing into the room. along = metres off its middle.
func _on_wall(id: String, t: Vector2i, d: Vector2i, solid := Vector3.ZERO, along := 0.0) -> void:
	_flat(t, d)
	var xf := _edge(t, d) * Transform3D(Basis.IDENTITY, Vector3(along, 0, 0))
	batch(id, t, xf)
	if solid != Vector3.ZERO: box(solid, xf * Transform3D(Basis.IDENTITY, Vector3(0, solid.y * 0.5, 0.5)))


## Middle of the edge of tile t on side d, +Z leading into the room.
func _edge(t: Vector2i, d: Vector2i) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, atan2(-d.x, -d.y)), pos(t) + Vector3(d.x, 0, d.y) * T * 0.5)


func _light(p: Vector3, c: Color, power: float, reach: float) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.light_color = c
	l.light_energy = power
	l.omni_range = reach
	l.position = p
	add_child(l)
	return l


func _flame(p: Vector3, size: float, c := Color(1.0, 0.48, 0.13)) -> void:
	var f: Node3D = Game.fx.flame(size, c)
	add_child(f)
	f.position = p


## A sheet of still water.
func _water(at: Vector3, size: Vector2, c: Color, round := false, dark := false) -> void:
	var m := MeshInstance3D.new()
	if round:
		var disc := CylinderMesh.new()
		disc.top_radius = size.x * 0.5
		disc.bottom_radius = size.x * 0.5
		disc.height = 0.02
		m.mesh = disc
	else:
		var sheet := PlaneMesh.new()
		sheet.size = size
		m.mesh = sheet
	var mat := StandardMaterial3D.new()
	mat.albedo_color = c
	mat.roughness = 0.08
	mat.metallic_specular = 0.8
	mat.disable_ambient_light = dark       # no sky down here to be mirrored
	var noise := NoiseTexture2D.new()
	noise.width = 256
	noise.height = 256
	noise.seamless = true
	noise.as_normal_map = true
	noise.bump_strength = 3.0
	noise.noise = FastNoiseLite.new()
	noise.noise.frequency = 0.02
	mat.normal_enabled = true
	mat.normal_scale = 0.35
	mat.normal_texture = noise
	mat.uv1_scale = Vector3(size.x, size.y, 1) / 5.0
	m.material_override = mat
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.position = at
	add_child(m)
	_ripples.append(mat)


func _mist(p: Vector3, wide: float, tall: float, c: Color, amount := 9) -> void:
	var s := CPUParticles3D.new()
	s.amount = amount if Game.setting("quality") > 0 else amount / 2 + 1
	s.lifetime = tall
	s.preprocess = tall
	s.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	s.emission_box_extents = Vector3(wide * 0.4, 0.05, wide)
	s.direction = Vector3.UP
	s.spread = 12.0
	s.gravity = Vector3.ZERO
	s.initial_velocity_min = 0.6
	s.initial_velocity_max = 1.1
	var q := QuadMesh.new()
	q.size = Vector2.ONE * wide
	s.mesh = q
	var g := Gradient.new()
	g.colors = PackedColorArray([Color(1, 1, 1, 0), Color(1, 1, 1, 1), Color(1, 1, 1, 0)])
	g.offsets = PackedFloat32Array([0.0, 0.35, 1.0])
	s.color_ramp = g
	s.material_override = Outdoors.cloud_mat(c)
	s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	s.position = p
	add_child(s)


## Opens the place to the sky: nothing sinks into the dark any more. haze = where distance starts to swallow things, and where it has.
func _sky(top: Color, low: Color, haze: Vector2, fill: float, sun: float, from: Vector3) -> void:
	var m := ProceduralSkyMaterial.new()
	m.sky_top_color = top
	m.sky_horizon_color = low
	m.sky_curve = 0.13
	m.ground_horizon_color = low
	m.ground_bottom_color = low.darkened(0.3)
	m.sun_angle_max = 8.0
	m.sun_curve = 0.1
	_env.sky.sky_material = m
	_env.background_mode = Environment.BG_SKY
	_env.ambient_light_energy = fill
	_env.fog_light_color = low
	_env.fog_depth_begin = haze.x
	_env.fog_depth_end = haze.y
	_env.fog_density = 0.92
	_env.fog_sky_affect = 0.0
	_env.tonemap_exposure = 1.05
	_env.adjustment_saturation = 1.05
	_moonlight.light_energy = sun
	_moonlight.rotation_degrees = from
	Game.camera.cam.far = maxf(haze.y * 1.3, 90.0)


# --- 11, the Quenching Room --------------------------------------------------------------------
func _quench() -> void:
	for x: float in [4.0, 16.0]:
		_stand("trough", Vector3(x, 0, 12), 0.0, Vector3(2.7, 1.2, 7.1))
		_water(Vector3(x, 0.62, 12), Vector2(2.1, 6.5), Color(0.03, 0.06, 0.07))
		_mist(Vector3(x, 0.9, 12), 1.9, 3.2, Color(0.62, 0.7, 0.74, 0.16), 10)
	_stand("mark_forge", Vector3(17.0, 0, 2.6), -0.7, Vector3(3.2, 3, 1.8))
	_light(Vector3(15.6, 2.0, 4.2), Color(1.0, 0.5, 0.2), 4.5, 11.0)
	_stand("anvil", Vector3(12.9, 0, 5.6), 0.5, Vector3(0.9, 1.2, 0.9))
	_on_wall("tool_rack", Vector2i(0, 1), Vector2i.LEFT)
	_on_wall("tool_rack", Vector2i(4, 2), Vector2i.RIGHT)
	_stand("coal_crate", Vector3(18.8, 0, 6.6), 0.3, Vector3(1.2, 1, 1.2))
	_stand("coal_crate", Vector3(1.4, 0, 2.0), -0.2, Vector3(1.2, 1, 1.2))
	_stand("barrel_large", Vector3(1.6, 0, 18.4), 0.0, Vector3(1.4, 1.6, 1.4))
	_stand("crates_stacked", Vector3(18.3, 0, 18.6), 0.4, Vector3(1.8, 1.8, 1.8))
	torch(Vector2i(0, 3), Vector2i.LEFT, true)
	torch(Vector2i(4, 4), Vector2i.RIGHT, true)
	torch(Vector2i(0, 5), Vector2i.DOWN, false)
	_person("A smith", "smith", Vector3(8.1, 0, 4.4), 0.3)
	_person("Her brother", "striker", Vector3(12.0, 0, 3.2), -0.3)
	_rest(Vector3(16.2, 0, 3.8), 3.2)
	spawn = Vector3(14.6, 0, 7.4)
	meet = Vector3(10, 0, 4.0)
	meet_r = 6.0
	shot = [Vector3(5.7, 2.5, 8.9), Vector3(10.6, 1.35, 2.6)]


## The barred door across the arch, with the heat of the Cinder Halls behind it.
func _bar() -> void:
	_door = StaticBody3D.new()
	_door.transform = stairs.on * Transform3D(Basis.IDENTITY, Vector3(0, 0, 0.42))
	add_child(_door)
	_door.add_child(Art.node("door_bar"))
	box(Vector3(2.6, 5, 0.6), Transform3D(Basis.IDENTITY, Vector3.UP * 2.5), _door)
	var l := OmniLight3D.new()
	l.light_color = Color(1.0, 0.42, 0.12)
	l.light_energy = 2.5
	l.omni_range = 5.0
	l.position = Vector3(0, 0.8, 1.0)
	_door.add_child(l)


func _unbar() -> void:
	var d := _door
	_door = null
	for c in d.find_children("*", "CollisionShape3D", true, false): c.queue_free()
	Sfx.play_at("break", d.global_position)
	var tw := d.create_tween()
	tw.tween_property(d, "position:y", -3.2, 1.6).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_callback(d.queue_free)
	_way_on()


# --- 21, the Warm Room -------------------------------------------------------------------------
func _warm() -> void:
	var c := Vector3(11.5, 0, 8.0)
	_stand("kettle", c, 0.4, Vector3(2.5, 2.2, 2.5))
	for f: Array in [[Vector3(0, 0.3, 0), 1.3], [Vector3(0.45, 0.25, 0.3), 0.9], [Vector3(-0.4, 0.25, 0.25), 0.9]]: _flame(c + f[0], f[1])
	_light(c + Vector3(0, 1.3, 2.0), Color(1.0, 0.58, 0.26), 6.0, 16.0)
	_mist(c + Vector3.UP * 1.8, 0.8, 2.4, Color(0.9, 0.82, 0.74, 0.12), 6)
	_stand("bench", c + Vector3(-3.0, 0, 0.3), PI / 2, Vector3(2.2, 0.8, 0.6))
	_stand("bench", c + Vector3(0.2, 0, -3.0), 0.05, Vector3(2.2, 0.8, 0.6))
	for b: Array in [["bedroll_red", 1.5, 5.4, 1.45], ["bedroll_blue", 1.5, 7.2, 1.6], ["bedroll_red", 1.6, 9.2, 1.5], ["bedroll_blue", 22.4, 9.6, -1.6], ["bedroll_red", 22.5, 11.4, -1.5]]: _put(b[0], Vector3(b[1], 0, b[2]), b[3])
	_on_wall("larder", Vector2i(2, 0), Vector2i.UP, Vector3(2.8, 2.6, 0.9))
	_on_wall("window_ice", Vector2i(0, 1), Vector2i.LEFT)
	_on_wall("window_ice", Vector2i(0, 3), Vector2i.LEFT)
	_on_wall("window_ice", Vector2i(5, 1), Vector2i.RIGHT)
	_on_wall("window_ice", Vector2i(5, 3), Vector2i.RIGHT)
	_stand("barrel_large", Vector3(22.4, 0, 14.6), 0.0, Vector3(1.4, 1.6, 1.4))
	_stand("table_medium_decorated_A", Vector3(6.4, 0, 13.6), 0.2, Vector3(2, 1.2, 2))
	_put("linen", Vector3(2.0, 0, 14.4))
	torch(Vector2i(3, 0), Vector2i.UP, false)
	torch(Vector2i(5, 2), Vector2i.RIGHT, true)
	torch(Vector2i(0, 2), Vector2i.LEFT, true)
	_person("The cook", "cook", c + Vector3(2.5, 0, 1.6), 0.4)
	_person("A child", "cloaked", c + Vector3(0.4, 0, 3.0), 0.0)
	var other := Folk.make("child", "Idle_B")
	add_child(other)
	other.position = Vector3(2.9, 0, 11.0)
	other.rotation.y = 1.2
	box(Vector3(0.7, 1.4, 0.7), Transform3D(Basis.IDENTITY, other.position + Vector3.UP * 0.7))
	_rest(c + Vector3(-1.0, 0, 1.4), 2.6)
	spawn = Vector3(8.0, 0, 11.6)
	meet = c + Vector3(1.0, 0, 2.6)
	meet_r = 4.4
	shot = [Vector3(7.6, 2.0, 14.6), Vector3(13.0, 1.0, 9.6)]


# --- 31, the Lantern Dock -------------------------------------------------------------------------
func _dock() -> void:
	_water(Vector3(18, WATER, 14), Vector2(150, 150), Color(0.008, 0.02, 0.026), false, true)
	for t: Vector2i in tiles:
		if _boards.has(t):
			batch("jetty", t, Transform3D(Basis.IDENTITY, pos(t)))
			for k: float in [-1.0, 1.0]: batch("pile", t, Transform3D(Basis(Vector3.UP, t.y * 1.7 + k), pos(t) + Vector3(k * 2.1, 0, 1.0)))
			continue
		for d in DungeonGen.DIRS:
			if sheer(t, d): batch("quay", t, _edge(t, d))
	for b: Array in [[13.4, 13.6, 0.12], [22.7, 11.4, PI + 0.16], [8.6, 16.6, 1.25]]: _put("boat", Vector3(b[0], WATER - 0.3, b[1]), b[2])
	for l: Array in [[15.3, 3.9, 9.6, true], [20.9, 3.5, 14.6, true], [11.8, 4.4, 15.6, false], [11.2, 4.1, 12.2, false], [25.0, 4.0, 13.4, false], [22.6, 3.6, 22.4, true], [27.5, 4.4, 17.0, false], [8.0, 3.8, 9.0, false], [30.5, 3.9, 10.5, false], [5.0, 4.2, 14.5, false]]:
		var p := Vector3(l[0], l[1], l[2])
		_put("lantern", p, l[0])
		batch("rope", tile_at(p), Transform3D(Basis.from_scale(Vector3(1, 9, 1)), p))
		if l[3]: _light(p - Vector3.UP * 1.2, theme.torch, 4.5, 13.0)
		_mirrored(Vector3(p.x, WATER + 0.02, p.z))
	_stand("storm_lamps", Vector3(12.6, 0, 24.0), 0.4, Vector3(1.4, 0.9, 1.4))
	_light(Vector3(13.2, 1.2, 24.6), theme.torch, 3.0, 9.0)
	_put("nets", Vector3(10.6, 0, 21.6))
	_stand("barrel_large", Vector3(9.6, 0, 26.2), 0.0, Vector3(1.4, 1.6, 1.4))
	_stand("crates_stacked", Vector3(29.8, 0, 26.0), 0.5, Vector3(1.8, 1.8, 1.8))
	_stand("bench", Vector3(12.4, 0, 26.6), 0.0, Vector3(2.2, 0.8, 0.6))
	_put("nets", Vector3(28.6, 0, 6.6), 1.0)
	torch(Vector2i(3, 0), Vector2i.UP, false)
	torch(Vector2i(6, 6), Vector2i.DOWN, false)
	_person("The ferryman", "ferryman", Vector3(19.2, 0, 13.2), -0.6)
	_rest(Vector3(12.8, 0, 24.2), 3.0)
	spawn = Vector3(15.2, 0, 24.4)
	meet = Vector3(18.6, 0, 13.4)
	meet_r = 4.6
	shot = [Vector3(13.6, 2.2, 18.8), Vector3(19.2, 1.2, 13.4)]


## A lamp's light on the water under it.
func _mirrored(p: Vector3) -> void:
	var m := MeshInstance3D.new()
	var q := PlaneMesh.new()
	q.size = Vector2(1.5, 4.2)
	m.mesh = q
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.albedo_texture = Game.fx._soft
	mat.albedo_color = Color(1.0, 0.72, 0.34, 0.34)
	m.material_override = mat
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.position = p
	add_child(m)


# --- 41, the Last Candle -----------------------------------------------------------------------------
func _candle() -> void:
	var desk := Vector3(4.4, 0, 7.0)
	_stand("record_desk", desk, 0.0, Vector3(2.8, 1.3, 1.3))
	_flame(desk + Vector3(-0.95, 1.52, -0.1), 0.3, Color(1.0, 0.66, 0.28))
	_light(desk + Vector3(-0.5, 2.1, 0.3), Color(1.0, 0.68, 0.34), 5.0, 9.5)
	_hero_light.omni_range = 7.0
	for b: Array in [[1.3, 11.4, 0.3], [10.9, 10.7, 2.0], [1.4, 15.0, 2.6], [10.7, 15.4, 3.4], [10.8, 6.0, 4.1], [1.3, 5.2, 1.1], [8.4, 11.2, 5.0]]: _stand("book_tower", Vector3(b[0], 0, b[1]), b[2], Vector3(1.6, 2, 1.6))
	for b: Array in [[3.0, 9.4, 0.0], [6.7, 9.0, 1.0], [8.9, 5.0, 2.0], [6.6, 5.2, 3.0], [5.6, 13.0, 4.0], [9.4, 1.6, 5.0]]: _put("dead_candles", Vector3(b[0], 0, b[1]), b[2])
	_stand("lectern", Vector3(7.7, 0, 6.6), -0.6, Vector3(0.9, 1.5, 0.6))
	_person("The scribe", "scribe", desk + Vector3(0.1, 0, -1.4), 0.0)
	_rest(desk + Vector3(-0.8, 0, 1.0), 2.4)
	spawn = Vector3(4.6, 0, 10.4)
	meet = desk
	meet_r = 4.4
	shot = [Vector3(2.0, 2.1, 10.3), Vector3(4.9, 1.25, 6.0)]


# --- 51, the Empty Chapel --------------------------------------------------------------------------------
func _chapel() -> void:
	_on_wall("rose_window", Vector2i(2, 0), Vector2i.UP)
	_light(Vector3(10, 3.6, 2.4), Color(0.82, 0.76, 1.0), 6.0, 15.0)
	_stand("altar", Vector3(10, 0, 3.2), 0.0, Vector3(3.6, 1.3, 1.7))
	for i in Refuges.GUARDS:                              # six and five, with a way through
		var x := 1.5 + i * 1.32 if i < 6 else 11.9 + (i - 6) * 1.32
		_stand("armour_laid", Vector3(x, 0, 10.4), 0.0, Vector3(0.8, 0.5, 2.3))
	for z: float in [14.4, 16.6, 18.8, 21.0]:
		for x: float in [4.4, 15.6]: _stand("pew", Vector3(x, 0, z), 0.0, Vector3(5.0, 1.4, 0.7))
	torch(Vector2i(0, 2), Vector2i.LEFT, true)
	torch(Vector2i(4, 4), Vector2i.RIGHT, true)
	torch(Vector2i(0, 4), Vector2i.LEFT, false)
	_look_at("the armor", Vector3(10, 0, 10.4), 2.6)
	_rest(Vector3(10, 0, 4.6), 2.8)
	spawn = Vector3(10, 0, 6.6)
	meet = Vector3(10, 0, 10.4)
	meet_r = 4.0
	shot = [Vector3(13.2, 3.4, 15.6), Vector3(6.6, 0.3, 9.4)]


# --- 61, the Queen's Garden ---------------------------------------------------------------------------------
func _garden() -> void:
	_sky(Color(0.27, 0.46, 0.76), Color(0.72, 0.8, 0.84), Vector2(50, 420), 0.95, 1.35, Vector3(-52, 38, 0))
	_stair_house()
	_stand("fountain", Vector3(16.0, 0, 11.6), 0.0, Vector3(3.0, 1.2, 3.0))
	_water(Vector3(16.0, 0.56, 11.6), Vector2(2.6, 2.6), Color(0.1, 0.2, 0.22), true)
	_stand("oak_a", Vector3(21.0, 0, 3.8), 0.4, Vector3(0.9, 4, 0.9), 0.95)
	_stand("oak_b", Vector3(2.8, 0, 20.4), 1.9, Vector3(0.9, 4, 0.9), 0.85)
	var beds := [["flower_bed", 11.4, 7.6, 0.0], ["flower_bed", 18.2, 18.4, 0.0], ["flower_bed", 1.8, 12.6, PI / 2], ["flower_bed", 22.2, 12.4, PI / 2], ["mushroom_bed", 14.6, 17.4, 0.3], ["mushroom_bed", 1.9, 7.4, 1.5], ["mushroom_bed", 13.9, 2.0, -0.1]]
	for b: Array in beds: _stand(b[0], Vector3(b[1], 0, b[2]), b[3], Vector3(3.3, 0.8, 1.6) if b[0] == "flower_bed" else Vector3(2.5, 0.9, 1.3))
	_stand("stone_bench", Vector3(17.6, 0, 6.0), 0.35, Vector3(2.4, 0.9, 0.7))
	for b: Array in [[22.6, 20.6, 0.4], [22.4, 7.6, 2.0], [1.4, 16.4, 1.0], [10.2, 1.2, 3.0]]: _put("bush_a", Vector3(b[0], 0, b[1]), b[2])
	for b: Array in [[5.0, 2.0, 0.6], [8.0, 2.2, 2.4], [6.6, 4.8, 4.0]]: _put("bits_roots", Vector3(b[0], 0, b[1]), b[2], 0.8)
	_put("toadstools", Vector3(3.2, 0, 1.6), 0.5, 0.8)
	var clear := [[16.0, 11.6, 1.9], [17.6, 6.0, 1.0]] + beds.map(func(b: Array) -> Array: return [b[1], b[2], 1.3])
	var grown := {"grass": [], "flowers": []}
	for i in 3400 if Game.setting("quality") > 0 else 900:
		var p := Vector3(rng.randf() * 24.0, 0, rng.randf() * 24.0)
		if tiles.get(tile_at(p), -1) == -1 or clear.any(func(c: Array) -> bool: return Vector2(p.x - c[0], p.z - c[1]).length() < c[2]): continue
		grown["flowers" if i % 14 == 0 else "grass"].append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(0.7, 1.15)), p))
	for id: String in grown:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = Art.mesh(id)
		mm.instance_count = grown[id].size()
		for i in mm.instance_count: mm.set_instance_transform(i, grown[id][i])
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.material_override = Outdoors._blades()
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
	_person("The gardener", "gardener", Vector3(12.7, 0, 13.4), -0.9)
	_rest(Vector3(17.4, 0, 7.0), 2.7)
	spawn = Vector3(16.6, 0, 8.6)
	meet = Vector3(11.6, 0, 13.4)
	meet_r = 4.6
	shot = [Vector3(7.6, 2.2, 17.4), Vector3(12.8, 1.3, 12.8)]


# --- 71, the Servants' Passage ----------------------------------------------------------------------------------
func _servants() -> void:
	var gold := Color(1.0, 0.74, 0.34)
	for e: Array in [[Vector2i(0, 7), Vector2i.LEFT, true], [Vector2i(0, 6), Vector2i.RIGHT, false], [Vector2i(1, 5), Vector2i.UP, true], [Vector2i(2, 5), Vector2i.RIGHT, false], [Vector2i(2, 4), Vector2i.LEFT, false], [Vector2i(4, 2), Vector2i.RIGHT, true], [Vector2i(4, 3), Vector2i.RIGHT, false], [Vector2i(3, 3), Vector2i.DOWN, false], [Vector2i(2, 2), Vector2i.LEFT, false], [Vector2i(2, 1), Vector2i.RIGHT, true]]:
		_on_wall("gold_cracks", e[0], e[1])
		if e[2]: _light(_edge(e[0], e[1]) * Vector3(0, 2.1, 1.1), gold, 3.6, 8.0)
	_stand("stove", Vector3(18.0, 0, 9.1), 0.0, Vector3(1.4, 1.8, 1.0))
	_light(Vector3(17.6, 1.4, 11.0), Color(1.0, 0.58, 0.28), 3.6, 9.0)
	_put("washing", Vector3(14.0, 0, 15.5))
	_put("bedroll_blue", Vector3(18.7, 0, 12.6), 0.1)
	_put("bedroll_red", Vector3(17.2, 0, 12.8), -0.05)
	_put("linen", Vector3(13.2, 0, 9.0))
	_put("linen", Vector3(1.2, 0, 21.4), 1.0)
	_stand("box_large", Vector3(14.9, 0, 9.1), 0.2, Vector3(1.2, 1.2, 1.2))
	_put("candle_triple", Vector3(14.9, 1.2, 9.1))
	_person("A maid", "maid", Vector3(11.4, 0, 9.8), 0.4)
	_person("A footman", "footman", Vector3(13.2, 0, 13.0), 0.0)
	_rest(Vector3(17.8, 0, 10.0), 2.7)
	spawn = Vector3(16.0, 0, 11.4)
	meet = Vector3(10.8, 0, 11.4)
	meet_r = 4.4
	shot = [Vector3(17.2, 2.2, 13.4), Vector3(11.4, 1.1, 11.6)]


# --- 81, the Broken Balcony ---------------------------------------------------------------------------------------
func _balcony() -> void:
	_sky(Color(0.13, 0.16, 0.25), Color(0.6, 0.5, 0.46), Vector2(260, 1900), 0.9, 1.35, Vector3(-27, 28, 0))
	Game.camera.rest = -0.36
	Game.camera.pitch = -0.36
	for t: Vector2i in tiles:
		for d in DungeonGen.DIRS:
			if sheer(t, d): batch("broken_edge", t, _edge(t, d))
	_kingdom()
	_stair_house()
	var fire := Vector3(12.8, 0, 8.4)
	_stand("campfire", fire, 0.0, Vector3(1.3, 0.6, 1.3))
	_flame(fire + Vector3.UP * 0.2, 1.3)
	_flame(fire + Vector3(0.2, 0.15, 0.15), 0.9)
	_light(fire + Vector3.UP * 1.3, Color(1.0, 0.55, 0.24), 5.0, 12.0)
	_put("bedroll_blue", Vector3(9.4, 0, 6.6), 0.7)
	_put("stump", Vector3(4.9, 0, 5.0))
	box(Vector3(1.4, 2, 1.4), Transform3D(Basis.IDENTITY, Vector3(4.9, 1, 5.0)))
	_put("bits_rubble", Vector3(7.0, 0, 5.4), 0.5)
	_put("bits_rubble", Vector3(20.6, 0, 9.0), 2.5)
	_put("slates", Vector3(21.6, 0, 17.8), 0.4)
	_stand("crates_stacked", Vector3(22.2, 0, 14.4), 0.3, Vector3(1.8, 1.8, 1.8))
	_stand("barrel_large", Vector3(5.6, 0, 18.4), 0.0, Vector3(1.4, 1.6, 1.4))
	torch(Vector2i(1, 2), Vector2i.LEFT, false)
	torch(Vector2i(5, 4), Vector2i.DOWN, true)
	banner("hang_torn_grey", Vector2i(1, 4), Vector2i.LEFT)
	_person("The last guard", "last_guard", Vector3(10.8, 0, 11.4), 0.6)
	_rest(fire, 2.7)
	spawn = Vector3(13.4, 0, 10.8)
	meet = Vector3(11.0, 0, 11.8)
	meet_r = 4.6
	shot = [Vector3(7.0, 2.3, 15.4), Vector3(12.2, 1.2, 10.0)]
	glance = {7: [Vector3(12.0, 5.6, 9.0), Vector3(24.0, -4.0, -13.0)]}         # "Look out there"


## What lies below: fields, a river, villages, the wall and the woods, and mountains round it all.
## Under the open sky one sees over the wall what the stairs up run through.
func _stair_house() -> void:
	var house := Art.node("stair_house")
	add_child(house)
	house.transform = stairs.on


func _kingdom() -> void:
	var land := FastNoiseLite.new()
	land.seed = 5
	land.frequency = 0.004
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	const STEP := 20.0
	const HALF := 60
	var height := func(x: float, z: float) -> float: return VALLEY + 14.0 * land.get_noise_2d(x, z) + 190.0 * smoothstep(560.0, 1050.0, Vector2(x, z).length()) * (0.55 + 0.75 * absf(land.get_noise_2d(x * 1.7 + 900.0, z * 1.7)))
	var river := func(x: float) -> float: return -335.0 + 45.0 * sin(x * 0.011) + 22.0 * sin(x * 0.031)
	var dice := RandomNumberGenerator.new()
	dice.seed = 12
	var tall := PackedFloat32Array()
	for j in range(-HALF, HALF + 1):
		for i in range(-HALF, HALF + 1): tall.append(height.call(i * STEP, j * STEP))
	for j in range(-HALF, HALF):
		for i in range(-HALF, HALF):
			var x := i * STEP
			var z := j * STEP
			var far := Vector2(x, z).length()
			var c: Color = [Color(0.15, 0.185, 0.085), Color(0.235, 0.205, 0.105), Color(0.115, 0.15, 0.075), Color(0.19, 0.165, 0.09), Color(0.13, 0.17, 0.08)][absi(hash([floori((x + 70.0 * land.get_noise_2d(z, x)) / 58.0), floori((z + 90.0 * land.get_noise_2d(x, -z)) / 44.0)])) % 5]
			if absf(z - river.call(x)) < 15.0: c = Color(0.36, 0.36, 0.4)
			c = c.lerp(Color(0.1, 0.12, 0.08), smoothstep(380.0, 560.0, far)).lerp(Color(0.2, 0.2, 0.24), smoothstep(640.0, 900.0, far)) * dice.randf_range(0.93, 1.07)
			st.set_color(Color(c, 1.0))
			for q: Array in [[0, 0], [1, 0], [1, 1], [0, 0], [1, 1], [0, 1]]:
				var px := (i + int(q[0])) * STEP
				var pz := (j + int(q[1])) * STEP
				st.add_vertex(Vector3(px, tall[(j + int(q[1]) + HALF) * (HALF * 2 + 1) + i + int(q[0]) + HALF], pz))
	st.generate_normals()
	var m := MeshInstance3D.new()
	m.mesh = st.commit()
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 1.0
	m.material_override = mat
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.position = Vector3(14, 0, 10)
	add_child(m)
	var there := {"house_a": [], "house_b": [], "pine_a": [], "wall_tower": [], "gatehouse": []}
	var place := func(id: String, x: float, z: float, yaw: float, size: float) -> void:
		there[id].append(Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * size), Vector3(x + 14.0, height.call(x, z) - 0.4, z + 10.0)))
	for v: Array in [[25.0, -235.0, 58.0, 46], [165.0, -215.0, 44.0, 26], [-115.0, -270.0, 46.0, 28], [265.0, -80.0, 44.0, 26], [250.0, 70.0, 40.0, 20], [110.0, -420.0, 50.0, 26]]:      # x, z, how wide, houses
		for i: int in v[3]:
			var a := dice.randf() * TAU
			var r: float = sqrt(dice.randf()) * v[2]
			place.call("house_a" if i % 3 else "house_b", v[0] + sin(a) * r, v[1] + cos(a) * r, dice.randf() * TAU, 1.5)
	for i in 480:
		var a := dice.randf() * TAU
		var r := dice.randf_range(110.0, 560.0)
		var x := sin(a) * r
		var z := cos(a) * r
		if land.get_noise_2d(x * 2.0, z * 2.0) > 0.08 and absf(z - river.call(x)) > 22.0: place.call("pine_a", x, z, a, dice.randf_range(1.3, 2.4))
	for i in 13: place.call("gatehouse" if i == 6 else "wall_tower", 30.0 + sin(i * 0.2 - 1.2) * -20.0 + (i - 6) * 26.0, -165.0 - cos(i * 0.26 - 1.56) * 25.0, 0.0, 1.2)
	for id: String in there:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = Art.mesh("far_" + id)
		mm.instance_count = there[id].size()
		for i in mm.instance_count: mm.set_instance_transform(i, there[id][i])
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.material_override = Art.material("prop", Color.WHITE)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)


# --- 91, the Ember Keeper's Room -------------------------------------------------------------------------------------
func _keeper() -> void:
	var fire := Vector3(6.6, 0, 9.8)
	_stand("fire_bowl", fire, 0.0, Vector3(1.1, 1.2, 1.1))
	_flame(fire + Vector3.UP * 0.92, 0.85)
	_light(fire + Vector3.UP * 1.9, Color(1.0, 0.5, 0.2), 4.5, 12.0)
	_stand("keeper_bed", Vector3(1.6, 0, 13.4), 0.0, Vector3(1.6, 1, 2.5))
	_stand("great_lens", Vector3(16.8, 0, 9.6), -0.8, Vector3(2.2, 2.6, 0.8))
	_stand("orders", Vector3(18.2, 0, 13.6), -PI / 2, Vector3(2.0, 1.2, 0.9))
	_stand("barrel_large", Vector3(1.4, 0, 9.0), 0.0, Vector3(1.4, 1.6, 1.4))
	_put("book_stack", Vector3(3.2, 0, 14.4), 0.7)
	_on_wall("shelf_small_candles", Vector2i(0, 2), Vector2i.UP)
	_put("dead_candles", Vector3(8.0, 0, 14.8), 1.0, 0.7)
	torch(Vector2i(4, 2), Vector2i.UP, false)
	var stick := Art.node("stick")
	add_child(stick)
	stick.scale = Vector3.ONE * 1.25
	stick.position = Vector3(12.9, 0.25, 1.15)
	stick.rotation = Vector3(-0.32, 0.5, 0.06)
	_light(Vector3(12.6, 2.0, 2.6), Color(1.0, 0.72, 0.5), 2.6, 4.5)
	_look_at("the walking stick", Vector3(12.9, 0, 1.4), 2.0)
	_rest(fire, 2.7)
	spawn = Vector3(8.4, 0, 11.0)
	meet = Vector3(12.0, 0, 2.2)
	meet_r = 4.4
	shot = [Vector3(8.4, 1.9, 5.8), Vector3(12.9, 0.85, 1.6)]

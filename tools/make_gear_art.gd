extends SceneTree
## Photographs every piece of gear for the inventory: assets/gear/<id>.png, ids from Loot.art_id().
## Weapons, armour, most boots and most helms are the real in-game models (armour and boots are cut out of the hero
## bodies). Rings, amulets, gloves and the rest are never drawn on the hero as such, so they are modelled here.
## Needs a window, not --headless. Run after bake_art.gd:
##   godot --path . --rendering-method forward_plus -s tools/make_gear_art.gd          (add "-- ring_band ..." for only some)
##   godot --headless --import
##
## <id>_accent.png holds only the part that takes the rarity colour (gems, capes), drawn over the plain picture.

enum { METAL = 5, LEATHER = 6, CLOTH = 7, BONE = 8 }
const OUT := "res://assets/gear/"
const PX := 256
const SS := 4                                         ## rendered this much larger, then scaled down
const MARGIN := 1.10
const SCALE := {METAL: 0.8, LEATHER: 0.9, CLOTH: 2.2, BONE: 0.7}
const GOLD := Color(0.72, 0.52, 0.26)
const SILVER := Color(0.6, 0.6, 0.62)
const IRON := Color(0.5, 0.5, 0.52)
const HIDE := Color(0.36, 0.25, 0.18)
const HERO := {"plate": "Knight", "hide": "Barbarian", "leather": "Rogue_Hooded", "robe": "Mage"}
const TORSO := ["hips", "spine", "chest", "upperarm"]
const FOOT := ["upperleg", "lowerleg", "foot", "toes"]

var vp: SubViewport
var cam: Camera3D
var stage: Node3D
var accents: Array[MeshInstance3D] = []


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	_studio()
	await process_frame
	var only := OS.get_cmdline_user_args()
	var todo := {}
	for w: String in ["sword_1handed", "axe_1handed", "Skeleton_Blade", "sword_2handed", "axe_2handed", "sword_2handed_color"]: todo["weapon_" + w] = _weapon.bind(w)
	for w: String in ["dagger", "Skeleton_Axe"]: todo["weapon_" + w] = _pair.bind(w)
	for c: String in HERO:
		todo["chest_" + c] = _chest.bind(c)
		todo["gloves_" + c] = _gloves.bind(c)
		todo["boots_" + c] = _boots.bind(c) if c != "robe" else _sandals
	todo.merge({"helm_greathelm": _worn_helm.bind("Knight"), "helm_beast_hood": _worn_helm.bind("Barbarian"), "helm_pointed_hat": _worn_helm.bind("Mage"), "helm_cowl": _cowl,
		"helm_sallet": _sallet, "helm_horned_cap": _horned_cap, "helm_mask": _mask, "helm_circlet": _circlet,
		"ring_band": _band, "ring_signet": _signet, "ring_loop": _loop,
		"amulet_pendant": _pendant, "amulet_reliquary": _reliquary, "amulet_locket": _locket})
	var n := 0
	for id: String in todo:
		if not only.is_empty() and not id in only: continue
		stage = Node3D.new()
		vp.add_child(stage)
		accents = []
		(todo[id] as Callable).call()
		await _shoot(id)
		stage.free()
		n += 1
	print("%d gear pictures written to %s" % [n, OUT])
	quit()


# --- studio --------------------------------------------------------------------------------
func _studio() -> void:
	vp = SubViewport.new()
	vp.size = Vector2i(PX, PX) * SS
	vp.own_world_3d = true
	vp.transparent_bg = true
	vp.msaa_3d = Viewport.MSAA_4X
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	var sky := Sky.new()
	var sm := ProceduralSkyMaterial.new()                 # what the metal reflects: hearth below, cold hall above
	sm.sky_top_color = Color(0.5, 0.58, 0.72)
	sm.sky_horizon_color = Color(0.95, 0.9, 0.85)
	sm.ground_horizon_color = Color(0.7, 0.45, 0.28)
	sm.ground_bottom_color = Color(0.12, 0.07, 0.05)
	sky.sky_material = sm
	var e := Environment.new()
	e.background_mode = Environment.BG_CLEAR_COLOR
	e.sky = sky
	e.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	e.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	e.ambient_light_energy = 0.9
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	e.tonemap_exposure = 1.0
	var we := WorldEnvironment.new()
	we.environment = e
	vp.add_child(we)
	for l: Array in [[Vector3(-38, -38, 0), Color(1.0, 0.93, 0.84), 2.0], [Vector3(-15, 140, 0), Color(0.55, 0.7, 1.0), 1.8], [Vector3(20, 65, 0), Color(1.0, 0.6, 0.32), 0.9]]:
		var d := DirectionalLight3D.new()
		d.rotation_degrees = l[0]
		d.light_color = l[1]
		d.light_energy = l[2]
		vp.add_child(d)
	cam = Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.near = 0.01
	vp.add_child(cam)
	cam.position.z = 20.0
	cam.make_current()


func _shoot(id: String) -> void:
	var lo := Vector2(INF, INF)                           # frame whatever is on the stage
	var hi := -lo
	for mi: MeshInstance3D in stage.find_children("*", "MeshInstance3D", true, false):
		for s in mi.mesh.get_surface_count():
			for v: Vector3 in mi.mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX]:
				var p := mi.transform * v
				lo = lo.min(Vector2(p.x, p.y))
				hi = hi.max(Vector2(p.x, p.y))
	var mid := (lo + hi) * 0.5
	cam.position = Vector3(mid.x, mid.y, 20)
	cam.size = maxf(hi.x - lo.x, hi.y - lo.y) * MARGIN
	var im := await _grab()
	im.save_png(OUT + id + ".png")
	_import_as(id)
	if accents.is_empty(): return
	var grey := accents[0].material_override is StandardMaterial3D          # stones take the pure rarity colour, cloth keeps its own
	for mi: MeshInstance3D in stage.find_children("*", "MeshInstance3D", true, false): mi.material_override = _flat(Color.WHITE if mi in accents else Color.BLACK)
	var mask := await _grab()
	for y in PX:
		for x in PX:
			var c := im.get_pixel(x, y)
			var m := mask.get_pixel(x, y)
			if grey: c = Color(1, 1, 1) * clampf(c.get_luminance() * 1.25, 0.0, 1.0)
			im.set_pixel(x, y, Color(c, m.r * m.a))
	im.save_png(OUT + id + "_accent.png")
	_import_as(id + "_accent")


func _grab() -> Image:
	for i in 3: await process_frame
	await RenderingServer.frame_post_draw
	var im := vp.get_texture().get_image()
	im.convert(Image.FORMAT_RGBA8)
	im.fix_alpha_edges()
	im.resize(PX, PX, Image.INTERPOLATE_LANCZOS)
	return im


## Mipmaps, because the cells show these much smaller than they are.
func _import_as(id: String) -> void:
	var f := OUT + id + ".png.import"
	if FileAccess.file_exists(f): return
	FileAccess.open(f, FileAccess.WRITE).store_string("[remap]\n\nimporter=\"texture\"\ntype=\"CompressedTexture2D\"\n\n[params]\n\ncompress/mode=0\nmipmaps/generate=true\ndetect_3d/compress_to=0\n")


# --- materials -------------------------------------------------------------------------------
func _surface(rim := Color(0.16, 0.15, 0.15)) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/surface_actor.gdshader")
	m.set_shader_parameter("albedo_tex", load("res://assets/surfaces/albedo.png"))
	m.set_shader_parameter("normal_tex", load("res://assets/surfaces/normal_rough.png"))
	m.set_shader_parameter("rim", rim)
	return m


func _flat(c: Color, cull := BaseMaterial3D.CULL_BACK) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = c
	m.cull_mode = cull
	return m


func _gem_mat() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.62, 0.62, 0.62)
	m.metallic = 0.75
	m.roughness = 0.12
	m.emission_enabled = true
	m.emission = Color(0.12, 0.12, 0.12)
	return m


func _show(mesh: Mesh, at := Transform3D.IDENTITY, mat: Material = null, accent := false) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat if mat else _surface()
	mi.transform = at
	stage.add_child(mi)
	if accent: accents.append(mi)
	return mi


func _turn(x: float, y: float, z := 0.0) -> Basis: return Basis.from_euler(Vector3(deg_to_rad(x), deg_to_rad(y), deg_to_rad(z)))


# --- weapons: the meshes the hero holds ---------------------------------------------------------
func _weapon(id: String) -> void:
	_show(load("res://assets/baked/%s.res" % id), Transform3D(_turn(0, 0, -42) * _turn(0, -28), Vector3.ZERO))


func _pair(id: String) -> void:
	var m: Mesh = load("res://assets/baked/%s.res" % id)
	var box := m.get_aabb()
	for s: float in [-1.0, 1.0]:
		var b := _turn(0, 0, -36 * s) * _turn(0, -24 if s > 0 else 156)
		_show(m, Transform3D(b, b * Vector3(0, -box.position.y - box.size.y * 0.3, 0) + Vector3(0, 0, s * 0.25)))


# --- pieces cut out of the hero bodies ------------------------------------------------------------
## Triangles of a hero model that keep(bone name, layer, surface name, colour) accepts, cut clean at the planes
## (rest pose, the side a plane points to stays). move(point, weight per bone name) may pose them afterwards.
func _cut(hero: String, keep: Callable, planes: Array[Plane] = [], move := Callable(), flip := false) -> ArrayMesh:
	var scn: Node = load("res://assets/baked/%s.scn" % hero).instantiate()
	var body: MeshInstance3D = scn.find_child("Body", true, false)
	var names: Array[String] = []
	for i in body.skin.get_bind_count(): names.append(String(body.skin.get_bind_name(i)))
	var st := _begin()
	for s in body.mesh.get_surface_count():
		var a := body.mesh.surface_get_arrays(s)
		var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX]
		for t in range(0, ix.size(), 3):
			var poly: Array = []                          # [point, normal, uv, colour, weights] per corner
			var sum := {}
			for k in 3:
				var i := ix[t + k]
				var w := {}
				for j in 4:
					var bn := names[a[Mesh.ARRAY_BONES][i * 4 + j]]
					var x: float = a[Mesh.ARRAY_WEIGHTS][i * 4 + j]
					if x > 0.0:
						w[bn] = w.get(bn, 0.0) + x
						sum[bn] = sum.get(bn, 0.0) + x
				poly.append([a[Mesh.ARRAY_VERTEX][i], a[Mesh.ARRAY_NORMAL][i], a[Mesh.ARRAY_TEX_UV][i], a[Mesh.ARRAY_COLOR][i], w])
			var top := ""
			for bn: String in sum:
				if top == "" or sum[bn] > sum[top]: top = bn
			var col: Color = poly[0][3]
			if not keep.call(top, int(col.a * 16.0), body.mesh.surface_get_name(s), col): continue
			for pl in planes: poly = _clip(poly, pl)
			for k in range(1, poly.size() - 1):
				for q: Array in ([poly[0], poly[k + 1], poly[k]] if flip else [poly[0], poly[k], poly[k + 1]]):
					var p: Vector3 = q[0]
					var n: Vector3 = q[1]
					if move.is_valid():
						n = (move.call(p + n * 0.01, q[4]) - move.call(p, q[4])).normalized()
						p = move.call(p, q[4])
					st.set_color(q[3])
					st.set_uv(q[2])
					st.set_normal(-n if flip else n)
					st.add_vertex(p)
	st.index()
	st.generate_tangents()
	scn.free()
	return st.commit()


func _clip(poly: Array, pl: Plane) -> Array:
	var out := []
	for i in poly.size():
		var a: Array = poly[i]
		var b: Array = poly[(i + 1) % poly.size()]
		var da := pl.distance_to(a[0])
		var db := pl.distance_to(b[0])
		if da >= 0.0: out.append(a)
		if (da >= 0.0) != (db >= 0.0):
			var k := da / (da - db)
			var w := {}
			for n: String in a[4]: w[n] = a[4][n] * (1.0 - k)
			for n: String in b[4]: w[n] = w.get(n, 0.0) + b[4][n] * k
			out.append([a[0].lerp(b[0], k), a[1].lerp(b[1], k).normalized(), a[2].lerp(b[2], k), a[3].lerp(b[3], k), w])
	return out


## A cut mesh is open where the body was: line it with darkness.
func _hollow(mesh: Mesh, at: Transform3D) -> void:
	_show(mesh, at)
	_show(mesh, at, _flat(Color(0.03, 0.022, 0.02), BaseMaterial3D.CULL_FRONT))


func _bone(b: String) -> String: return b.get_slice(".", 0)


func _arms_down(p: Vector3, w: Dictionary) -> Vector3:
	for s: String in ["l", "r"]:
		var k := 0.0
		for b: String in ["upperarm", "lowerarm", "wrist", "hand", "handslot"]: k += w.get(b + "." + s, 0.0)
		var d := 1.0 if s == "l" else -1.0
		var at := Vector3(0.212 * d, 1.434, 0)
		if k > 0.0: p = p.lerp(at + Basis(Vector3.BACK, -d * deg_to_rad(58)) * (p - at), k)
	return p


func _chest(cls: String) -> void:
	var at := Transform3D(_turn(8, 24), Vector3.ZERO)
	var sleeve := 0.47 if cls != "robe" else 0.79
	var planes: Array[Plane] = [Plane(Vector3.LEFT, -sleeve), Plane(Vector3.RIGHT, -sleeve)]
	_hollow(_cut(HERO[cls], func(b: String, l: int, s: String, _c: Color) -> bool: return s == "body" and _bone(b) in TORSO + ["lowerarm"] and not (l == BONE and _bone(b) == "lowerarm"), planes, _arms_down), at)
	var cape := func(_b: String, _l: int, s: String, _c: Color) -> bool: return s == "cape"
	for flip in [false, true]: _show(_cut(HERO[cls], cape, [] as Array[Plane], _arms_down, flip), at, null, true)


## A left and a right glove, back of the hand to the camera.
func _gloves(cls: String) -> void:
	var skin: Color = {"plate": Color(0.24, 0.17, 0.13), "hide": HIDE, "leather": Color(0.22, 0.17, 0.15), "robe": Color(0.5, 0.44, 0.36)}[cls]
	var layer := CLOTH if cls == "robe" else LEATHER
	for d: float in [-1.0, 1.0]:
		_pose = Transform3D(_turn(4, -14 * d, -11 * d), Vector3(d * 0.47, 0, -0.12 * d))
		var st := _begin()
		var tips := []
		for i in 4:                                                             # fingers, curling a little away from us
			var x := (-0.21 + 0.14 * i) * d
			var len: float = [0.40, 0.47, 0.44, 0.33][i]
			var root_y: float = [0.20, 0.23, 0.22, 0.17][i]
			var fing := func(t: float) -> Vector3: return Vector3(x * (1.0 + 0.16 * t), root_y + len * t, 0.02 - 0.16 * t * t)
			_tube(st, fing, func(t: float) -> Vector2: return Vector2(0.074, 0.074) * sqrt(maxf(1.0 - pow(maxf(t - 0.82, 0.0) / 0.18, 2.0), 0.0)) * (1.0 - 0.12 * t), skin, layer, 40, 14, Vector3.RIGHT)
			tips.append(fing)
		var thumb := func(t: float) -> Vector3: return Vector3((-0.20 - 0.25 * sin(t * 1.5)) * d, -0.16 + 0.42 * t, 0.05 - 0.05 * t)
		_tube(st, thumb, func(t: float) -> Vector2: return Vector2(0.092, 0.085) * sqrt(maxf(1.0 - pow(maxf(t - 0.8, 0.0) / 0.2, 2.0), 0.0)), skin, layer, 40, 14, Vector3.RIGHT)
		_ball(st, Vector3(0, 0.02, 0), Vector3(0.31, 0.33, 0.15), skin, layer, 40)
		var flat := Transform3D(Basis.from_scale(Vector3(1, 1, 0.72)), Vector3.ZERO)
		match cls:
			"plate":
				for i in 4:                                                     # lames over every finger, a knuckle row, the back plate
					for k in 3:
						var p: Vector3 = tips[i].call(0.14 + 0.29 * k)
						_ball(st, p + Vector3(0, 0, 0.035), Vector3(0.082 - 0.006 * k, 0.082, 0.062), IRON, METAL, 18)
					_ball(st, tips[i].call(-0.10) + Vector3(0, 0, 0.09), Vector3(0.068, 0.068, 0.06), GOLD, METAL, 16)
				for k in 2: _ball(st, thumb.call(0.42 + 0.34 * k) + Vector3(0, 0, 0.04), Vector3(0.095, 0.095, 0.07), IRON, METAL, 18)
				for k in 3: _ball(st, Vector3(0, 0.10 - 0.13 * k, 0.05), Vector3(0.325 - 0.025 * k, 0.12, 0.155), IRON, METAL, 32)
				_lathe(st, [Vector2(0.22, -0.20), Vector2(0.25, -0.28), Vector2(0.31, -0.50), Vector2(0.39, -0.74), Vector2(0.36, -0.74), Vector2(0.2, -0.3)], IRON, METAL, flat)
				_lathe(st, [Vector2(0.385, -0.70), Vector2(0.415, -0.72), Vector2(0.415, -0.76), Vector2(0.38, -0.78), Vector2(0.35, -0.75)], GOLD, METAL, flat)
			"hide":
				_lathe(st, [Vector2(0.22, -0.18), Vector2(0.27, -0.26), Vector2(0.29, -0.46), Vector2(0.27, -0.50), Vector2(0.1, -0.48)], skin, LEATHER, flat)
				for row in 2:                                                   # tufts of fur at the cuff
					for i in 22:
						var a := (i + 0.5 * row) / 22.0 * TAU
						var from := flat * Vector3(sin(a) * 0.28, -0.42 - 0.06 * row, cos(a) * 0.28)
						var to := flat * Vector3(sin(a) * 0.37, -0.64 - 0.07 * row, cos(a) * 0.37)
						_tube(st, func(t: float) -> Vector3: return from.lerp(to, t) + Vector3(0, 0.03 * sin(t * PI), 0), func(t: float) -> Vector2: return Vector2.ONE * 0.058 * (1.02 - t), Color(0.56, 0.5, 0.42), BONE, 6, 8)
				_tube(st, func(t: float) -> Vector3: return flat * Vector3(sin(t * TAU) * 0.30, -0.36, cos(t * TAU) * 0.30), func(_t: float) -> Vector2: return Vector2(0.05, 0.022), HIDE.darkened(0.45), LEATHER, 48, 10, Vector3.UP)
				for i in 4: _tube(st, func(t: float) -> Vector3: return tips[i].call(-0.04) + Vector3(0, 0.02 * t, 0.05 + 0.14 * t), func(t: float) -> Vector2: return Vector2.ONE * 0.06 * (1.02 - t), IRON, METAL, 6, 12, Vector3.RIGHT)     # studs
			_:
				var cloth := Color(0.40, 0.29, 0.20) if cls == "leather" else Color(0.56, 0.5, 0.41)
				_lathe(st, [Vector2(0.22, -0.18), Vector2(0.23, -0.30), Vector2(0.255, -0.72), Vector2(0.1, -0.70)], skin, layer, flat)
				for k in 7:                                                     # bandage turns up the forearm and over the palm
					var y := -0.68 + 0.115 * k
					var rad := 0.268 - 0.007 * k if k < 5 else 0.27 + 0.03 * (k - 5)
					_tube(st, func(t: float) -> Vector3: return Vector3(sin(t * TAU) * rad, y + 0.055 * sin(t * TAU + k * 1.7), cos(t * TAU) * rad * (0.74 if k < 5 else 0.56)), func(_t: float) -> Vector2: return Vector2(0.062, 0.02), cloth.darkened(0.16 * (k % 2)), layer, 56, 10, Vector3.UP)
				for i in 4: _tube(st, func(t: float) -> Vector3: return tips[i].call(0.30) + Vector3(sin(t * TAU) * 0.078, 0.02 * sin(t * TAU + i), cos(t * TAU) * 0.078), func(_t: float) -> Vector2: return Vector2(0.05, 0.012), cloth, layer, 24, 8, Vector3.UP)
				if cls == "robe": _tube(st, func(t: float) -> Vector3: return flat * Vector3(sin(t * TAU) * 0.28, -0.72, cos(t * TAU) * 0.28), func(_t: float) -> Vector2: return Vector2(0.06, 0.03), GOLD, METAL, 56, 10, Vector3.UP)
				else: _ball(st, Vector3(0.02, -0.36, 0.19), Vector3(0.055, 0.055, 0.035), IRON, METAL, 14)
		_place(st)


func _sandals() -> void:
	for d: float in [-1.0, 1.0]:
		_pose = Transform3D(_turn(34, 38), Vector3(d * 0.27, d * -0.04, d * -0.15))
		var st := _begin()
		var edge := func(t: float, k: float, y: float) -> Vector3:              # outline of a sole, toes at +Z
			var a := t * TAU
			var z := cos(a) * 0.56
			return Vector3((sin(a) * (0.175 + 0.055 * smoothstep(-0.2, 0.4, z) - 0.03 * exp(-pow((z + 0.05) / 0.16, 2.0))) + 0.02 * d) * k, y, z * k)
		_sheet(st, func(u: float, v: float) -> Vector3: return edge.call(u, v, 0.05), 64, 8, HIDE.lightened(0.12), LEATHER)
		_sheet(st, func(u: float, v: float) -> Vector3: return edge.call(u, 1.0, lerpf(0.05, -0.05, v)), 64, 2, HIDE.darkened(0.45), LEATHER)
		var strap := func(z: float, h: float, lean: float) -> void:
			_tube(st, func(t: float) -> Vector3: return Vector3(-cos(t * PI) * 0.205 + 0.02 * d, 0.03 + sin(t * PI) * h, z + lean * sin(t * PI)), func(_t: float) -> Vector2: return Vector2(0.045, 0.016), HIDE, LEATHER, 36, 10, Vector3.BACK)
		strap.call(0.34, 0.17, -0.03)
		strap.call(0.18, 0.24, -0.05)
		strap.call(-0.08, 0.36, -0.14)
		_tube(st, func(t: float) -> Vector3: return Vector3(sin(t * TAU) * 0.18 + 0.02 * d, 0.40 + 0.03 * cos(t * TAU), -0.31 + cos(t * TAU) * 0.20), func(_t: float) -> Vector2: return Vector2(0.045, 0.016), HIDE, LEATHER, 56, 10, Vector3.UP)      # ankle
		for s: float in [-1.0, 1.0]: _tube(st, func(t: float) -> Vector3: return Vector3((0.17 + 0.01 * t) * s + 0.02 * d, lerpf(0.03, 0.40, t), -0.32), func(_t: float) -> Vector2: return Vector2(0.045, 0.016), HIDE, LEATHER, 10, 10, Vector3.BACK)
		_tube(st, func(t: float) -> Vector3: return Vector3(0.02 * d, lerpf(0.26, 0.42, t), lerpf(0.13, -0.12, t)), func(_t: float) -> Vector2: return Vector2(0.035, 0.014), HIDE, LEATHER, 10, 10, Vector3.RIGHT)
		_ball(st, Vector3(0.19 * d + 0.02 * d, 0.40, -0.25), Vector3.ONE * 0.045, GOLD, METAL, 14)
		_place(st)


func _boots(cls: String) -> void:
	var top: float = {"plate": 0.40, "hide": 0.40, "leather": 0.30}[cls]
	for s: String in ["l", "r"]:
		var d := 1.0 if s == "l" else -1.0
		var m := _cut(HERO[cls], func(b: String, l: int, sf: String, _c: Color) -> bool: return sf == "body" and b.ends_with("." + s) and _bone(b) in FOOT and l != BONE, [Plane(Vector3.DOWN, -top)] as Array[Plane])
		_hollow(m, Transform3D(_turn(16, 42), Vector3(d * 0.02, 0, d * -0.05)))


func _worn_helm(hero: String) -> void:
	_hollow(_cut(hero, func(_b: String, _l: int, s: String, _c: Color) -> bool: return s == "helmet"), Transform3D(_turn(8, 28), Vector3.ZERO))


func _cowl() -> void:
	_hollow(_cut("Rogue_Hooded", func(b: String, l: int, s: String, c: Color) -> bool: return s == "body" and b == "head" and l == CLOTH and c.g > c.r + 0.06), Transform3D(_turn(6, 28), Vector3.ZERO))


# --- modelling -------------------------------------------------------------------------------------
## Surface through f(u, v), u and v from 0 to 1. Seen from outside when u runs left to right and v downwards.
## skip(u, v) leaves holes. Flat shading for cut stones.
func _sheet(st: SurfaceTool, f: Callable, nu: int, nv: int, c: Color, layer: int, skip := Callable(), uv := 1.0) -> void:
	st.set_smooth_group(0)
	for j in nv:
		for i in nu:
			if skip.is_valid() and skip.call((i + 0.5) / nu, (j + 0.5) / nv): continue
			var p := [f.call(float(i) / nu, float(j) / nv), f.call(float(i + 1) / nu, float(j) / nv), f.call(float(i + 1) / nu, float(j + 1) / nv), f.call(float(i) / nu, float(j + 1) / nv)]
			for t: Array in [[p[0], p[1], p[2]], [p[0], p[2], p[3]]]: _tri(st, t, c, layer, uv)


func _tri(st: SurfaceTool, t: Array, c: Color, layer: int, uv := 1.0) -> void:
	var n: Vector3 = (t[2] - t[0]).cross(t[1] - t[0])
	if n.length() < 1e-10: return
	var a := n.abs()
	for p: Vector3 in t:
		st.set_color(Color(c, (layer + 0.5) / 16.0))
		st.set_uv((Vector2(p.z, -p.y) if a.x > a.y and a.x > a.z else (Vector2(p.x, p.z) if a.y > a.z else Vector2(p.x, -p.y))) * SCALE[layer] * uv)
		st.add_vertex(p)


func _begin() -> SurfaceTool:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	return st


func _end(st: SurfaceTool) -> ArrayMesh:
	st.generate_normals()
	st.index()
	st.generate_tangents()
	return st.commit()


## Round the Y axis. profile: Vector2(radius, height) from top to bottom.
func _lathe(st: SurfaceTool, profile: Array, c: Color, layer: int, at := Transform3D.IDENTITY, n := 64, uv := 1.0) -> void:
	_sheet(st, func(u: float, v: float) -> Vector3:
		var k := v * (profile.size() - 1)
		var i := mini(int(k), profile.size() - 2)
		var q: Vector2 = (profile[i] as Vector2).lerp(profile[i + 1], k - i)
		return at * Vector3(sin(u * TAU) * q.x, q.y, cos(u * TAU) * q.x), n, profile.size() - 1, c, layer, Callable(), uv)


## Tube along path(0..1); shape(t) = Vector2(half width along `side`, half thickness).
func _tube(st: SurfaceTool, path: Callable, shape: Callable, c: Color, layer: int, n := 72, sides := 14, side := Vector3.ZERO, uv := 1.0) -> void:
	_sheet(st, func(u: float, v: float) -> Vector3:
		var p: Vector3 = path.call(v)
		var d: Vector3 = (path.call(v + 0.002) - path.call(v - 0.002)).normalized()
		var x := (side if side != Vector3.ZERO else (Vector3.UP if absf(d.y) < 0.9 else Vector3.RIGHT))
		x = (x - d * d.dot(x)).normalized()
		var y := d.cross(x)
		var r: Vector2 = shape.call(v)
		return p + x * cos(u * TAU) * r.x - y * sin(u * TAU) * r.y, sides, n, c, layer, Callable(), uv)


func _ball(st: SurfaceTool, at: Vector3, r: Vector3, c: Color, layer: int, n := 20) -> void:
	_sheet(st, func(u: float, v: float) -> Vector3: return at + Vector3(sin(u * TAU) * sin(v * PI), cos(v * PI), cos(u * TAU) * sin(v * PI)) * r, n, int(n / 2.0), c, layer)


## Cut stone facing +Z: table, crown and pavilion with flat facets.
func _gem(at: Transform3D, r: Vector2, depth: float, sides := 8, point := false) -> void:
	var st := _begin()
	st.set_smooth_group(-1)
	var ring := func(k: float, z: float, i: float) -> Vector3:
		var a := (i + 0.5) / sides * TAU
		var p := Vector3(sin(a) * r.x * k, cos(a) * r.y * k, z)
		if point and p.y > 0: p = Vector3(p.x * (1.0 - 0.75 * p.y / (r.y * k)), p.y * 1.45, p.z)      # drop shape
		return at * p
	for i in sides:
		var g0: Vector3 = ring.call(1.0, 0.0, i)
		var g1: Vector3 = ring.call(1.0, 0.0, i + 1)
		var m: Vector3 = ring.call(0.86, depth * 0.55, i + 0.5)
		var m0: Vector3 = ring.call(0.86, depth * 0.55, i - 0.5)
		var t0: Vector3 = ring.call(0.55, depth, i)
		var t1: Vector3 = ring.call(0.55, depth, i + 1)
		for t: Array in [[g0, m, g1], [g0, m0, m], [t0, t1, m], [t0, m, m0], [at * Vector3(0, 0, depth), t1, t0], [g0, g1, at * Vector3(0, 0, -depth)]]:
			# keep every facet facing out
			var n: Vector3 = (t[2] - t[0]).cross(t[1] - t[0])
			var out: Vector3 = (t[0] + t[1] + t[2]) / 3.0 - at * Vector3(0, 0, -depth * 0.2)
			_tri(st, t if n.dot(out) > 0 else [t[0], t[2], t[1]], Color.WHITE, METAL)
	st.generate_normals()
	_show(st.commit(), _pose, _gem_mat(), true)


var _pose := Transform3D.IDENTITY          ## how the modelled piece is turned to the camera

func _place(st: SurfaceTool) -> void: _show(_end(st), _pose)


# --- helms the hero has no model for -------------------------------------------------------------
func _sallet() -> void:
	_pose = Transform3D(_turn(6, 34), Vector3.ZERO)
	var shell := func(u: float, v: float, grow: float) -> Vector3:
		var a := u * TAU - PI                         # 0 = front
		var back := smoothstep(0.35, 1.0, absf(a) / PI)
		var top := sin(minf(v / 0.62, 1.0) * PI / 2.0)
		var y := cos(minf(v / 0.62, 1.0) * PI / 2.0) * 0.62 if v < 0.62 else -(v - 0.62) / 0.38 * lerpf(0.42, 0.36, back)
		var r := top * 0.56
		if v > 0.62: r += (v - 0.62) / 0.38 * (0.26 * back - 0.03)          # long flared tail
		r += 0.05 * exp(-pow(a / 0.13, 2.0)) * smoothstep(0.02, 0.4, v)      # keel over the face
		r += 0.02 * smoothstep(0.55, 0.58, v) * smoothstep(1.7, 1.55, absf(a)) # visor plate stands proud
		return Vector3(sin(a) * (r + grow) * 0.92, y + grow * 0.4, cos(a) * (r + grow) * 1.12)
	var slit := func(u: float, v: float) -> bool: return absf(u - 0.5) < 0.185 and absf(u - 0.5) > 0.006 and v > 0.635 and v < 0.70
	var st := _begin()
	_sheet(st, func(u: float, v: float) -> Vector3: return shell.call(u, v, 0.0), 180, 100, IRON, METAL, slit)
	_tube(st, func(t: float) -> Vector3: return shell.call(t, 1.0, 0.0), func(_t: float) -> Vector2: return Vector2(0.03, 0.02), GOLD, METAL, 120, 10)          # rolled edge
	for s in [-1.0, 1.0]: _ball(st, shell.call(0.5 + 0.235 * s, 0.6, 0.01), Vector3(0.05, 0.05, 0.05), GOLD, METAL)
	_place(st)
	_show(_end(_dark(func(u: float, v: float) -> Vector3: return shell.call(u, v, -0.03))), _pose, _flat(Color(0.015, 0.012, 0.012), BaseMaterial3D.CULL_DISABLED))


func _dark(f: Callable) -> SurfaceTool:
	var st := _begin()
	_sheet(st, f, 60, 40, Color.BLACK, METAL)
	return st


func _horned_cap() -> void:
	_pose = Transform3D(_turn(8, 24), Vector3.ZERO)
	var st := _begin()
	var dome := func(u: float, v: float) -> Vector3: return Vector3(sin(u * TAU) * sin(v * 1.62) * 0.52, cos(v * 1.62) * 0.56, cos(u * TAU) * sin(v * 1.62) * 0.56)
	_sheet(st, dome, 72, 24, HIDE, LEATHER)
	for q in 2:                                                                 # iron straps over the crown
		_tube(st, func(t: float) -> Vector3:
			var a := (t - 0.5) * 3.2
			return Vector3(sin(a) * 0.53, cos(a) * 0.57, 0) if q else Vector3(0, cos(a) * 0.57, sin(a) * 0.57),
			func(_t: float) -> Vector2: return Vector2(0.055, 0.022), IRON, METAL, 48, 10, Vector3.BACK if q else Vector3.RIGHT)
	_tube(st, func(t: float) -> Vector3: return Vector3(sin(t * TAU) * 0.53, -0.04, cos(t * TAU) * 0.57), func(_t: float) -> Vector2: return Vector2(0.075, 0.035), IRON, METAL, 96, 12, Vector3.UP)
	for i in 14:
		var a := i / 14.0 * TAU
		_ball(st, Vector3(sin(a) * 0.565, -0.04, cos(a) * 0.605), Vector3.ONE * 0.024, GOLD, METAL, 12)
	for s: float in [-1.0, 1.0]:
		_tube(st, func(t: float) -> Vector3: return Vector3(s * (0.44 + 0.46 * sin(t * 1.9)), 0.16 + 0.62 * t * t, 0.06 * t),
			func(t: float) -> Vector2: return Vector2.ONE * (0.125 * pow(maxf(1.0 - t, 0.0), 0.75) * (1.0 + 0.05 * sin(t * 60.0)) + 0.002), Color(0.62, 0.55, 0.44), BONE, 60, 18)
		_tube(st, func(t: float) -> Vector3: return Vector3(s * (0.44 + 0.07 * t), 0.155 + 0.01 * t, 0), func(_t: float) -> Vector2: return Vector2.ONE * 0.15, IRON, METAL, 6, 24)
	_place(st)
	_show(_end(_dark(func(u: float, v: float) -> Vector3: return dome.call(u, v) * 0.95)), _pose, _flat(Color(0.015, 0.012, 0.012), BaseMaterial3D.CULL_DISABLED))


func _mask() -> void:
	_pose = Transform3D(_turn(4, 24), Vector3.ZERO)
	var face := func(u: float, v: float, grow: float) -> Vector3:
		var y := lerpf(0.44, -0.62, v)
		var half := lerpf(1.25, 0.5, smoothstep(0.45, 1.0, v)) - 0.14 * smoothstep(0.12, 0.0, v)
		var a := (u - 0.5) * 2.0 * half
		var r := 0.52 - 0.10 * smoothstep(0.55, 1.0, v)
		var z := cos(a) * r * 1.05
		z += 0.17 * exp(-pow(a / 0.17, 2.0)) * smoothstep(0.24, 0.62, v) * smoothstep(0.80, 0.64, v)      # nose
		z += 0.05 * exp(-pow((v - 0.24) / 0.05, 2.0)) * smoothstep(1.0, 0.5, absf(a))                       # brow
		return Vector3(sin(a) * r, y, z) * (1.0 + grow)
	var eye := func(u: float, v: float) -> bool:
		var x := absf(u - 0.5) * 2.0 - 0.40
		return pow(x / 0.21, 2.0) + pow((v - 0.355 + x * 0.16) / 0.052, 2.0) < 1.0
	var st := _begin()
	var col := Color(0.17, 0.15, 0.16)
	_sheet(st, func(u: float, v: float) -> Vector3: return face.call(u, v, 0.0), 200, 160, col, LEATHER, eye)
	_sheet(st, func(u: float, v: float) -> Vector3: return face.call(1.0 - u, v, -0.05), 200, 160, col.darkened(0.6), LEATHER, eye)
	_tube(st, func(t: float) -> Vector3:                                        # stitched edge
		var k := fposmod(t, 1.0) * 4.0
		return face.call(k, 0.0, -0.02) if k < 1 else (face.call(1.0, k - 1, -0.02) if k < 2 else (face.call(3 - k, 1.0, -0.02) if k < 3 else face.call(0.0, 4 - k, -0.02))),
		func(_t: float) -> Vector2: return Vector2(0.026, 0.026), Color(0.42, 0.28, 0.18), LEATHER, 200, 8)
	for i in 5:                                                                 # breathing slots
		for s: float in [-1.0, 1.0]:
			var p: Vector3 = face.call(0.5 + s * (0.10 + 0.05 * (i % 2)), 0.78 + i * 0.036, 0.0)
			_ball(st, p, Vector3(0.018, 0.012, 0.014), Color(0.02, 0.02, 0.02), LEATHER, 10)
	for s: float in [-1.0, 1.0]:
		_ball(st, face.call(0.5 + s * 0.455, 0.40, 0.01), Vector3.ONE * 0.05, IRON, METAL)
		_tube(st, func(t: float) -> Vector3: return Vector3(s * lerpf(0.50, 0.40, t * t), 0.02 + 0.05 * t, lerpf(0.16, -0.42, t)), func(_t: float) -> Vector2: return Vector2(0.055, 0.014), Color(0.42, 0.28, 0.18), LEATHER, 24, 8, Vector3.UP)
	_place(st)


func _circlet() -> void:
	_pose = Transform3D(_turn(24, 16), Vector3.ZERO)
	var st := _begin()
	var brow := func(a: float) -> float: return 0.24 * exp(-pow(a / 0.30, 2.0)) + 0.07 * exp(-pow((absf(a) - 0.85) / 0.2, 2.0))
	for k in 2:                                                                 # two wires, parting at the brow
		_tube(st, func(t: float) -> Vector3:
			var a := t * TAU - PI
			return Vector3(sin(a) * 0.62, (brow.call(a) + 0.035) * (1.0 if k else -0.35), cos(a) * 0.66), func(_t: float) -> Vector2: return Vector2(0.034, 0.028), GOLD, METAL, 160, 12, Vector3.UP, 2.0)
	for s: float in [-1.0, 1.0]:
		var a := s * 0.85
		_ball(st, Vector3(sin(a) * 0.64, 0.035, cos(a) * 0.68), Vector3.ONE * 0.05, SILVER, METAL)
	_bezel(st, Vector3(0, 0.07, 0.68), Vector2(0.115, 0.15), 0.035)
	_place(st)
	_gem(Transform3D(Basis.IDENTITY, Vector3(0, 0.07, 0.70)), Vector2(0.10, 0.135), 0.07)


## Setting round a stone that faces +Z.
func _bezel(st: SurfaceTool, at: Vector3, r: Vector2, w: float, c := GOLD) -> void:
	_tube(st, func(t: float) -> Vector3: return at + Vector3(sin(t * TAU) * r.x, cos(t * TAU) * r.y, 0), func(_t: float) -> Vector2: return Vector2.ONE * w, c, METAL, 64, 12, Vector3.BACK, 2.0)
	_ball(st, at - Vector3(0, 0, w), Vector3(r.x, r.y, w * 0.8), c.darkened(0.4), METAL, 32)


# --- rings: hole along Z, stone at the top -----------------------------------------------------------
func _hoop(st: SurfaceTool, r: float, shape: Callable, c: Color, sides := 24) -> void:
	_tube(st, func(t: float) -> Vector3: return Vector3(sin(t * TAU) * r, cos(t * TAU) * r, 0), shape, c, METAL, 128, sides, Vector3.BACK, 1.6)


const UP_STONE := Basis(Vector3(1, 0, 0), Vector3(0, 0, -1), Vector3(0, 1, 0))      ## +Z of a stone turned to +Y

func _band() -> void:
	_pose = Transform3D(_turn(28, 38), Vector3.ZERO)
	var st := _begin()
	_hoop(st, 0.5, func(_t: float) -> Vector2: return Vector2(0.17, 0.055), GOLD)
	for z: float in [-0.15, 0.15]: _tube(st, func(t: float) -> Vector3: return Vector3(sin(t * TAU) * 0.52, cos(t * TAU) * 0.52, z), func(_t: float) -> Vector2: return Vector2.ONE * 0.036, GOLD, METAL, 128, 12, Vector3.BACK, 1.6)
	_place(st)
	for i in 12:                                                                # stones set all the way round
		var b := Basis(Vector3.BACK, i / 12.0 * TAU)
		_gem(Transform3D(b * UP_STONE, b * Vector3(0, 0.545, 0)), Vector2(0.085, 0.085), 0.045)


func _signet() -> void:
	_pose = Transform3D(_turn(40, 30), Vector3.ZERO)
	var st := _begin()
	_hoop(st, 0.5, func(t: float) -> Vector2:
		var k := pow(maxf(cos(t * TAU), 0.0), 3.0)
		return Vector2(0.10 + 0.17 * k, 0.05 + 0.06 * k), GOLD)
	_lathe(st, [Vector2(0.0, 0.70), Vector2(0.24, 0.70), Vector2(0.25, 0.73), Vector2(0.29, 0.73), Vector2(0.31, 0.70), Vector2(0.30, 0.62), Vector2(0.2, 0.52)], GOLD, METAL, Transform3D(Basis.from_scale(Vector3(1.12, 1, 1)), Vector3.ZERO), 64, 1.6)
	_place(st)
	_gem(Transform3D(UP_STONE, Vector3(0, 0.70, 0)), Vector2(0.245, 0.215), 0.07, 10)


func _loop() -> void:
	_pose = Transform3D(_turn(14, 32), Vector3.ZERO)
	var st := _begin()
	for k in 2:                                                                 # two twisted wires
		_tube(st, func(t: float) -> Vector3:
			var a := t * TAU
			var w := a * 9.0 + k * PI
			return Vector3(sin(a), cos(a), 0) * (0.5 + 0.04 * cos(w)) + Vector3(0, 0, 0.04 * sin(w)), func(_t: float) -> Vector2: return Vector2.ONE * 0.042, SILVER, METAL, 260, 12, Vector3.BACK, 1.6)
	_lathe(st, [Vector2(0.17, 0.74), Vector2(0.19, 0.72), Vector2(0.15, 0.62), Vector2(0.06, 0.53), Vector2(0.0, 0.52)], SILVER, METAL, Transform3D.IDENTITY, 40, 1.6)
	for i in 4:
		var a := (i + 0.5) / 4.0 * TAU
		_tube(st, func(t: float) -> Vector3: return Vector3(sin(a) * lerpf(0.16, 0.185, t), lerpf(0.6, 0.82, t), cos(a) * lerpf(0.16, 0.185, t)), func(t: float) -> Vector2: return Vector2.ONE * 0.026 * (1.0 if t < 0.95 else 0.4), SILVER, METAL, 10, 10)
	_place(st)
	_gem(Transform3D(UP_STONE, Vector3(0, 0.75, 0)), Vector2(0.18, 0.18), 0.15)


# --- amulets ------------------------------------------------------------------------------------------
## Links hanging in a loop down to (0, 0, 0).
func _chain(st: SurfaceTool, c: Color) -> void:
	var path := func(t: float) -> Vector3:                                      # t 0..1, open drop shape
		var a := t * TAU
		return Vector3(sin(a) * 0.47 * sin(clampf(minf(t, 1.0 - t) * 2.0, 0, 1) * PI * 0.5 + 0.12), 0.36 - cos(a) * 0.36, -0.12)
	var n := 24
	for i in n:
		var t := (i + 0.5) / n
		var p: Vector3 = path.call(t)
		var d: Vector3 = (path.call(t + 0.01) - path.call(t - 0.01)).normalized()
		var flat := Vector3.BACK if i % 2 else Vector3.BACK.rotated(d, 1.25)
		var x := d.cross(flat).normalized()
		_tube(st, func(k: float) -> Vector3: return p + d * cos(k * TAU) * 0.07 + x * sin(k * TAU) * 0.045, func(_k: float) -> Vector2: return Vector2.ONE * 0.019, c, METAL, 20, 8, flat, 2.0)


func _bail(st: SurfaceTool, c: Color, y := -0.03) -> void:
	_tube(st, func(k: float) -> Vector3: return Vector3(sin(k * TAU) * 0.055, y + cos(k * TAU) * 0.075, 0), func(_k: float) -> Vector2: return Vector2.ONE * 0.026, c, METAL, 32, 10, Vector3.BACK, 2.0)


func _pendant() -> void:
	_pose = Transform3D(_turn(6, 14), Vector3.ZERO)
	var st := _begin()
	_chain(st, GOLD)
	_place(st)                                                                  # the chain, then the piece itself, larger
	st = _begin()
	_pose = _pose.scaled_local(Vector3.ONE * 1.45)
	_bail(st, GOLD)
	var drop := func(t: float) -> Vector3:
		var a := t * TAU
		var y := cos(a)
		return Vector3(sin(a) * 0.235 * (1.0 - 0.62 * maxf(y, 0.0)), -0.46 + (y * 0.36 if y > 0 else y * 0.25), 0)
	_tube(st, drop, func(_t: float) -> Vector2: return Vector2(0.05, 0.04), GOLD, METAL, 96, 12, Vector3.BACK, 2.0)
	for t: float in [0.25, 0.5, 0.75]: _ball(st, drop.call(t) * Vector3(1.16, 1.0, 1) + Vector3(0, -0.05 if t == 0.5 else 0.0, 0), Vector3.ONE * 0.05, GOLD, METAL)
	_place(st)
	_gem(Transform3D(Basis.IDENTITY, Vector3(0, -0.46, 0)), Vector2(0.21, 0.225), 0.12, 10, true)


func _reliquary() -> void:
	_pose = Transform3D(_turn(10, 24), Vector3.ZERO)
	var st := _begin()
	_chain(st, SILVER)
	_place(st)                                                                  # the chain, then the piece itself, larger
	st = _begin()
	_pose = _pose.scaled_local(Vector3.ONE * 1.45)
	_bail(st, GOLD)
	var c := Transform3D(Basis.IDENTITY, Vector3(0, -0.48, 0))
	var r45 := Basis(Vector3.UP, PI / 4.0)
	st.set_smooth_group(-1)
	for e: Array in [[[Vector2(0, 0.40), Vector2(0.05, 0.36), Vector2(0.33, 0.16)], GOLD], [[Vector2(0.33, 0.16), Vector2(0.33, 0.11), Vector2(0.27, 0.11)], GOLD],   # roof, eaves
			[[Vector2(0.27, 0.11), Vector2(0.27, -0.26)], SILVER], [[Vector2(0.27, -0.26), Vector2(0.33, -0.26), Vector2(0.33, -0.32), Vector2(0.0, -0.32)], GOLD]]:       # shrine, base
		_facets(st, e[0], e[1], c * Transform3D(r45, Vector3.ZERO))
	for s: float in [-1.0, 1.0]:
		for z: float in [-1.0, 1.0]: _tube(st, func(t: float) -> Vector3: return c * Vector3(s * 0.2, lerpf(0.12, -0.27, t), z * 0.2), func(_t: float) -> Vector2: return Vector2.ONE * 0.032, GOLD, METAL, 8, 10)
	_bezel(st, c * Vector3(0, -0.07, 0.195), Vector2(0.10, 0.13), 0.024)
	_ball(st, c * Vector3(0, -0.36, 0), Vector3.ONE * 0.06, GOLD, METAL)
	_place(st)
	_gem(Transform3D(Basis.IDENTITY, c * Vector3(0, -0.07, 0.20)), Vector2(0.092, 0.12), 0.06)


## Four-sided lathe with hard edges.
func _facets(st: SurfaceTool, profile: Array, c: Color, at: Transform3D) -> void:
	for j in profile.size() - 1:
		for i in 4:
			var p := []
			for q: Array in [[i, j], [i + 1, j], [i + 1, j + 1], [i, j + 1]]:
				var a: float = q[0] / 4.0 * TAU
				var r: Vector2 = profile[q[1]]
				p.append(at * Vector3(sin(a) * r.x, r.y, cos(a) * r.x))
			st.set_smooth_group(-1)
			_tri(st, [p[0], p[1], p[2]], c, METAL, 2.0)
			_tri(st, [p[0], p[2], p[3]], c, METAL, 2.0)


func _locket() -> void:
	_pose = Transform3D(_turn(6, 20), Vector3.ZERO)
	var st := _begin()
	_chain(st, GOLD)
	_place(st)                                                                  # the chain, then the piece itself, larger
	st = _begin()
	_pose = _pose.scaled_local(Vector3.ONE * 1.45)
	_bail(st, GOLD)
	var at := Transform3D(Basis.from_scale(Vector3(0.88, 1.08, 1.0)) * Basis(Vector3.RIGHT, PI / 2.0), Vector3(0, -0.42, 0))      # disc facing +Z
	_lathe(st, [Vector2(0, 0.10), Vector2(0.12, 0.095), Vector2(0.21, 0.075), Vector2(0.235, 0.055), Vector2(0.25, 0.075), Vector2(0.285, 0.08), Vector2(0.31, 0.055), Vector2(0.31, 0.01), Vector2(0.295, 0.0), Vector2(0.31, -0.01), Vector2(0.31, -0.05), Vector2(0.2, -0.09), Vector2(0, -0.1)], SILVER, METAL, at, 72, 2.0)
	for i in 20:                                                                # beaded rim
		var a := (i + 0.5) / 20.0 * TAU
		_ball(st, at * Vector3(sin(a) * 0.267, 0.085, cos(a) * 0.267), Vector3.ONE * 0.022, GOLD, METAL, 10)
	for y: float in [-0.07, 0.0, 0.07]: _ball(st, Vector3(-0.285, -0.42 + y, 0), Vector3(0.03, 0.032, 0.045), GOLD, METAL, 12)       # hinge
	_ball(st, Vector3(0.29, -0.42, 0), Vector3(0.04, 0.05, 0.045), GOLD, METAL, 12)                                                    # clasp
	_bezel(st, Vector3(0, -0.42, 0.10), Vector2(0.10, 0.12), 0.022)
	_place(st)
	_gem(Transform3D(Basis.IDENTITY, Vector3(0, -0.42, 0.10)), Vector2(0.095, 0.115), 0.06)

extends SceneTree
## Turns the flat-colour KayKit (CC0) models into PBR-ready meshes, and builds the dungeon masonry.
##   godot --headless --path . -s tools/bake_art.gd              (add "-- stairs" to rebuild only the stairs, "-- looks" "-- bosses" "-- refuges" or "-- story" for only what tools/bake_looks.gd, bake_bosses.gd, bake_refuges.gd or bake_story.gd makes)
## Per triangle: palette swatch -> material layer + graded colour. Per vertex: ray-cast ambient occlusion,
## box-projected UVs in metres and tangents. Characters lose the oversized toy head.

enum { ASHLAR, BRICK, FLAG, DIRT, WOOD, METAL, LEATHER, CLOTH, BONE, ROCK, MACRO, OSSUARY, BOOKS, BARK, MARBLE, GLASS }
const LAYERS: Array[String] = ["wall_ashlar", "wall_brick", "floor_flag", "dirt", "wood", "metal", "leather", "cloth", "bone", "wall_rock", "macro", "ossuary", "books", "bark", "marble", "glass"]
const SCALE: Array[float] = [0.25, 0.25, 0.25, 0.3, 0.45, 0.8, 0.9, 2.2, 0.7, 0.25, 0.25, 0.25, 0.25, 0.3, 0.25, 0.25]   # UV per metre
const BASE := {WOOD: Color(0.4, 0.3, 0.22), MARBLE: Color(0.64, 0.62, 0.59)}      # masonry colour, 0.5 grey unless named here
## Wall kinds: [surface, what the floor around its stairs is made of]
const MASONRY := {"ashlar": [ASHLAR, FLAG], "brick": [BRICK, FLAG], "rock": [ROCK, FLAG], "ossuary": [OSSUARY, FLAG], "shelf": [WOOD, WOOD], "roots": [ROCK, DIRT], "court": [MARBLE, MARBLE], "glass": [GLASS, GLASS], "storm": [ASHLAR, FLAG]}
const OUT := "res://assets/baked/"
const SKULL := {"Knight": 0.66, "Barbarian": 0.62, "Mage": 0.64, "Rogue_Hooded": 0.64, "Skeleton_Minion": 0.64, "Skeleton_Warrior": 0.66, "Skeleton_Rogue": 0.65, "Skeleton_Mage": 0.65}
## Limb stretch along each bone. Meshes, rest pose, skin and every animation are rebuilt to match.
const LIMB := {"upperleg.l": 1.75, "upperleg.r": 1.75, "lowerleg.l": 1.75, "lowerleg.r": 1.75, "upperarm.l": 1.18, "upperarm.r": 1.18, "lowerarm.l": 1.18, "lowerarm.r": 1.18, "spine": 1.12}
const GIRTH := {"hips": 0.84, "spine": 0.82, "chest": 0.88, "upperleg": 0.86, "lowerleg": 0.84, "foot": 0.88, "toes": 0.88}
var hip_k := 1.0
var atlas := {}
var rays: Array[Vector3] = []
var log_n := 0


func _init() -> void:
	DirAccess.make_dir_recursive_absolute(OUT)
	for i in 28:                               # Fibonacci hemisphere, cosine-ish weighted
		var z := sqrt((i + 0.5) / 28.0)
		var a := i * 2.399963
		rays.append(Vector3(cos(a) * sqrt(1 - z * z), sin(a) * sqrt(1 - z * z), z))
	if "stairs" in OS.get_cmdline_user_args():
		stairs(MASONRY.keys())
		print("baked %d meshes" % log_n)
		quit()
		return
	if "looks" in OS.get_cmdline_user_args():
		looks()
		print("baked %d meshes" % log_n)
		quit()
		return
	if "refuges" in OS.get_cmdline_user_args():
		load("res://tools/bake_refuges.gd").new().bake(self)
		print("baked %d meshes" % log_n)
		quit()
		return
	if "bosses" in OS.get_cmdline_user_args():
		load("res://tools/bake_bosses.gd").new().bake(self)
		print("baked %d meshes" % log_n)
		quit()
		return
	if "story" in OS.get_cmdline_user_args():
		load("res://tools/bake_story.gd").new().bake(self)
		print("baked %d meshes" % log_n)
		quit()
		return
	for f in files("res://assets/characters", ".glb"): character(f)
	for f in files("res://assets/weapons", ".gltf"): prop("weapons", f, "weapon")
	for f in files("res://assets/dungeon", ".glb"):
		if not (f.begins_with("wall") or f.begins_with("pillar") or f in ["column", "floor_tile_large", "floor_dirt_large", "chest", "chest_gold"]): prop("dungeon", f, "prop")
	for f in ["chest", "chest_gold"]: chest(f)
	masonry()
	looks()
	load("res://tools/bake_refuges.gd").new().bake(self)
	load("res://tools/bake_story.gd").new().bake(self)
	print("baked %d meshes" % log_n)
	quit()


func looks() -> void:
	stairs(["ossuary", "shelf", "roots", "court", "glass"])
	var l: RefCounted = load("res://tools/bake_looks.gd").new()
	l.bake(self)
	load("res://tools/bake_bosses.gd").new().bake(self)


func files(dir: String, ext: String) -> Array:
	var o := []
	for f in ResourceLoader.list_directory(dir):
		if f.ends_with(ext): o.append(f.trim_suffix(ext))
	return o


# --- palette ---------------------------------------------------------------------------
func swatch(tex: Texture2D, uv: Vector2) -> Color:
	if not atlas.has(tex.resource_path):
		var im := Image.load_from_file(ProjectSettings.globalize_path(tex.resource_path))
		atlas[tex.resource_path] = im
	var img: Image = atlas[tex.resource_path]
	return img.get_pixel(clampi(int(fposmod(uv.x, 1.0) * img.get_width()), 0, img.get_width() - 1), clampi(int(fposmod(uv.y, 1.0) * img.get_height()), 0, img.get_height() - 1))


## [layer, graded colour multiplier source]. set: "hero", "skeleton", "weapon", "prop"
func classify(c: Color, set_name: String, id: String) -> int:
	var h := c.h * 360.0
	if c.v < 0.24 and set_name == "prop": return METAL                       # grates
	if id.begins_with("floor_tile") or id.begins_with("rubble"): return ROCK
	if h > 28.0 and h < 52.0 and c.s > 0.55 and c.v > 0.7: return METAL      # gold
	if c.s < 0.24:
		if c.b >= c.r: return METAL if c.v < 0.8 or set_name in ["weapon", "prop"] and not id.begins_with("banner") else CLOTH
		if id.begins_with("floor_wood"): return WOOD
		if id.begins_with("candle") or id.begins_with("shelf") or c.v > 0.7: return CLOTH if id.begins_with("banner") else BONE
		return LEATHER
	if h < 50.0 and h > 10.0 and c.v > 0.75 and c.s < 0.5: return BONE        # bone and skin
	if h < 32.0 and c.v > 0.3 and c.s < 0.68 and c.s > 0.3 and h > 6.0: return WOOD if set_name == "prop" or (set_name == "weapon" and (id.contains("axe") or id.contains("staff") or id.contains("Staff") or id == "arrow")) else LEATHER
	return CLOTH


func grade(c: Color, layer: int, set_name: String) -> Color:
	var o := c
	match layer:
		METAL:
			if c.s > 0.5: o = Color(0.66, 0.48, 0.25)                         # gold
			elif c.v < 0.24: o = Color(0.2, 0.19, 0.19)
			else: o = Color(0.54, 0.54, 0.56).lerp(c, 0.25) * (0.92 if set_name == "hero" else 0.78 if set_name == "skeleton" else 0.98 if set_name == "weapon" else 0.6)
		LEATHER: o = Color.from_hsv(0.062, 0.44, lerpf(0.2, 0.42, clampf(c.v, 0, 1)))
		WOOD: o = Color.from_hsv(0.08, 0.34, lerpf(0.32, 0.62, c.v))
		BONE:
			if set_name == "hero": o = Color(0.6, 0.47, 0.4) * (0.6 + 0.4 * c.v)
			else: o = Color(0.6, 0.56, 0.49) * (0.55 + 0.45 * c.v)
		CLOTH: o = Color.from_hsv(c.h, minf(c.s * 0.78, 0.72), c.v * (0.52 if c.s > 0.3 else 0.62))
		ROCK: return Color(0.5, 0.5, 0.5)
	return Color(clampf(o.r, 0.02, 1), clampf(o.g, 0.02, 1), clampf(o.b, 0.02, 1))


# --- mesh building ------------------------------------------------------------------------
## Triangle soup with per-corner attributes.
class Soup:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()        # rgb graded colour, a layer
	var b: Array = []                  # [bones, weights] per corner or empty
	var g := PackedFloat32Array()      # glow
	var glow := 0.0                    # given to the triangles added from now on
	var one := PackedByteArray()       # 1 = marble cut from one block: stay inside a single slab of the surface
	var block := false                 # the same, for the triangles added from now on

	func tri(p: Array, nn: Array, cc: Array, bb: Array = []) -> void:
		for i in 3:
			v.append(p[i])
			n.append(nn[i])
			c.append(cc[i])
			g.append(glow)
			one.append(int(block))
			if not bb.is_empty(): b.append(bb[i])


func to_soup(mesh: Mesh, surf: int, xf: Transform3D, tex: Texture2D, set_name: String, id: String, out: Soup, bones := []) -> void:
	var a := mesh.surface_get_arrays(surf)
	var vs: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var ns: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
	var uv: PackedVector2Array = a[Mesh.ARRAY_TEX_UV]
	var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	var nb := xf.basis.inverse().transposed()
	for t in range(0, ix.size(), 3):
		var id3 := [ix[t], ix[t + 1], ix[t + 2]]
		var mid := swatch(tex, (uv[id3[0]] + uv[id3[1]] + uv[id3[2]]) / 3.0)
		var layer := classify(mid, set_name, id)
		var p := []
		var nn := []
		var cc := []
		var bb := []
		for i: int in id3:
			p.append(xf * vs[i])
			nn.append((nb * ns[i]).normalized())
			var g := grade(swatch(tex, uv[i].lerp((uv[id3[0]] + uv[id3[1]] + uv[id3[2]]) / 3.0, 0.15)), layer, set_name)
			g.a = layer
			cc.append(g)
			if not bones.is_empty(): bb.append(bones[i])
		out.tri(p, nn, cc, bb)


func occluder(soups: Array) -> TriangleMesh:
	var f := PackedVector3Array()
	for s: Soup in soups: f.append_array(s.v)
	var t := TriangleMesh.new()
	t.create_from_faces(f)
	return t


func ao(tm: TriangleMesh, p: Vector3, n: Vector3, reach: float, ground: bool, cache: Dictionary) -> float:
	var key := [Vector3i(p * 400.0), Vector3i(n * 6.0)]
	if cache.has(key): return cache[key]
	var b := Basis.looking_at(-n, Vector3.UP if absf(n.y) < 0.9 else Vector3.RIGHT)     # +Z along n
	var o := p + n * 0.012
	var open := 0.0
	for r in rays:
		var d := b * r
		var hit := tm.intersect_ray(o, d)
		var dist := reach
		if not hit.is_empty(): dist = minf(reach, o.distance_to(hit.position))
		if ground and d.y < -0.01: dist = minf(dist, maxf(o.y, 0.0) / -d.y)
		open += sqrt(dist / reach)
	var v := lerpf(0.28, 1.0, open / rays.size())
	cache[key] = v
	return v


## Adds the soup as a surface: box UVs, occlusion, dedupe, tangents.
func emit(mesh: ArrayMesh, s: Soup, tm: TriangleMesh, reach: float, ground: bool, uv_fn := Callable()) -> void:
	if s.v.is_empty(): return
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var cache := {}
	var glows := false
	for x in s.g: glows = glows or x > 0.0
	for t in range(0, s.v.size(), 3):
		var fn := s.n[t] + s.n[t + 1] + s.n[t + 2]
		var ab := fn.abs()
		var axis := 0 if ab.x > ab.y and ab.x > ab.z else (1 if ab.y > ab.z else 2)
		for i in range(t, t + 3):
			var p := s.v[i]
			var layer := int(s.c[i].a)
			var uv := Vector2(p.z * -signf(fn.x), -p.y) if axis == 0 else (Vector2(p.x, p.z) if axis == 1 else Vector2(p.x * signf(fn.z), -p.y))
			if layer == WOOD and axis != 1: uv = Vector2(uv.y, uv.x)     # grain runs up barrels and hafts
			if uv_fn.is_valid(): uv = uv_fn.call(p, fn)
			var k := pow(ao(tm, p, s.n[i], reach, ground, cache), 0.7) if tm else 1.0
			var col := s.c[i]
			col = Color(col.r * k, col.g * k, col.b * k)
			col.a = (layer + 0.5) / 16.0
			if layer == MARBLE and s.one[i]: uv = Vector2(0.5, 0.5) + ((uv + Vector2(0, 2.2 if axis != 1 else 0.0)) * 0.16).clampf(-0.46, 0.46)
			st.set_uv(uv * SCALE[layer])
			if glows: st.set_uv2(Vector2(s.g[i], 0))
			st.set_color(col)
			st.set_normal(s.n[i])
			if not s.b.is_empty():
				st.set_bones(s.b[i][0])
				st.set_weights(s.b[i][1])
			st.add_vertex(p)
	st.index()
	st.generate_tangents()
	st.commit(mesh)


func save(mesh: ArrayMesh, id: String) -> void:
	log_n += 1
	var err := ResourceSaver.save(mesh, OUT + id + ".res", ResourceSaver.FLAG_COMPRESS)
	if err: push_error("save %s: %d" % [id, err])


func tex_of(m: Material) -> Texture2D: return (m as BaseMaterial3D).albedo_texture


func local_xf(n: Node3D, root: Node) -> Transform3D:
	var x := Transform3D.IDENTITY
	var k: Node = n
	while k != root and k is Node3D:
		x = (k as Node3D).transform * x
		k = k.get_parent()
	return x


func prop(dir: String, id: String, set_name: String) -> void:
	var root: Node = load("res://assets/%s/%s%s" % [dir, id, ".gltf" if dir == "weapons" else ".glb"]).instantiate()
	var s := Soup.new()
	for mi: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		for k in mi.mesh.get_surface_count(): to_soup(mi.mesh, k, local_xf(mi, root), tex_of(mi.mesh.surface_get_material(k)), set_name, id, s)
	var out := ArrayMesh.new()
	emit(out, s, occluder([s]), 0.5, dir == "dungeon" and not id.begins_with("banner"))
	save(out, id)
	root.free()


func chest(id: String) -> void:
	var root: Node = load("res://assets/dungeon/%s.glb" % id).instantiate()
	var parts := {}
	for mi: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		var s := Soup.new()
		var lid := String(mi.name).contains("lid")
		for k in mi.mesh.get_surface_count(): to_soup(mi.mesh, k, Transform3D.IDENTITY if lid else local_xf(mi, root), tex_of(mi.mesh.surface_get_material(k)), "prop", id, s)
		var key := id + ("_lid" if lid else "")
		if not parts.has(key): parts[key] = [s, local_xf(mi, root) if lid else Transform3D.IDENTITY]
	for key: String in parts:
		var out := ArrayMesh.new()
		emit(out, parts[key][0], occluder([parts[key][0]]), 0.4, false)
		out.set_meta("origin", parts[key][1])
		save(out, key)
	root.free()


# --- characters --------------------------------------------------------------------------
## Saves <model>.scn: rig + one skinned mesh. Surfaces: body, then "helmet"/"cape"/"glow" where present.
func character(id: String) -> void:
	var root: Node3D = load("res://assets/characters/%s.glb" % id).instantiate()
	var skel: Skeleton3D = root.find_children("*", "Skeleton3D", true, false)[0]
	var set_name := "skeleton" if id.begins_with("Skeleton") else "hero"
	var skin: Skin
	var list := root.find_children("*", "MeshInstance3D", true, false)
	for m: MeshInstance3D in list:
		if m.skin: skin = m.skin
	var head_b := -1
	var binds := {}
	for i in skin.get_bind_count():
		var bn := skin.get_bind_bone(i)
		if bn < 0: bn = skel.find_bone(skin.get_bind_name(i))
		binds[bn] = i
		if skel.get_bone_name(bn) == "head": head_b = i
	# Old skin space -> stretched skin space, per bind.
	var old_bind := []
	for i in skin.get_bind_count(): old_bind.append(skin.get_bind_pose(i))
	restretch(skel)
	skin = skin.duplicate()
	var warp := []
	var bone_of := {}
	for bn: int in binds: bone_of[binds[bn]] = bn
	for i in skin.get_bind_count():
		var g := skel.get_bone_global_rest(bone_of[i])
		warp.append(g * Transform3D(Basis.from_scale(Vector3(GIRTH.get(skel.get_bone_name(bone_of[i]).get_slice(".", 0), 1.0), LIMB.get(skel.get_bone_name(bone_of[i]), 1.0), GIRTH.get(skel.get_bone_name(bone_of[i]).get_slice(".", 0), 1.0))), Vector3.ZERO) * old_bind[i])
		skin.set_bind_pose(i, g.affine_inverse())
	var neck := skin.get_bind_pose(head_b).affine_inverse().origin
	var body := Soup.new()
	var parts := {"helmet": Soup.new(), "cape": Soup.new(), "glow": Soup.new()}
	for m: MeshInstance3D in list:
		var xf := Transform3D.IDENTITY
		var part := "body"
		var rigid := -1
		if m.skin == null:
			var at := m.get_parent() as BoneAttachment3D
			if at == null or at.bone_name.begins_with("handslot"): continue
			rigid = binds.get(skel.find_bone(at.bone_name), -1)
			if rigid < 0: continue
			xf = (old_bind[rigid] as Transform3D).affine_inverse() * m.transform
			if set_name == "hero": part = "helmet" if at.bone_name == "head" else "cape"
		for k in m.mesh.get_surface_count():
			var mat := m.get_active_material(k) as BaseMaterial3D
			var dst: Soup = parts.glow if mat.emission_enabled else (body if part == "body" else parts[part])
			var a := m.mesh.surface_get_arrays(k)
			var bones := []
			var cnt: int = a[Mesh.ARRAY_VERTEX].size()
			for i in cnt:
				if rigid >= 0: bones.append([PackedInt32Array([rigid, 0, 0, 0]), PackedFloat32Array([1, 0, 0, 0])])
				else: bones.append([a[Mesh.ARRAY_BONES].slice(i * 4, i * 4 + 4), a[Mesh.ARRAY_WEIGHTS].slice(i * 4, i * 4 + 4)])
			var tex := tex_of(mat)
			if tex == null: tex = load("res://assets/characters/skeleton_texture.png")
			to_soup(m.mesh, k, xf, tex, set_name, id, dst, bones)
	var all := [body, parts.helmet, parts.cape, parts.glow]
	for s: Soup in all:                       # adult proportions: longer limbs, then shrink the head around the neck joint
		for i in s.v.size():
			var p := Vector3.ZERO
			var nn := Vector3.ZERO
			for j in 4:
				var wj: float = s.b[i][1][j]
				if wj <= 0.0: continue
				var x: Transform3D = warp[s.b[i][0][j]]
				p += x * s.v[i] * wj
				nn += x.basis.inverse().transposed() * s.n[i] * wj
			s.v[i] = p
			s.n[i] = nn.normalized()
			var w := 0.0
			for j in 4:
				if s.b[i][0][j] == head_b: w += s.b[i][1][j]
			s.v[i] = s.v[i].lerp(neck + (s.v[i] - neck) * SKULL[id], w)
	var tm := occluder([body, parts.helmet, parts.cape])
	var out := ArrayMesh.new()
	emit(out, body, tm, 0.45, false)
	out.surface_set_name(0, "body")
	for p: String in parts:
		if parts[p].v.is_empty(): continue
		emit(out, parts[p], tm, 0.45, false)
		out.surface_set_name(out.get_surface_count() - 1, p)
	save(out, id)
	for m: MeshInstance3D in list: m.free()
	for at in skel.find_children("*", "BoneAttachment3D", true, false): at.free()
	var ap := root.find_children("*", "AnimationPlayer", true, false)
	if id == "Skeleton_Minion": ResourceSaver.save(stretch_anims((ap[0] as AnimationPlayer).get_animation_library("").duplicate(true), skel), OUT + "animations.res", ResourceSaver.FLAG_COMPRESS)
	for x in ap: x.free()
	var mi := MeshInstance3D.new()
	mi.name = "Body"
	mi.mesh = load(OUT + id + ".res")
	mi.skin = skin
	skel.add_child(mi)
	mi.skeleton = NodePath("..")
	own(root, root)
	root.scene_file_path = ""
	var ps := PackedScene.new()
	ps.pack(root)
	ResourceSaver.save(ps, OUT + id + ".scn", ResourceSaver.FLAG_COMPRESS)
	print("%-18s %d tris, %d surfaces" % [id, (body.v.size() + parts.helmet.v.size() + parts.cape.v.size()) / 3.0, out.get_surface_count()])
	root.free()


func restretch(sk: Skeleton3D) -> void:
	var hips := sk.find_bone("hips")
	var add := 0.0
	for b: String in ["lowerleg.l", "foot.l"]:
		var i := sk.find_bone(b)
		add += sk.get_bone_rest(i).origin.length() * (LIMB[sk.get_bone_name(sk.get_bone_parent(i))] - 1.0)
	var h := sk.get_bone_rest(hips).origin.y
	hip_k = (h + add) / h
	for i in sk.get_bone_count():
		var r := sk.get_bone_rest(i)
		r.origin.y *= bone_k(sk, i)
		sk.set_bone_rest(i, r)
	sk.reset_bone_poses()


func bone_k(sk: Skeleton3D, i: int) -> float:
	if sk.get_bone_name(i) == "hips": return hip_k
	var p := sk.get_bone_parent(i)
	return LIMB.get(sk.get_bone_name(p), 1.0) if p >= 0 else 1.0


func stretch_anims(lib: AnimationLibrary, sk: Skeleton3D) -> AnimationLibrary:
	for n in lib.get_animation_list():
		var a := lib.get_animation(n)
		for t in a.get_track_count():
			if a.track_get_type(t) != Animation.TYPE_POSITION_3D: continue
			var i := sk.find_bone(a.track_get_path(t).get_concatenated_subnames())
			if i < 0 or is_equal_approx(bone_k(sk, i), 1.0): continue
			for k in a.track_get_key_count(t):
				var v: Vector3 = a.track_get_key_value(t, k)
				v.y *= bone_k(sk, i)
				a.track_set_key_value(t, k, v)
	return lib


func own(n: Node, root: Node) -> void:
	for c in n.get_children():
		c.owner = root
		own(c, root)


# --- masonry -------------------------------------------------------------------------------
var _h := {}
func height(layer: int, u: float, v: float) -> float:
	if not _h.has(layer): _h[layer] = Image.load_from_file(ProjectSettings.globalize_path("res://tools/heights/%s.png" % LAYERS[layer]))
	var im: Image = _h[layer]
	return im.get_pixel(posmod(int(u * 256.0), 256), posmod(int(v * 256.0), 256)).r


## Grid patch from a function (u,v 0..1) -> point; normals from the displaced surface.
func patch(s: Soup, nu: int, nv: int, fn: Callable, layer: int, shade := 1.0) -> void:
	var p := []
	for j in nv + 1:
		for i in nu + 1: p.append(fn.call(float(i) / nu, float(j) / nv))
	var nm := []
	for j in nv + 1:
		for i in nu + 1:
			var dx: Vector3 = p[j * (nu + 1) + mini(i + 1, nu)] - p[j * (nu + 1) + maxi(i - 1, 0)]
			var dy: Vector3 = p[mini(j + 1, nv) * (nu + 1) + i] - p[maxi(j - 1, 0) * (nu + 1) + i]
			nm.append(dy.cross(dx).normalized())
	var c: Color = BASE.get(layer, Color(0.5, 0.5, 0.5)) * shade
	c.a = layer
	for j in nv:
		for i in nu:
			var q := [j * (nu + 1) + i, j * (nu + 1) + i + 1, (j + 1) * (nu + 1) + i + 1, (j + 1) * (nu + 1) + i]
			for t: Array in [[q[0], q[1], q[2]], [q[0], q[2], q[3]]]:
				s.tri([p[t[0]], p[t[1]], p[t[2]]], [nm[t[0]], nm[t[1]], nm[t[2]]], [c, c, c])


func masonry() -> void:
	for e: Array in [["ashlar", ASHLAR], ["brick", BRICK], ["rock", ROCK]]:
		for kind: String in ["plain", "rib", "niche", "ruin"]: wall("wall_%s_%s" % [e[0], kind], e[1], kind)
		pier("pier_" + e[0], e[1], 0.62, 4.1)
		pier("post_" + e[0], e[1], 0.42, 1.3)
	stairs(["ashlar", "brick", "rock"])
	for e: Array in [["floor_flag", FLAG, 0.05], ["floor_dirt", DIRT, 0.09]]:
		var s := Soup.new()
		var layer: int = e[1]
		var amp: float = e[2]
		patch(s, 8, 8, func(u: float, v: float) -> Vector3: return Vector3(u * 4 - 2, (height(layer, u, v) - 0.75) * amp, v * 4 - 2), layer)
		var out := ArrayMesh.new()
		emit(out, s, null, 1.0, false)
		save(out, e[0])


## 4 m panel facing +Z, inner face around z = 0.42. Shape = plinth + panel + cornice + stone relief.
## style: "relief" how rough, "top" (u) -> height and "depth" (x, y) -> metres added, "extra" (soup) adds what grows on or hangs from it.
func wall(id: String, layer: int, kind: String, style := {}) -> void:
	var s := Soup.new()
	var relief: float = style.get("relief", 0.12)
	var top := func(u: float) -> float:
		if style.has("top"): return style.top.call(u)
		if kind != "ruin": return 4.0
		return 4.0 - 1.0 * smoothstep(0.12, 0.4, u) * (1.0 - smoothstep(0.62, 0.9, u)) * (0.75 + 0.5 * height(ROCK, u * 0.7, 0.3))
	var depth := func(x: float, y: float) -> float:
		var d := 0.36 + 0.17 * (1.0 - smoothstep(0.42, 0.56, y))
		if style.has("depth"): d += style.depth.call(x, y) * smoothstep(0.0, 0.3, 2.0 - absf(x))
		if kind != "ruin": d += 0.16 * smoothstep(3.42, 3.52, y)
		if kind == "rib": d += 0.3 * (1.0 - smoothstep(0.42, 0.52, absf(x))) * (1.0 - 0.35 * smoothstep(3.0, 3.4, y))
		if kind == "niche":
			var r := Vector2(x, maxf(y - 1.75, 0.0)).length()
			var inside := (1.0 - smoothstep(0.86, 0.98, r)) * smoothstep(0.52, 0.62, y)
			var frame := (1.0 - smoothstep(1.16, 1.24, r)) * smoothstep(0.52, 0.62, y)
			d += 0.09 * frame - 0.62 * inside
		var edge := smoothstep(0.0, 0.12, 2.0 - absf(x))         # panels meet cleanly
		return d + (height(layer, (x + 2.0) / 4.0, 1.0 - y / 4.0) - 0.6) * relief * lerpf(0.35, 1.0, edge)
	var nu := 18
	var face := func(u: float, v: float) -> Vector3:
		var x := u * 4 - 2
		var y: float = v * top.call(u)
		return Vector3(x, y, depth.call(x, y))
	patch(s, nu, 18, func(u: float, v: float) -> Vector3: return face.call(u, 1.0 - v), layer)
	patch(s, nu, 1, func(u: float, v: float) -> Vector3:
		var y: float = top.call(u)
		return Vector3(u * 4 - 2, y, lerpf(-0.5, depth.call(u * 4 - 2, y), v)), layer, 0.42)
	patch(s, 1, 1, func(u: float, v: float) -> Vector3: return Vector3(2 - u * 4, (1 - v) * (2.5 if kind == "ruin" else 4.0), -0.5), layer, 0.3)
	if style.has("extra"): style.extra.call(s)
	var out := ArrayMesh.new()
	emit(out, s, occluder([s]), 1.1, true)
	save(out, id)


## Chamfered square pier with base and capital.
func pier(id: String, layer: int, r: float, h: float, extra := Callable()) -> void:
	var s := Soup.new()
	var prof := [[0.0, 1.42], [0.32, 1.42], [0.44, 1.2], [0.5, 1.02], [0.58, 1.0], [h - 0.62, 0.94], [h - 0.54, 1.02], [h - 0.44, 1.2], [h - 0.32, 1.36], [h, 1.36]]
	var rows := 16 if h > 2 else 10
	var rad := func(y: float) -> float:
		for i in prof.size() - 1:
			if y <= prof[i + 1][0]: return r * lerpf(prof[i][1], prof[i + 1][1], (y - prof[i][0]) / (prof[i + 1][0] - prof[i][0]))
		return r * prof[-1][1]
	for side in 4:
		var b := Basis(Vector3.UP, side * PI / 2)
		patch(s, 6, rows, func(u: float, v: float) -> Vector3:
			var y := (1.0 - v) * h
			var a := (u - 0.5) * PI / 2
			var q: float = rad.call(y) / maxf(cos(a), 0.0001)
			q = minf(q, rad.call(y) * 1.2)                          # chamfer the corners
			var f := height(layer, 0.25 * side + u * 0.25, v * h / 4.0) - 0.6
			q += f * 0.07 * (1.0 - absf(u * 2 - 1) * 0.6)
			return b * Vector3(sin(a) * q, y, cos(a) * q), layer)
	patch(s, 1, 1, func(u: float, v: float) -> Vector3: return Vector3(u * 2 - 1, 0, v * 2 - 1) * r * 1.3 + Vector3.UP * h, layer, 0.5)
	if extra.is_valid(): extra.call(s)
	var out := ArrayMesh.new()
	emit(out, s, occluder([s]), 0.8, true)
	save(out, id)


# --- stairs --------------------------------------------------------------------------------
var _ground := FLAG

## Both run toward -Z: down from the origin, through the room's floor; up from the wall line, behind the wall. World.open_stairs() holds the matching collision.
func stairs(kinds: Array) -> void:
	for k: String in kinds:
		_ground = MASONRY[k][1]
		stairs_down("stairs_down_" + k, MASONRY[k][0])
		stairs_up("stairs_up_" + k, MASONRY[k][0])


## Quad from its corners as seen from the front (top left, top right, bottom right, bottom left), with stone relief.
func slab(s: Soup, a: Vector3, b: Vector3, c: Vector3, d: Vector3, nu: int, nv: int, layer: int, amp := 0.05, shade := 1.0) -> void:
	var n := (d - a).cross(b - a).normalized()
	var w := a.distance_to(b) / 4.0
	var h := a.distance_to(d) / 4.0
	patch(s, nu, nv, func(u: float, v: float) -> Vector3:
		var edge := minf(1.0, 4.0 * minf(minf(u, 1.0 - u), minf(v, 1.0 - v)))
		return a.lerp(b, u).lerp(d.lerp(c, u), v) + n * (height(layer, u * w + absf(a.y) * 0.31, v * h + absf(a.z) * 0.17) - 0.6) * amp * edge, layer, shade)


## Wall looking along +Z with a real arched opening, the passage through it and a room beyond.
## face(x, y) -> z of the wall. Nothing faces -Z, so all of it vanishes for a camera behind it, unless solid.
func archway(s: Soup, half: float, top: float, sill: float, spring: float, face: Callable, inner: float, room: Vector3, layer: int, solid := false) -> void:
	const R := 1.15
	const N := 44
	var corner := atan2(top - spring, half)
	var rim := func(u: float) -> Array:              # [point on the opening, matching point on the wall's edge], left foot over the top to the right foot
		var i := u * N
		if i <= 6.0: return [Vector2(-R, lerpf(sill, spring, i / 6.0)), Vector2(-half, lerpf(sill, spring, i / 6.0))]
		if i >= N - 6.0: return [Vector2(R, lerpf(sill, spring, (N - i) / 6.0)), Vector2(half, lerpf(sill, spring, (N - i) / 6.0))]
		var a: float
		if i < 14.0: a = lerpf(PI, PI - corner, (i - 6.0) / 8.0)
		elif i > N - 14.0: a = lerpf(0.0, corner, (N - 6.0 - i) / 8.0)
		else: a = lerpf(PI - corner, corner, (i - 14.0) / (N - 28.0))
		var dir := Vector2(cos(a), sin(a))
		return [Vector2(0, spring) + dir * R, Vector2(0, spring) + dir * minf(half / maxf(absf(dir.x), 0.001), (top - spring) / maxf(dir.y, 0.001))]
	patch(s, N, 12, func(u: float, v: float) -> Vector3:
		var e: Array = rim.call(u)
		var q: Vector2 = (e[1] as Vector2).lerp(e[0], 1.0 - (1.0 - v) * (1.0 - v))
		var gap := q.distance_to(e[0])
		var relief := (height(layer, (q.x + 2.0) / 4.0, 1.0 - q.y / 4.0) - 0.6) * 0.1 * smoothstep(0.0, 0.1, gap) * smoothstep(0.0, 0.12, half - absf(q.x))
		return Vector3(q.x, q.y, face.call(q.x, q.y) + 0.1 * (1.0 - smoothstep(0.3, 0.38, gap)) + relief), layer)
	patch(s, N, 5, func(u: float, v: float) -> Vector3:
		var q: Vector2 = rim.call(u)[0]
		return Vector3(q.x, q.y, lerpf(face.call(q.x, q.y) + 0.1, inner, v)), layer, 0.85)
	if solid: patch(s, N, 6, func(u: float, v: float) -> Vector3:
		var e: Array = rim.call(1.0 - u)
		var q: Vector2 = (e[1] as Vector2).lerp(e[0], v)
		return Vector3(q.x, q.y, inner), layer)
	var z0: float = face.call(0.0, sill) + 0.1
	slab(s, Vector3(-R, sill, inner), Vector3(R, sill, inner), Vector3(R, sill, z0), Vector3(-R, sill, z0), 6, 3, _ground, 0.03, 0.95)
	var w := room.x
	var h := sill + room.y
	var back := inner - room.z
	slab(s, Vector3(-w, sill, back), Vector3(w, sill, back), Vector3(w, sill, inner), Vector3(-w, sill, inner), 14, 10, _ground, 0.03)
	slab(s, Vector3(-w, h, back), Vector3(w, h, back), Vector3(w, sill, back), Vector3(-w, sill, back), 14, 8, layer, 0.07)
	slab(s, Vector3(-w, h, inner), Vector3(-w, h, back), Vector3(-w, sill, back), Vector3(-w, sill, inner), 10, 8, layer, 0.07)
	slab(s, Vector3(w, h, back), Vector3(w, h, inner), Vector3(w, sill, inner), Vector3(w, sill, back), 10, 8, layer, 0.07)
	slab(s, Vector3(-w, h, inner), Vector3(w, h, inner), Vector3(w, h, back), Vector3(-w, h, back), 8, 6, layer, 0.0, 0.5)


func stairs_down(id: String, layer: int) -> void:
	const N := 10                    # gentler than the camera looks down, or the treads would hide behind each other
	const RISE := 0.19
	const RUN := 0.62
	const W := 1.6
	const D := N * RISE
	const Z := -8.0                  # tile edge: the arch stands in for the wall panel there, with the same plinth and cornice
	var s := Soup.new()
	slab(s, Vector3(-W, 0, -0.4), Vector3(W, 0, -0.4), Vector3(W, 0, 0), Vector3(-W, 0, 0), 6, 1, _ground, 0.0)
	for i in N:
		var z := -0.4 - i * RUN
		var y := -(i + 1) * RISE
		slab(s, Vector3(W, y + RISE, z), Vector3(-W, y + RISE, z), Vector3(-W, y, z), Vector3(W, y, z), 6, 1, layer, 0.0, 0.8)
		var nose := z - RUN + 0.15                                   # worn pale edge, grime behind it: from above only this tells the steps apart
		slab(s, Vector3(-W, y, z - RUN), Vector3(W, y, z - RUN), Vector3(W, y, nose), Vector3(-W, y, nose), 8, 1, layer, 0.0, 1.22)
		slab(s, Vector3(-W, y, nose), Vector3(W, y, nose), Vector3(W, y, z), Vector3(-W, y, z), 8, 2, _ground, 0.02, 0.68)
	slab(s, Vector3(-W, -D, Z + 0.63), Vector3(W, -D, Z + 0.63), Vector3(W, -D, -6.6), Vector3(-W, -D, -6.6), 6, 2, _ground, 0.03, 0.8)
	for k: float in [-1.0, 1.0]:
		var a := Vector3(k * W, 0.55, 0.0 if k < 0 else -7.7)
		var b := Vector3(k * W, 0.55, -7.7 if k < 0 else 0.0)
		slab(s, a, b, b + Vector3.DOWN * (D + 0.65), a + Vector3.DOWN * (D + 0.65), 22, 8, layer, 0.07)
		var o := Vector3(k * 0.45, 0, 0)
		slab(s, b + o, a + o, a + o + Vector3.DOWN * 0.6, b + o + Vector3.DOWN * 0.6, 22, 2, layer, 0.05)
		var l := minf(a.x, a.x + o.x)
		slab(s, Vector3(l, 0.55, -7.7), Vector3(l + 0.45, 0.55, -7.7), Vector3(l + 0.45, 0.55, 0), Vector3(l, 0.55, 0), 1, 20, layer, 0.0, 1.15)
		slab(s, Vector3(l, 0.55, 0), Vector3(l + 0.45, 0.55, 0), Vector3(l + 0.45, -0.05, 0), Vector3(l, -0.05, 0), 1, 2, layer, 0.0)
	archway(s, 2.0, 4.0, -D, -0.7, func(_x: float, y: float) -> float: return Z + 0.36 + 0.17 * (1.0 - smoothstep(0.42, 0.56, y)) + 0.16 * smoothstep(3.42, 3.52, y), Z - 0.5, Vector3(3.2, 3.1, 6.6), layer)      # deep: from above one sees its floor run on, not its back wall
	var out := ArrayMesh.new()
	emit(out, s, occluder([s]), 1.1, false)
	save(out, id)


## A flight behind the room's wall: from inside one sees an archway, flush with the wall, and the steps climbing away through it.
func stairs_up(id: String, layer: int) -> void:
	const N := 10
	const RISE := 0.25
	const RUN := 0.5
	const W := 1.7
	const FOOT := -0.9
	const D := N * RISE
	const BACK := -7.7
	const H := 4.6
	var s := Soup.new()
	for i in N:
		var z := FOOT - i * RUN
		var y := (i + 1) * RISE
		slab(s, Vector3(-W, y, z), Vector3(W, y, z), Vector3(W, y - RISE, z), Vector3(-W, y - RISE, z), 6, 1, layer, 0.0, 1.0)
		slab(s, Vector3(-W, y, z - RUN), Vector3(W, y, z - RUN), Vector3(W, y, z), Vector3(-W, y, z), 8, 2, _ground, 0.03, 1.15)
	slab(s, Vector3(-W, D, BACK), Vector3(W, D, BACK), Vector3(W, D, FOOT - N * RUN), Vector3(-W, D, FOOT - N * RUN), 6, 3, _ground, 0.03)
	var face := func(_x: float, y: float) -> float: return 0.36 + 0.17 * (1.0 - smoothstep(0.42, 0.56, y)) + 0.16 * smoothstep(3.42, 3.52, y)
	archway(s, 2.0, 4.0, 0.0, 1.8, face, -0.5, Vector3(W, H, -0.5 - BACK), layer, true)
	slab(s, Vector3(W, H, -0.5), Vector3(-W, H, -0.5), Vector3(-W, 4, -0.5), Vector3(W, 4, -0.5), 4, 1, layer, 0.0)
	slab(s, Vector3(-2, 4, -0.5), Vector3(2, 4, -0.5), Vector3(2, 4, 0.52), Vector3(-2, 4, 0.52), 8, 1, layer, 0.0, 0.42)
	var out := ArrayMesh.new()
	emit(out, s, occluder([s]), 1.1, true)
	save(out, id)
	# Outside of the stairwell, drawn in the colour of the dark: nothing of the lit steps shows over the room's wall.
	s = Soup.new()
	const O := W + 0.05
	const T := H + 0.05
	slab(s, Vector3(-O, T, BACK), Vector3(O, T, BACK), Vector3(O, T, -0.5), Vector3(-O, T, -0.5), 1, 1, layer, 0.0, 0.0)
	slab(s, Vector3(-O, T, -0.5), Vector3(O, T, -0.5), Vector3(O, 4, -0.5), Vector3(-O, 4, -0.5), 1, 1, layer, 0.0, 0.0)
	slab(s, Vector3(-O, T, BACK), Vector3(-O, T, -0.5), Vector3(-O, 0, -0.5), Vector3(-O, 0, BACK), 1, 1, layer, 0.0, 0.0)
	slab(s, Vector3(O, T, -0.5), Vector3(O, T, BACK), Vector3(O, 0, BACK), Vector3(O, 0, -0.5), 1, 1, layer, 0.0, 0.0)
	out = ArrayMesh.new()
	emit(out, s, null, 1.0, false)
	save(out, "stairs_up_shell")

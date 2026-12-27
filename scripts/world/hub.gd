class_name Hub
extends World
## The Last Hearth: level up, forge, choose a floor.

var spawn := Vector3.ZERO


func build() -> void:
	theme = {"fog": Color(0.02, 0.014, 0.014), "ambient": Color(0.42, 0.44, 0.56), "sun": Color(0.62, 0.7, 1.0), "torch": Color(1.0, 0.5, 0.18), "tint": Color(1.0, 0.96, 0.92), "wall": "ashlar", "moss": Color(0.09, 0.1, 0.05, 0.6), "wet": 0.3}
	rng.seed = 4242
	setup_environment()
	for x in 7:
		for y in 7: tiles[Vector2i(x, y)] = 0
	for y in range(-2, 0):
		for x in [3, 2, 4]: tiles[Vector2i(x, y)] = 0
	build_tiles()
	for t: Array in [[Vector2i(1, 0), Vector2i.UP], [Vector2i(5, 0), Vector2i.UP], [Vector2i(0, 3), Vector2i.LEFT], [Vector2i(6, 3), Vector2i.RIGHT], [Vector2i(1, 6), Vector2i.DOWN], [Vector2i(5, 6), Vector2i.DOWN]]:
		torch(t[0], t[1], t[0].y != 6)
	for t: Array in [[Vector2i(0, 1), Vector2i.LEFT], [Vector2i(0, 5), Vector2i.LEFT], [Vector2i(6, 1), Vector2i.RIGHT], [Vector2i(6, 5), Vector2i.RIGHT], [Vector2i(3, 6), Vector2i.DOWN]]:
		batch("banner_patternA_red", t[0], Transform3D(Basis(Vector3.UP, atan2(-t[1].x, -t[1].y)), pos(t[0]) + Vector3(t[1].x, 0, t[1].y) * T * 0.5))
	var c := Vector3(14, 0, 14)
	# Hearth
	for i in 9:
		var a := TAU * i / 9.0
		batch("rubble_half", Vector2i(3, 3), Transform3D(Basis(Vector3.UP, -a).scaled(Vector3.ONE * 0.15), c + Vector3(cos(a), 0, sin(a)) * 1.25))
	var sword := Art.node("sword_2handed", "prop", Color.WHITE, Color(0.35, 0.09, 0.02))
	add_child(sword)
	sword.position = c + Vector3.UP * 1.75
	sword.rotation_degrees = Vector3(180, 25, 7)
	for i in 3:
		var f := Game.fx.flame([2.3, 1.6, 1.7][i], Color(1.0, 0.48, 0.13))
		add_child(f)
		f.position = c + [Vector3.ZERO, Vector3(0.45, 0, 0.25), Vector3(-0.4, 0, 0.2)][i]
	var l := OmniLight3D.new()
	l.light_color = Color(1.0, 0.55, 0.22)
	l.light_energy = 3.2
	l.omni_range = 15.0
	l.position = c + Vector3.UP * 2.0
	add_child(l)
	box(Vector3(2.2, 2, 2.2), Transform3D(Basis.IDENTITY, c + Vector3.UP))
	add_interactable(c, "Rest at the Hearth", func() -> void: Game.main.open_menu("hearth"), 3.6)
	# Smith
	var sp := Vector3(5, 0, 7)
	batch("table_medium_decorated_A", Vector2i(1, 1), Transform3D(Basis.IDENTITY, sp + Vector3(1.9, 0, 1.0)))
	batch("sword_shield_gold", Vector2i(0, 1), Transform3D(Basis(Vector3.UP, PI / 2), Vector3(0.55, 2.2, 9.5)))
	batch("crates_stacked", Vector2i(0, 0), Transform3D(Basis.IDENTITY, Vector3(2.2, 0, 2.4)))
	box(Vector3(2, 1.4, 2), Transform3D(Basis.IDENTITY, sp + Vector3(1.9, 0.7, 1.0)))
	_npc("Barbarian", sp, 0.9, "axe_1handed", "Idle")
	add_interactable(sp + Vector3(0.8, 0, 0.6), "Forge (Brannoc)", func() -> void: Game.main.open_menu("forge"), 3.2)
	# Seer
	var wp := Vector3(23, 0, 7)
	batch("shelf_small_candles", Vector2i(6, 1), Transform3D(Basis(Vector3.UP, -PI / 2), Vector3(27.2, 1.6, 7)))
	batch("trunk_medium_A", Vector2i(6, 0), Transform3D(Basis(Vector3.UP, -0.5), Vector3(25.6, 0, 3.6)))
	batch("coin_stack_large", Vector2i(6, 0), Transform3D(Basis.IDENTITY, Vector3(24.0, 0, 3.0)))
	_npc("Mage", wp, -0.9, "staff", "Idle")
	add_interactable(wp + Vector3(-0.8, 0, 0.6), "Skills (Ysolde)", func() -> void: Game.main.open_menu("skills"), 3.2)
	# Gate
	var g := Vector3(14, 0, -5.5)
	var glow := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(6.5, 6.5)
	glow.mesh = qm
	glow.material_override = Game.fx.glow_mat(Color(1.0, 0.4, 0.12))
	glow.position = g + Vector3.UP * 1.8
	add_child(glow)
	var gl := OmniLight3D.new()
	gl.light_color = Color(1.0, 0.4, 0.12)
	gl.light_energy = 3.0
	gl.omni_range = 9.0
	gl.position = g + Vector3(0, 2, 1.5)
	add_child(gl)
	batch("pier", Vector2i(2, -1), Transform3D(Basis.IDENTITY, Vector3(10.6, 0, -4.4)))
	batch("pier", Vector2i(4, -1), Transform3D(Basis.IDENTITY, Vector3(17.4, 0, -4.4)))
	add_interactable(g, "Descend", func() -> void: Game.main.open_menu("gate"), 4.2)
	flush()
	spawn = Vector3(14, 0, 19.5)
	Sfx.music("music_hub")


func _npc(m: String, p: Vector3, yaw: float, weapon: String, clip: String) -> void:
	var a := ActorModel.new()
	add_child(a)
	a.setup(m)
	a.equip(weapon)
	a.loop(clip)
	a.position = p
	a.rotation.y = yaw
	box(Vector3(1, 2, 1), Transform3D(Basis.IDENTITY, p + Vector3.UP))

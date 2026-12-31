extends Node
## Renders representative screenshots. Run: godot res://tests/shots.tscn -- <out_dir> [name...]
var out := "/tmp"
var only: PackedStringArray = []


func _ready() -> void:
	Game.save_enabled = false
	Game.profile = Game.new_profile()
	if OS.has_environment("Q"): Game.profile.settings.quality = int(OS.get_environment("Q"))
	Game.recompute()
	var a := OS.get_cmdline_user_args()
	if a.size() > 0: out = a[0]
	only = a.slice(1)
	seed(3)
	add_child(load("res://scenes/main.tscn").instantiate())
	run.call_deferred()


func want(n: String) -> bool: return only.is_empty() or n in only


func shot(n: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [out, n])
	print("shot %s draws %d prims %d foes %d" % [n, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME), Game.foes.size()])


func wait(t: float) -> void: await get_tree().create_timer(t).timeout


func gear(n: int, minr := 2) -> void:
	for i in n:
		var it := Loot.generate(Game.rng, 6, minr + Game.rng.randi() % (6 - minr))
		Game.profile.bag.append(it)


func room(lv: int, type := "") -> void:
	var m: Node = Game.main
	m._load_world(lv)
	var d: Dungeon = m.world
	for r in d.rooms:
		if (type != "" and r.type == type) or (type == "" and r.type == "combat"):
			var c := d.center(r)
			Game.player.teleport(c + Vector3(0, 0, 6), PI)
			Game.camera.snap(c + Vector3(0, 0, 6), 0.0)
			break


func run() -> void:
	var m: Node = Game.main
	Controls.touch = true
	Game.apply_settings()
	if want("title"):
		await wait(1.6)
		await shot("title")
	m.start_game()
	m._fade.color.a = 0.0
	Controls.touch = true
	if want("hub"):
		await wait(1.0)
		await shot("hub")
	if want("combat"):
		room(int(OS.get_environment("LV")) if OS.has_environment("LV") else 1)
		Game.profile.tutorial = 2
		var b := TestBot.new()
		add_child(b)
		Game.player.god = true
		for i in 5:
			await wait(1.3)
			await shot("combat%d" % i)
		b.queue_free()
	if want("boss"):
		room(3, "boss")
		await wait(3.4)
		await shot("boss")
	if want("top"):             # the last battle's room: from the doorway, inside, from its edge, the way down open
		m._load_world(100)
		var d: Dungeon = m.world
		d.set_physics_process(false)
		var r := d.rooms[d.layout.exit]
		var c := d.center(r)
		var way := (d.center(d.rooms[r.links[0]]) - c).normalized()
		for e: Array in [["door", way * 24.0, -way], ["in", way * 9.0, -way], ["south", Vector3(0, 0, 2), Vector3(0, 0, 1)], ["north", Vector3(0, 0, 11), Vector3(0, 0, -1)], ["edge", Vector3(12, 0, 0), Vector3(1, 0, 0.3)]]:
			Game.player.teleport(c + e[1], atan2(e[2].x, e[2].z))
			Game.camera.snap(c + e[1], atan2(-e[2].x, -e[2].z))
			Game.camera.pitch = -0.2 if e[0] in ["north", "south"] else -0.5
			await wait(1.4)
			await shot("top_" + e[0])
		var cam := Camera3D.new()
		d.add_child(cam)
		cam.position = c + Vector3(16, 24, 30)
		cam.look_at(c + Vector3(0, 6, 0))
		cam.far = 600.0
		cam.make_current()
		await shot("top_over")
		d.open_stairs("on")
		Game.camera.cam.make_current()
		var out_: Vector3 = d.stairs.on.basis.z
		Game.player.teleport(d.stairs.on.origin + out_ * 5.0, atan2(-out_.x, -out_.z))
		Game.camera.snap(Game.player.global_position, atan2(out_.x, out_.z))
		await wait(1.0)
		await shot("top_stairs")
		d.set_physics_process(true)
		Game.player.god = true
		Game.player.teleport(c + way * 12.0, atan2(-way.x, -way.z))
		Game.camera.snap(c + way * 12.0, atan2(way.x, way.z))
		await wait(5.0)
		await shot("top_battle")
	if want("climb"):           # the stairs: the gate at home, a floor's first and last room, coming home
		var pl := Game.player
		m._load_world(0)
		pl.teleport(m.world.stairs.on * Vector3(0, 0, 6.0), PI)
		Game.camera.snap(pl.global_position, 0.0)
		await wait(1.0)
		await shot("climb_gate")
		for lv: int in [1, 8, 40]:
			m.go(lv)
			await wait(0.75)
			await shot("climb_%d_rising" % lv)
			while m._busy: await get_tree().process_frame
			await wait(0.8)
			await shot("climb_%d_start" % lv)
			var fl: Dungeon = m.world
			var b: Transform3D = fl.stairs.back
			pl.teleport(b * Vector3(0, 0, 3.0), atan2(-b.basis.z.x, -b.basis.z.z))
			Game.camera.snap(pl.global_position, atan2(b.basis.z.x, b.basis.z.z))
			await wait(0.8)
			await shot("climb_%d_back" % lv)
			fl.set_physics_process(false)
			var o: Transform3D = fl.stairs.on
			pl.teleport(o * Vector3(0, 0, 6.0), atan2(-o.basis.z.x, -o.basis.z.z))
			Game.camera.snap(pl.global_position, atan2(o.basis.z.x, o.basis.z.z))
			await wait(0.8)
			await shot("climb_%d_sealed" % lv)
			fl._open_way_on()
			await wait(1.4)
			await shot("climb_%d_open" % lv)
			pl.control = false
			m._leave_by("on")
			await wait(1.2)
			await shot("climb_%d_leaving" % lv)
			await wait(1.0)
		m.go(0)
		await wait(0.75)
		await shot("climb_home_down")
		while m._busy: await get_tree().process_frame
		await wait(0.8)
		await shot("climb_home")
	if want("lineup"):          # close-up of every character model under dungeon light
		for lv in ([1, 4, 7, 10] if only.has("themes") else [1]):
			m._load_world(lv)
			var d: Dungeon = m.world
			d.set_physics_process(false)
			var c := d.center(d.rooms[0])
			Game.player.teleport(c + Vector3(0, 0, 2.2), 0.0)
			var names := ["Barbarian", "Skeleton_Warrior", "Knight", "Rogue_Hooded", "Skeleton_Rogue", "Mage", "Skeleton_Minion", "Skeleton_Mage"]
			var arms := ["axe_2handed", "Skeleton_Axe", "sword_2handed_color", "dagger", "Skeleton_Blade", "staff", "Skeleton_Blade", "Skeleton_Staff"]
			for i in names.size():
				var a := ActorModel.new()
				d.add_child(a)
				a.setup(names[i])
				a.equip(arms[i])
				a.loop("Idle_Combat" if i % 2 else "2H_Melee_Idle")
				a.position = c + Vector3((i - 3.5) * 1.5, 0, -1.0 - (i % 2) * 0.7)
			var cam := Camera3D.new()
			d.add_child(cam)
			cam.position = c + Vector3(0, 1.9, 5.2)
			cam.look_at(c + Vector3(0, 1.0, -1.0))
			cam.fov = 58
			cam.make_current()
			Game.player.visible = false
			Game.hud.visible = false
			await wait(0.5)
			await shot("lineup%d" % lv)
		Game.hud.visible = true
	if want("menus"):
		m._load_world(0)
		Game.profile.embers = 5000
		Game.profile.shards = 80
		gear(22)
		var p: Dictionary = Game.profile.bag[3]
		m.open_menu("character")
		m.menus._sel = p
		m.menus.refresh()
		await wait(0.3)
		await shot("menu_char")
		m.menus.open("forge")
		m.menus._sel = Game.profile.equip.weapon1
		m.menus._sel_slot = "weapon1"
		m.menus.refresh()
		await wait(0.2)
		await shot("menu_forge")
		Game.profile.max_floor = 6
		Game.profile.lost = {"floor": 2, "room": 0, "amount": 340}
		for n in ["skills", "hearth", "gate", "settings", "controls", "pause", "portal", "leave"]:
			m.menus.open(n)
			await wait(0.3)
			await shot("menu_" + n)
	get_tree().quit()

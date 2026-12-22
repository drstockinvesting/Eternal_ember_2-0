extends Node
## Flow: title -> hub -> floors -> death/portal. Owns the world, player, camera and UI.

var world: World
var level := 0            ## 0 = hub
var player: Player
var camera: CameraRig
var fx: Fx
var hud: Hud
var menus: Menus
var _root3d := Node3D.new()
var _busy := false
var _fade := ColorRect.new()
var in_title := true


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	Game.main = self
	_root3d.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(_root3d)
	fx = Fx.new()
	_root3d.add_child(fx)
	Game.fx = fx
	camera = CameraRig.new()
	_root3d.add_child(camera)
	Game.camera = camera
	var ui := CanvasLayer.new()
	add_child(ui)
	hud = Hud.new()
	Game.hud = hud
	ui.add_child(hud)
	menus = Menus.new()
	ui.add_child(menus)
	_fade.color = Color.BLACK
	_fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(_fade)
	player = Player.new()
	player.died.connect(_on_death)
	_root3d.add_child(player)
	_load_world(0)
	title()


func title() -> void:
	in_title = true
	player.control = false
	hud.visible = false
	Controls.gameplay = false
	camera.cinematic = 0.12
	camera.pitch = -0.26
	menus.open("title")
	_fade_to(0.0, 1.2)


func start_game() -> void:
	in_title = false
	menus.close()
	camera.cinematic = 0.0
	player.control = true
	hud.visible = true
	Controls.gameplay = true
	Sfx.play("ignite", -4.0)
	if Game.profile.tutorial == 0:
		Game.profile.tutorial = 1
		hud.banner("THE LAST HEARTH", Color(1.0, 0.7, 0.35), "Walk to the burning gate to descend")


func _fade_to(a: float, t := 0.35) -> Signal:
	var tw := create_tween()
	tw.tween_property(_fade, "color:a", a, t)
	return tw.finished


func _load_world(n: int) -> void:
	if world:
		world.queue_free()
		_root3d.remove_child(world)
	for p in get_tree().get_nodes_in_group("projectile"): p.queue_free()
	Game.foes.clear()
	fx.clear()
	hud.boss = null
	level = n
	if n == 0:
		var h := Hub.new()
		world = h
		_root3d.add_child(h)
		h.build()
		player.teleport(h.spawn, PI)
		camera.snap(h.spawn, 0.0)
	else:
		var d := Dungeon.new()
		world = d
		_root3d.add_child(d)
		d.build(n, Game.floor_seed(n))
		d.floor_cleared.connect(_on_floor_cleared)
		var start := d.center(d.rooms[0])
		var nxt: Dictionary = d.rooms[d.rooms[0].links[0]]
		var to := d.center(nxt) - start
		player.teleport(start, atan2(to.x, to.z))
		camera.snap(start, atan2(-to.x, -to.z))


func go(n: int) -> void:
	if _busy: return
	_busy = true
	menus.close()
	player.control = false
	await _fade_to(1.0)
	_load_world(n)
	player.restore()
	Game.save_game()
	for i in 2: await get_tree().process_frame
	player.control = true
	_fade_to(0.0, 0.6)
	if n > 0: hud.banner(world.theme.name.to_upper(), Color(0.95, 0.85, 0.7), "Floor %d" % n)
	_busy = false


func _on_floor_cleared() -> void:
	Game.profile.clears[str(level)] = Game.profile.clears.get(str(level), 0) + 1
	Game.profile.max_floor = maxi(Game.profile.max_floor, level + 1)
	Game.profile.best_floor = maxi(Game.profile.best_floor, level)
	Game.save_game()


func _on_death() -> void:
	Game.profile.deaths += 1
	var had: bool = not Game.profile.lost.is_empty()
	var amount: int = Game.profile.embers
	# Souls stakes: everything you carry is left where you fell; a second death erases it.
	if level > 0 and amount > 0:
		Game.profile.lost = {"floor": level, "room": (world as Dungeon).current, "amount": amount}
		Game.profile.embers = 0
	elif had: Game.profile.lost = {}
	Game.save_game()
	Game.profile_changed.emit()
	Sfx.music("")
	hud.boss = null
	camera.cinematic = 0.15
	hud.banner("YOU FELL", Color(0.85, 0.15, 0.1), "%d Embers lie on floor %d" % [amount, level] if amount > 0 else "", 3.2)
	await get_tree().create_timer(3.0).timeout
	await _fade_to(1.0, 0.6)
	camera.cinematic = 0.0
	_load_world(0)
	player.restore()
	player.model.play("Idle", 1.0, 0.0)
	_fade_to(0.0, 0.8)


func open_menu(id: String) -> void:
	if player.state == Player.S.DEAD or _busy: return
	get_tree().paused = true
	Controls.gameplay = false
	hud.release_touches()
	Sfx.play("ui")
	if id == "hearth":
		player.restore()
		Game.save_game()
	menus.open(id)


func close_menu() -> void:
	menus.close()
	get_tree().paused = false
	Controls.gameplay = true
	Game.save_game()
	# Swallow the click/tap that closed the menu so it doesn't swing the sword.
	player._buf = ""


func portal_menu() -> void:
	open_menu("portal")


func world_strike(p: Vector3, fwd: Vector3, reach: float, cos_arc: float) -> void:
	world.strike(p, fwd, reach, cos_arc)


func walkable(p: Vector3) -> bool:
	return world.walkable(p)


func summon(p: Vector3, n: int, lvl: int) -> void:
	if world is Dungeon: (world as Dungeon).summon(p, n, lvl)


func _process(_dt: float) -> void:
	if in_title or _busy: return
	if Input.is_action_just_pressed("pause"):
		if menus.current == "": open_menu("pause")
		elif menus.current != "title": close_menu()
		return
	if Input.is_action_just_pressed("menu"):
		if menus.current == "": open_menu("character")
		elif menus.current == "character": close_menu()
		return
	if menus.current != "": return
	var i := world.nearest_interactable(player.global_position) if player.state == Player.S.MOVE else {}
	hud.prompt = i.get("label", "")
	if not i.is_empty() and Input.is_action_just_pressed("interact"): i.fn.call()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:      # Android back button
		if in_title: get_tree().quit()
		elif menus.current == "": open_menu("pause")
		else: close_menu()
	elif what == NOTIFICATION_APPLICATION_PAUSED and is_inside_tree() and not in_title and menus and menus.current == "":
		open_menu("pause")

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
var story: Opening           ## while the opening is being played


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
	if story: leave_story()
	in_title = true
	player.control = false
	hud.visible = false
	Controls.gameplay = false
	camera.cinematic = 0.12
	camera.pitch = -0.26
	menus.open("title")
	_fade_to(0.0, 1.2)


## From the title: the opening, if this hero has not seen the end of it yet, else straight to the Hearth.
func begin() -> void:
	if Story.pending(Game.profile): tell(Game.profile.story)
	else: start_game()


## Plays the opening from a chapter on (Story.CHAPTERS).
func tell(chapter := "") -> void:
	if story: leave_story()
	in_title = false
	menus.close()
	camera.cinematic = 0.0
	player.control = true
	hud.visible = true
	Controls.gameplay = true
	Sfx.play("ignite", -4.0)
	story = Opening.new()
	add_child(story)
	story.begin(chapter)


## The opening once more, from Settings: at the title or at the Hearth. The hero waits, untouched, until it is over or left.
func replay() -> void:
	if _busy or story or level > 0: return
	_busy = true
	await _fade_to(1.0, 0.45)
	if get_tree().paused: close_menu()
	Game.set_aside()
	tell(Story.CHAPTERS[0])
	_busy = false
	_fade_to(0.0, 0.6)


## Puts away everything the opening changed and brings back the Hearth.
func leave_story() -> void:
	story.close()
	story.queue_free()
	story = null
	if Game.replaying():
		Game.take_up()
		player._gear_key = ""
		player.refresh_gear()
	_load_world(0)
	player.restore()


## The opening is over, or the player has had enough of it: on with the game.
func end_story() -> void:
	if _busy or story == null: return
	_busy = true
	player.control = false
	await _fade_to(1.0, 0.6)
	Game.own().story = Story.DONE
	leave_story()
	Game.save_game()
	_busy = false
	start_game()
	_fade_to(0.0, 0.8)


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
		hud.banner("THE LAST HEARTH", Color(1.0, 0.7, 0.35), "Walk to the burning gate to climb")


func _fade_to(a: float, t := 0.35) -> Signal:
	var tw := create_tween()
	tw.tween_property(_fade, "color:a", a, t)
	return tw.finished


## Takes down the world there is and puts up another, still to be built.
func stage(w: World) -> void:
	if world:
		world.queue_free()
		_root3d.remove_child(world)
	for p in get_tree().get_nodes_in_group("projectile"): p.queue_free()
	Game.foes.clear()
	fx.clear()
	hud.bosses.clear()
	camera.follow(0.0)
	camera.cam.far = 90.0
	camera.rest = -0.5
	camera.look_up = 0.3
	Sfx.ambience("")
	world = w
	_root3d.add_child(w)


func _load_world(n: int) -> void:
	var from_above := n < level
	level = n
	if n == 0:
		var h := Hub.new()
		stage(h)
		h.build()
		player.teleport(h.spawn, PI)
		camera.snap(h.spawn, 0.0)
	elif Refuges.has(n):
		var r := Refuge.new()
		stage(r)
		r.build(n, from_above)
		player.teleport(r.spawn, PI)
		camera.snap(r.spawn, 0.0)
		Game.profile.max_floor = maxi(Game.profile.max_floor, n + 1)      # nothing to win here before one may go on
		Game.profile.best_floor = maxi(Game.profile.best_floor, n)
	else:
		var d := Dungeon.new()
		stage(d)
		d.build(n, Game.floor_seed(n))
		d.floor_cleared.connect(_on_floor_cleared)
		var start: Vector3 = d.stairs.back * ARRIVE
		var to: Vector3 = d.stairs.back.basis.z      # the stairs the hero came up by are behind them
		player.teleport(start, atan2(to.x, to.z))
		camera.snap(start, atan2(-to.x, -to.z))


const ARRIVE := Vector3(0, 0, 3.4)        ## where a floor starts, seen from the head of the stairs that lead up to it

## Changes floor, by the stairs if the hero stands at them. The hero walks up onto a new floor, the stairs behind.
## Going back to the Hearth or to a refuge, the hero comes down out of the stairs that lead on from there.
func go(n: int, arrive := true) -> void:
	if _busy: return
	_busy = true
	menus.close()
	hud.prompt = ""
	player.control = false
	var by: String = world.nearest_interactable(player.global_position).get("label", "")
	var down := n < level
	if n > level and by == "Climb": await _leave_by("on")
	elif n < level and by == "Descend": await _leave_by("back")
	elif n < level and by == "Return to the Hearth": await _leave_by("on")
	await _fade_to(1.0)
	player.walk = Vector3.ZERO
	_load_world(n)
	player.restore()
	Game.save_game()
	var by_stairs: Transform3D = world.stairs.on if down else world.stairs.back
	if arrive:
		var step := by_stairs * (Vector3(0, 1.4, -3.2) if down else Vector3(0, -1.0, -3.6))
		player.teleport(step, atan2(by_stairs.basis.z.x, by_stairs.basis.z.z))
		camera.snap(step, atan2(-by_stairs.basis.z.x, -by_stairs.basis.z.z))
	for i in 2: await get_tree().process_frame
	_fade_to(0.0, 0.6)
	if n > 0: hud.banner(world.theme.name.to_upper(), Color(0.95, 0.85, 0.7), Refuges.floor_line(n))
	if arrive: await _stroll(by_stairs * (Vector3(0, 0, 7.0 if n == 0 else 4.6) if down else ARRIVE), 3.5)
	player.walk = Vector3.ZERO
	player.control = true
	_busy = false


## Walks to the flight, around the parapet if need be, and starts along it while the camera tilts to look after the hero.
func _leave_by(way: String) -> void:
	var flight: Transform3D = world.stairs[way]
	var up: bool = world.flights[way] == "up"
	var far := -5.4 if up else -8.6
	var tilt := -0.12 if up else -0.75
	camera.lock = null
	var at := flight.affine_inverse() * player.global_position
	if absf(at.x) > 1.3 and at.z < 1.0: await _stroll(flight * Vector3(signf(at.x) * 3.8, 0, 1.4), 1.2)
	if absf(at.x) > 0.8 or at.z > 0.8: await _stroll(flight * Vector3(0, 0, 0.8), 1.2)
	var tw := create_tween().set_parallel().set_trans(Tween.TRANS_SINE)
	tw.tween_property(camera, "yaw", camera.yaw + angle_difference(camera.yaw, atan2(flight.basis.z.x, flight.basis.z.z)), 0.9)
	tw.tween_property(camera, "pitch", tilt, 0.9)
	_stroll(flight * Vector3(0, 0, minf(far, (flight.affine_inverse() * player.global_position).z)), 3.5)
	await get_tree().create_timer(1.1).timeout


## Scripted walk toward a point; gives up after `limit` seconds so a blocked path can never hang the game.
func _stroll(to: Vector3, limit: float) -> void:
	var here := world
	while limit > 0.0 and world == here and player.state != Player.S.DEAD:
		var d := to - player.global_position
		d.y = 0.0
		if d.length() < 0.35: break
		player.walk = d.normalized() * 0.62
		await get_tree().physics_frame
		limit -= get_physics_process_delta_time()
	if world == here: player.walk = Vector3.ZERO


func _on_floor_cleared() -> void:
	Game.profile.clears[str(level)] = Game.profile.clears.get(str(level), 0) + 1
	Game.profile.max_floor = maxi(Game.profile.max_floor, level + 1)
	Game.profile.best_floor = maxi(Game.profile.best_floor, level)
	Game.save_game()
	if Bosses.at(level) == "shatterer" and not Game.profile.ended: _ending()


## Once the loot has landed. Afterwards the hero stands in the same room, the way home open.
func _ending() -> void:
	var here := world
	var wait := 3.5
	while wait > 0.0 or menus.current != "" or _busy:
		await get_tree().process_frame
		if world != here or player.state == Player.S.DEAD: return
		wait -= get_process_delta_time()
	_busy = true
	Controls.gameplay = false
	hud.release_touches()
	get_tree().paused = true
	Game.profile.ended = true
	Game.save_game()
	hud.visible = false
	var e := Ending.new()
	hud.get_parent().add_child(e)
	Sfx.play("ignite", -4.0, 0.0, 0.6)
	await e.finished
	get_tree().paused = false
	hud.visible = true
	Controls.gameplay = true
	player._buf = ""
	_busy = false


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
	hud.bosses.clear()
	camera.cinematic = 0.15
	hud.banner("YOU FELL", Color(0.85, 0.15, 0.1), "%s Embers lie on floor %d" % [Loot.short(amount), level] if amount > 0 else "", 3.2)
	await get_tree().create_timer(3.0).timeout
	await _fade_to(1.0, 0.6)
	camera.cinematic = 0.0
	_load_world(Refuges.below(level))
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
		if menus.current == "" and not hud.bare: open_menu("character")
		elif menus.current == "character": close_menu()
		return
	if menus.current != "": return
	if (story and story.busy) or (world is Refuge and (world as Refuge).busy):
		hud.prompt = ""
		return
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

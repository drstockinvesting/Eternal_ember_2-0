extends Node3D
## Entry scene. Builds the world, player, camera and UI in code so the
## vertical slice has no hand-made scene dependencies yet.

var arena: Arena
var player: Player
var camera_rig: CameraRig
var hud: Hud
var touch: TouchControls
var inventory_panel: InventoryPanel


func _ready() -> void:
	_build_environment()
	arena = Arena.new()
	arena.name = "Arena"
	add_child(arena)

	player = Player.new()
	player.name = "Player"
	add_child(player)
	player.global_position = Vector3(0, 0.2, 0)
	arena.player = player

	camera_rig = CameraRig.new()
	camera_rig.name = "CameraRig"
	camera_rig.target = player
	add_child(camera_rig)
	camera_rig.snap_to_target()
	player.camera_rig = camera_rig

	hud = Hud.new()
	hud.player = player
	hud.camera = camera_rig.camera
	add_child(hud)
	hud.respawn_requested.connect(_on_respawn)
	hud.menu_requested.connect(_toggle_inventory)

	var touch_layer := CanvasLayer.new()
	touch_layer.layer = 4
	add_child(touch_layer)
	touch = TouchControls.new()
	touch_layer.add_child(touch)

	inventory_panel = InventoryPanel.new()
	add_child(inventory_panel)

	Events.player_died.connect(func() -> void: Input.mouse_mode = Input.MOUSE_MODE_VISIBLE)
	Events.level_up.connect(func(_l: int) -> void: player.refresh_stats(false))


func _build_environment() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.04, 0.02, 0.03)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.45, 0.35, 0.35)
	env.ambient_light_energy = 0.6
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.glow_enabled = true
	env.glow_intensity = 0.8
	env.glow_bloom = 0.1
	env.fog_enabled = true
	env.fog_light_color = Color(0.25, 0.08, 0.04)
	env.fog_density = 0.012
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.light_color = Color(1.0, 0.75, 0.6)
	sun.light_energy = 0.9
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 40.0
	sun.rotation = Vector3(deg_to_rad(-55.0), deg_to_rad(35.0), 0.0)
	add_child(sun)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("inventory") or event.is_action_pressed("pause"):
		if not inventory_panel.is_open():
			_toggle_inventory()
			get_viewport().set_input_as_handled()
		return
	# Desktop: capture the mouse for camera look on first click.
	if event is InputEventMouseButton and event.pressed and not OS.has_feature("mobile"):
		if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED and player.is_alive() and not inventory_panel.is_open():
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _toggle_inventory() -> void:
	if not player.is_alive():
		return
	inventory_panel.toggle()


func _on_respawn() -> void:
	arena.restart_run()
	camera_rig.snap_to_target()

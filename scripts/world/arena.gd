class_name Arena
extends Node3D
## Test arena: builds the level geometry and runs endless escalating waves.
## Every 5th wave is a boss wave. Handles loot drops and death remnants.

enum Phase { INTERMISSION, FIGHTING, DEFEATED }

const RADIUS := 26.0
const MAX_ALIVE := 14
const SPAWN_INTERVAL := 0.45
const INTERMISSION_TIME := 4.0
const WAVE_HEAL := 0.25

var phase: int = Phase.INTERMISSION
var wave := 0
var to_spawn: Array[Dictionary] = []
var spawn_timer := 0.0
var phase_timer := 2.0
var spawn_points: Array[Vector3] = []
var player: Node3D = null
var rng := RandomNumberGenerator.new()
var remnant_node: LootPickup = null
## Tests can turn off automatic waves.
var auto_waves := true


func _ready() -> void:
	rng.randomize()
	_build_level()
	Events.enemy_killed.connect(_on_enemy_killed)
	Events.player_died.connect(_on_player_died)


func alive_enemies() -> int:
	return get_tree().get_nodes_in_group("enemies").size()


func _physics_process(delta: float) -> void:
	match phase:
		Phase.INTERMISSION:
			if not auto_waves:
				return
			phase_timer -= delta
			if phase_timer <= 0.0:
				start_wave(wave + 1)
		Phase.FIGHTING:
			spawn_timer -= delta
			if not to_spawn.is_empty() and spawn_timer <= 0.0 and alive_enemies() < MAX_ALIVE:
				spawn_timer = SPAWN_INTERVAL
				var s: Dictionary = to_spawn.pop_front()
				spawn_enemy(str(s["type"]), bool(s["elite"]), bool(s["boss"]))
			if to_spawn.is_empty() and alive_enemies() == 0:
				_wave_cleared()


func start_wave(n: int) -> void:
	wave = n
	GameState.current_wave = n
	phase = Phase.FIGHTING
	to_spawn.clear()
	var count := EnemyArchetypes.wave_size(n)
	if EnemyArchetypes.is_boss_wave(n):
		to_spawn.append({"type": "brute", "elite": true, "boss": true})
		count = int(count * 0.5)
	for i in count:
		var elite := rng.randf() < EnemyArchetypes.elite_chance(n)
		to_spawn.append({"type": EnemyArchetypes.pick_type(n, rng), "elite": elite, "boss": false})
	spawn_timer = 0.3
	Events.wave_started.emit(n)


func _wave_cleared() -> void:
	phase = Phase.INTERMISSION
	phase_timer = INTERMISSION_TIME
	GameState.best_wave = maxi(GameState.best_wave, wave)
	if player and player.is_alive():
		player.heal(player.max_hp() * WAVE_HEAL)
	Events.wave_cleared.emit(wave)
	GameState.save_game()


func spawn_enemy(type_id: String, elite: bool = false, boss: bool = false, at: Variant = null) -> Enemy:
	var e := Enemy.new()
	e.setup(type_id, maxi(1, wave), elite, boss)
	add_child(e)
	var pos: Vector3
	if at is Vector3:
		pos = at
	else:
		pos = _pick_spawn_point()
	e.global_position = pos
	return e


func _pick_spawn_point() -> Vector3:
	# Prefer spawn points away from the player.
	var best := spawn_points[rng.randi_range(0, spawn_points.size() - 1)]
	if player:
		for i in 4:
			var c := spawn_points[rng.randi_range(0, spawn_points.size() - 1)]
			if c.distance_to(player.global_position) > best.distance_to(player.global_position):
				best = c
	return best + Vector3(rng.randf_range(-1.5, 1.5), 0.2, rng.randf_range(-1.5, 1.5))


func _on_enemy_killed(enemy: Node3D, xp: int) -> void:
	var e := enemy as Enemy
	var gained := int(round(float(xp) * GameState.style.xp_multiplier()))
	GameState.progression.add_xp(gained)
	if e == null:
		return
	var pos := e.global_position
	var stats := GameState.player_stats()
	var mf := float(stats.get("magic_find", 0.0)) + (0.5 if e.elite else 0.0)
	var ilvl := GameState.progression.level + int(wave / 2)
	var drops := 0
	if e.boss:
		_drop_item(GameState.generator.generate(ilvl + 2, mf + 1.0, -1, -1, Rarity.Tier.EPIC), pos)
		_drop_item(GameState.generator.generate_set_item(ilvl + 2), pos)
		drops = 2
	elif e.elite:
		_drop_item(GameState.generator.generate(ilvl + 1, mf, -1, -1, Rarity.Tier.RARE), pos)
		drops = 1
	elif rng.randf() < float(e.def.get("loot_chance", 0.2)):
		_drop_item(GameState.generator.generate(ilvl, mf), pos)
		drops = 1
	if rng.randf() < 0.6 or drops == 0:
		var range_: Array = e.def.get("shard_drop", [1, 3])
		var n := rng.randi_range(int(range_[0]), int(range_[1])) * (3 if e.elite else 1)
		_drop_shards(n, pos)


func _drop_item(item: Item, pos: Vector3) -> void:
	var l := LootPickup.new()
	l.item = item
	add_child(l)
	_scatter(l, pos)
	if item.rarity >= Rarity.Tier.EPIC:
		Events.toast("%s dropped: %s" % [Rarity.name_of(item.rarity), item.display_name()], item.color())


func _drop_shards(n: int, pos: Vector3) -> void:
	var l := LootPickup.new()
	l.shards = n
	add_child(l)
	_scatter(l, pos)


func _scatter(node: Node3D, pos: Vector3) -> void:
	var off := Vector3(rng.randf_range(-1.2, 1.2), 0, rng.randf_range(-1.2, 1.2))
	node.global_position = Vector3(pos.x, 0.05, pos.z)
	var t := node.create_tween()
	t.tween_property(node, "global_position", Vector3(pos.x, 0.05, pos.z) + off, 0.35).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func _on_player_died() -> void:
	phase = Phase.DEFEATED
	GameState.best_wave = maxi(GameState.best_wave, wave - 1)
	if remnant_node and is_instance_valid(remnant_node):
		remnant_node.queue_free()
		if GameState.remnant_shards > 0:
			Events.toast("Your old remnant faded away", Color(0.7, 0.7, 0.7))
	GameState.remnant_shards = GameState.inventory.ember_shards
	GameState.inventory.ember_shards = 0
	GameState.save_game()
	if GameState.remnant_shards > 0 and player:
		remnant_node = LootPickup.new()
		remnant_node.remnant = true
		remnant_node.shards = GameState.remnant_shards
		add_child(remnant_node)
		remnant_node.global_position = Vector3(player.global_position.x, 0.05, player.global_position.z)


## Clears mobs and drops (not the remnant) and restarts from wave 1.
func restart_run() -> void:
	for e in get_tree().get_nodes_in_group("enemies"):
		e.queue_free()
	for e in get_tree().get_nodes_in_group("enemy_projectiles"):
		e.queue_free()
	for l in get_tree().get_nodes_in_group("loot"):
		if l != remnant_node:
			l.queue_free()
	wave = 0
	to_spawn.clear()
	phase = Phase.INTERMISSION
	phase_timer = 3.0
	if player:
		player.respawn(Vector3(0, 0.2, 0))


# ------------------------------------------------------------------ level

func _build_level() -> void:
	var floor_body := StaticBody3D.new()
	floor_body.collision_layer = 1
	add_child(floor_body)
	var fcol := CollisionShape3D.new()
	var fshape := BoxShape3D.new()
	fshape.size = Vector3(RADIUS * 2.4, 1.0, RADIUS * 2.4)
	fcol.shape = fshape
	fcol.position = Vector3(0, -0.5, 0)
	floor_body.add_child(fcol)
	var floor_mesh := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = RADIUS + 1.0
	cyl.bottom_radius = RADIUS + 1.0
	cyl.height = 1.0
	cyl.radial_segments = 48
	floor_mesh.mesh = cyl
	floor_mesh.material_override = Visuals.mat(Color(0.16, 0.13, 0.12), Color.BLACK, 0.0, 0.0, 0.95)
	floor_mesh.position = Vector3(0, -0.5, 0)
	floor_body.add_child(floor_mesh)
	# Inner rune circle
	var rune := Visuals.cylinder(6.0, 0.02, Visuals.mat(Color(0.3, 0.12, 0.05), Color(1.0, 0.35, 0.05), 0.6))
	rune.position = Vector3(0, 0.01, 0)
	add_child(rune)
	# Walls
	var segments := 28
	for i in segments:
		var a := TAU * float(i) / float(segments)
		var pos := Vector3(cos(a), 0, sin(a)) * (RADIUS + 0.8)
		_add_block(pos + Vector3(0, 2.0, 0), Vector3(6.2, 4.0, 1.2), a, Color(0.22, 0.18, 0.17))
	# Pillars for cover and camera challenge
	for i in 6:
		var a := TAU * float(i) / 6.0 + 0.4
		_add_block(Vector3(cos(a), 0, sin(a)) * 13.0 + Vector3(0, 2.5, 0), Vector3(1.6, 5.0, 1.6), a, Color(0.28, 0.22, 0.2))
	# Braziers
	for i in 4:
		var a := TAU * float(i) / 4.0 + PI / 4.0
		var p := Vector3(cos(a), 0, sin(a)) * 20.0
		_add_block(p + Vector3(0, 0.6, 0), Vector3(1.0, 1.2, 1.0), a, Color(0.2, 0.2, 0.2))
		var fire := Visuals.sphere(0.45, Visuals.mat(Color(1, 0.5, 0.1), Color(1, 0.45, 0.05), 5.0), 8)
		fire.position = p + Vector3(0, 1.5, 0)
		add_child(fire)
		var light := OmniLight3D.new()
		light.light_color = Color(1.0, 0.55, 0.2)
		light.omni_range = 12.0
		light.light_energy = 2.0
		light.position = p + Vector3(0, 2.2, 0)
		add_child(light)
	# Spawn points around the edge
	for i in 10:
		var a := TAU * float(i) / 10.0
		spawn_points.append(Vector3(cos(a), 0, sin(a)) * (RADIUS - 3.5))


func _add_block(pos: Vector3, size: Vector3, yaw: float, color: Color) -> void:
	var body := StaticBody3D.new()
	body.collision_layer = 1
	add_child(body)
	body.position = pos
	body.rotation.y = -yaw + PI / 2.0
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	col.shape = shape
	body.add_child(col)
	body.add_child(Visuals.box(size, Visuals.mat(color, Color.BLACK, 0.0, 0.0, 0.9)))

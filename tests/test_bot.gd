extends TestCase
## A scripted bot plays the real arena for a while. This is not a
## substitute for a human playtest, but it proves the full loop works
## (waves, combat, kills, XP, loot pickup) and prints balance numbers.

const MAX_SECONDS := 75.0


func test_bot_plays_waves() -> void:
	GameState.new_game()
	var main: Node = load("res://scenes/main.tscn").instantiate()
	runner.add_child(main)
	var p: Player = main.get_node("Player")
	var kills := [0]
	var cb := func(_e: Node3D, _xp: int) -> void: kills[0] += 1
	Events.enemy_killed.connect(cb)
	var deaths := [0]
	var dcb := func() -> void: deaths[0] += 1
	Events.player_died.connect(dcb)
	var cleared := [0]
	var wcb := func(w: int) -> void: cleared[0] = maxi(cleared[0], w)
	Events.wave_cleared.connect(wcb)
	var t := 0.0
	var press_cd := 0.0
	var presses := 0
	var peak_rank := 0
	while t < MAX_SECONDS and deaths[0] == 0:
		await runner.get_tree().physics_frame
		var dt := runner.get_physics_process_delta_time() * Engine.time_scale
		t += dt
		press_cd -= dt
		peak_rank = maxi(peak_rank, GameState.style.rank())
		_drive(p, press_cd <= 0.0, presses)
		if press_cd <= 0.0:
			press_cd = 0.16
			presses += 1
	Events.enemy_killed.disconnect(cb)
	Events.player_died.disconnect(dcb)
	Events.wave_cleared.disconnect(wcb)
	print("    bot: %.0fs, waves cleared %d, kills %d, deaths %d, level %d, items %d, shards %d, peak style %s" % [
		t, cleared[0], kills[0], deaths[0], GameState.progression.level, GameState.inventory.items.size(),
		GameState.inventory.ember_shards, StyleMeter.RANKS[peak_rank]])
	check(kills[0] >= 6, "bot killed mobs (%d)" % kills[0])
	check(cleared[0] >= 1, "bot cleared at least wave 1 (%d)" % cleared[0])
	main.queue_free()
	await runner.get_tree().physics_frame
	Engine.time_scale = 1.0


func _drive(p: Player, can_press: bool, presses: int) -> void:
	if not p.is_alive():
		return
	var nearest: Enemy = null
	var nd := INF
	var threat := false
	for e in p.get_tree().get_nodes_in_group("enemies"):
		var en := e as Enemy
		var d := p.global_position.distance_to(en.global_position)
		if d < nd:
			nd = d
			nearest = en
		if en.state == Enemy.State.WINDUP and d < float(en.def["reach"]) + 1.5 and en.state_time > en._windup_time() * 0.6:
			threat = true
	if nearest == null:
		p.test_move = Vector2.ZERO
		return
	var to := nearest.global_position - p.global_position
	to.y = 0.0
	if threat and can_press and p.stamina > 25.0:
		var side := to.normalized().cross(Vector3.UP)
		p.test_move = Vector2(side.x, side.z)
		p.queue_input("dodge")
		return
	if nd > 2.4:
		var dir := to.normalized()
		p.test_move = Vector2(dir.x, dir.z)
	else:
		p.test_move = Vector2.ZERO
		if can_press:
			if p.skill_cooldown <= 0.0 and p.get_tree().get_nodes_in_group("enemies").size() >= 3:
				p.queue_input("skill")
			elif presses % 4 == 3:
				p.queue_input("heavy")
			else:
				p.queue_input("light")

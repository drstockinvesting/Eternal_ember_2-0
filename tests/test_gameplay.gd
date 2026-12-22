extends TestCase
## Integration tests with real nodes and physics. They run real time,
## so they take a few seconds.

var world: Node3D
var perfect_dodges := 0
var parries := 0


func _frames(n: int) -> void:
	for i in n:
		await runner.get_tree().physics_frame


func _make_world(with_arena: bool = false) -> Node3D:
	GameState.new_game()
	Engine.time_scale = 1.0
	world = Node3D.new()
	runner.add_child(world)
	if with_arena:
		var a := Arena.new()
		a.name = "Arena"
		a.auto_waves = false
		world.add_child(a)
	else:
		var floor_body := StaticBody3D.new()
		var col := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = Vector3(60, 1, 60)
		col.shape = shape
		col.position = Vector3(0, -0.5, 0)
		floor_body.add_child(col)
		world.add_child(floor_body)
	return world


func _player() -> Player:
	var p := Player.new()
	world.add_child(p)
	p.global_position = Vector3(0, 0.1, 0)
	return p


func _enemy(type_id: String, pos: Vector3) -> Enemy:
	var e := Enemy.new()
	e.setup(type_id, 1)
	world.add_child(e)
	e.global_position = pos
	e.attack_cd = 9999.0
	return e


func _cleanup() -> void:
	if world:
		world.queue_free()
		world = null
	await _frames(2)


func test_light_combo_damages_and_chains() -> void:
	_make_world()
	var p := _player()
	var e := _enemy("brute", Vector3(0, 0.1, -2.2))
	await _frames(45)  # let the brute finish spawning
	var seen := {}
	for press in 3:
		p.queue_input("light")
		for f in 14:
			await _frames(1)
			if p.current_move != "":
				seen[p.current_move] = true
	await _frames(30)
	check(e.hp < e.max_hp, "enemy took damage (%f/%f)" % [e.hp, e.max_hp])
	check(seen.has("light_1") and seen.has("light_2") and seen.has("light_3"), "combo chained L1>L2>L3, saw %s" % str(seen.keys()))
	await _cleanup()


func test_heavy_branch_from_light() -> void:
	_make_world()
	var p := _player()
	_enemy("brute", Vector3(0, 0.1, -2.2))
	await _frames(45)
	p.queue_input("light")
	await _frames(10)
	p.queue_input("heavy")
	var saw_rising := false
	for f in 40:
		await _frames(1)
		if p.current_move == "rising_slash":
			saw_rising = true
	check(saw_rising, "L then H gives Rising Slash")
	await _cleanup()


func test_dodge_iframes_and_perfect_dodge() -> void:
	_make_world()
	var p := _player()
	var e := _enemy("husk", Vector3(0, 0.1, -1.5))
	await _frames(5)
	perfect_dodges = 0
	var cb := func() -> void: perfect_dodges += 1
	Events.perfect_dodge.connect(cb)
	var hp_before := p.hp
	p.start_dodge()
	await _frames(4)
	var r := p.take_hit(30.0, e)
	eq(r, "dodged", "hit during i-frames is dodged")
	near(p.hp, hp_before, 0.001, "no damage while dodging")
	eq(perfect_dodges, 1, "perfect dodge fired once")
	Events.perfect_dodge.disconnect(cb)
	Engine.time_scale = 1.0
	await _frames(40)
	var r2 := p.take_hit(30.0, e)
	eq(r2, "hit", "hit after dodge ends lands")
	check(p.hp < hp_before, "took damage")
	await _cleanup()


func test_parry_staggers_and_enables_riposte() -> void:
	_make_world()
	var p := _player()
	var e := _enemy("husk", Vector3(0, 0.1, -1.6))
	await _frames(45)
	p.test_block = true
	await _frames(3)
	eq(p.state, Player.State.BLOCK, "blocking")
	var r := p.take_hit(20.0, e)
	eq(r, "parried", "early block parries")
	eq(e.state, Enemy.State.STAGGER, "attacker staggered")
	check(p.riposte_timer > 0.0, "riposte window open")
	p.test_block = false
	await _frames(2)
	p.queue_input("light")
	var saw := false
	for f in 20:
		await _frames(1)
		if p.current_move == "riposte":
			saw = true
	check(saw, "light after parry is a riposte")
	await _cleanup()


func test_late_block_reduces_damage_and_unblockable_ignores_it() -> void:
	_make_world()
	var p := _player()
	var e := _enemy("husk", Vector3(0, 0.1, -1.6))
	await _frames(5)
	p.test_block = true
	await _frames(25)
	var hp0 := p.hp
	var r := p.take_hit(50.0, e)
	eq(r, "blocked", "late block blocks")
	near(hp0 - p.hp, 50.0 * AttackData.BLOCK_DAMAGE_TAKEN, 0.01, "block takes 20%")
	var r2 := p.take_hit(10.0, e, true)
	eq(r2, "hit", "unblockable goes through guard")
	await _cleanup()


func test_kill_grants_xp_and_drops_loot() -> void:
	_make_world(true)
	var arena: Arena = world.get_node("Arena")
	var p := _player()
	arena.player = p
	var e := arena.spawn_enemy("husk", true, false, Vector3(0, 0.1, -3))
	await _frames(5)
	var xp0 := GameState.progression.xp + GameState.progression.level * 100000
	e.take_damage(99999.0, 0.0, false, p)
	await _frames(3)
	var xp1 := GameState.progression.xp + GameState.progression.level * 100000
	check(xp1 > xp0, "xp gained")
	var loot := runner.get_tree().get_nodes_in_group("loot")
	check(loot.size() >= 1, "elite dropped loot (%d)" % loot.size())
	var has_rare := false
	for l in loot:
		if l.item and l.item.rarity >= Rarity.Tier.RARE:
			has_rare = true
	check(has_rare, "elite drop is rare or better")
	# Walk onto it (after the drop's scatter tween finishes)
	await _frames(30)
	for l in loot:
		l.global_position = p.global_position
	await _frames(45)
	check(GameState.inventory.items.size() >= 1, "picked up the drop")
	await _cleanup()


func test_death_leaves_remnant_and_restart() -> void:
	_make_world(true)
	var arena: Arena = world.get_node("Arena")
	var p := _player()
	arena.player = p
	await _frames(3)
	GameState.inventory.ember_shards = 30
	p.take_hit(99999.0, null)
	await _frames(2)
	check(not p.is_alive(), "player died")
	eq(GameState.remnant_shards, 30, "shards moved to remnant")
	eq(GameState.inventory.ember_shards, 0, "shards gone from bag")
	check(arena.remnant_node != null, "remnant exists")
	arena.restart_run()
	await _frames(2)
	check(p.is_alive(), "respawned")
	near(p.hp, p.max_hp(), 0.01, "full hp after respawn")
	arena.remnant_node.global_position = p.global_position
	await _frames(45)
	eq(GameState.inventory.ember_shards, 30, "remnant reclaimed")
	await _cleanup()


func test_waves_spawn_mobs() -> void:
	_make_world(true)
	var arena: Arena = world.get_node("Arena")
	var p := _player()
	arena.player = p
	arena.start_wave(4)
	await _frames(240)
	var n := runner.get_tree().get_nodes_in_group("enemies").size()
	check(n >= 5, "wave 4 spawned mobs (%d alive)" % n)
	await _cleanup()


func test_main_scene_runs() -> void:
	GameState.new_game()
	var main: Node = load("res://scenes/main.tscn").instantiate()
	runner.add_child(main)
	await _frames(300)
	check(GameState.current_wave >= 1, "first wave started")
	check(main.get_node_or_null("Player") != null, "player exists")
	main.queue_free()
	await _frames(2)

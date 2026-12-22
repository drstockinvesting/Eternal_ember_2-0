extends TestCase


func test_arc_check() -> void:
	var o := Vector3.ZERO
	var f := Vector3(0, 0, -1)
	check(CombatMath.in_arc(o, f, Vector3(0, 0, -2), 3.0, 90.0), "straight ahead hits")
	check(not CombatMath.in_arc(o, f, Vector3(0, 0, 2), 3.0, 90.0), "behind misses")
	check(not CombatMath.in_arc(o, f, Vector3(0, 0, -5), 3.0, 90.0), "out of range misses")
	check(CombatMath.in_arc(o, f, Vector3(0, 0, 2), 3.0, 360.0), "360 hits behind")
	check(CombatMath.in_arc(o, f, Vector3(1.5, 0, -1.5), 3.0, 100.0), "45 degrees inside 100 arc")
	check(not CombatMath.in_arc(o, f, Vector3(2.0, 0, -0.5), 3.0, 100.0), "76 degrees outside 100 arc")


func test_crit_and_mitigation() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1
	var stats := {"damage": 10.0, "damage_mult": 1.0, "crit_chance": 0.0, "crit_mult": 2.0}
	var normal := CombatMath.roll_hit(stats, 1.0, rng)
	check(not normal["crit"], "no crit at 0%")
	var forced := CombatMath.roll_hit(stats, 1.0, rng, true)
	check(forced["crit"] and float(forced["amount"]) > 17.0, "forced crit doubles")
	near(CombatMath.mitigate(100.0, 0.25), 75.0, 0.001, "mitigation")


func test_combo_tree() -> void:
	eq(AttackData.next_move("", "light"), "light_1", "idle light")
	eq(AttackData.next_move("", "heavy"), "heavy_1", "idle heavy")
	eq(AttackData.next_move("light_1", "light"), "light_2", "L > L")
	eq(AttackData.next_move("light_2", "light"), "light_3", "L > L > L")
	eq(AttackData.next_move("light_3", "light"), "", "chain ends")
	eq(AttackData.next_move("light_3", "heavy"), "cyclone", "LLL > H = cyclone")
	eq(AttackData.next_move("light_1", "heavy"), "rising_slash", "L > H = rising slash")
	eq(AttackData.next_move("heavy_1", "heavy"), "heavy_2", "H > H")
	for id in AttackData.MOVES:
		var m: Dictionary = AttackData.MOVES[id]
		for k in ["next_light", "next_heavy"]:
			var n := str(m.get(k, ""))
			check(n == "" or AttackData.MOVES.has(n), "%s.%s points to a real move" % [id, k])


func test_wave_scaling() -> void:
	near(CombatMath.wave_hp_mult(1), 1.0, 0.0001, "wave 1 is base")
	check(CombatMath.wave_hp_mult(10) > CombatMath.wave_hp_mult(5), "hp grows by wave")
	check(EnemyArchetypes.is_boss_wave(5) and not EnemyArchetypes.is_boss_wave(4), "boss every 5")
	var rng := RandomNumberGenerator.new()
	rng.seed = 2
	for i in 200:
		eq(EnemyArchetypes.pick_type(1, rng), "husk", "wave 1 is husks only")

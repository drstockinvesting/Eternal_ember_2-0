extends TestCase


func test_xp_curve_increases() -> void:
	check(Progression.xp_to_next(2) > Progression.xp_to_next(1), "curve grows")
	eq(Progression.xp_to_next(1), 100, "level 1 needs 100")


func test_level_up_grants_points() -> void:
	var p := Progression.new()
	var gained := p.add_xp(100)
	eq(gained, 1, "one level")
	eq(p.level, 2, "now level 2")
	eq(p.unspent_points, Progression.POINTS_PER_LEVEL, "points granted")
	var big := p.add_xp(5000)
	check(big > 1, "multiple levels from big XP")


func test_spend_points() -> void:
	var p := Progression.new()
	check(not p.spend_point("strength"), "no points at start")
	p.add_xp(100)
	check(p.spend_point("strength"), "spend works")
	eq(p.attributes["strength"], 6, "strength raised")
	check(not p.spend_point("luck"), "unknown attribute rejected")


func test_stats_from_attributes_and_gear() -> void:
	var base := Stats.compute({"strength": 5, "dexterity": 5, "vitality": 5}, {}, {}, 1)
	var strong := Stats.compute({"strength": 25, "dexterity": 5, "vitality": 5}, {}, {}, 1)
	check(float(strong["damage_mult"]) > float(base["damage_mult"]), "strength raises damage")
	var tanky := Stats.compute({"strength": 5, "dexterity": 5, "vitality": 5}, {"armor": 200.0, "max_hp": 50.0}, {}, 1)
	check(float(tanky["damage_reduction"]) > 0.5 and float(tanky["damage_reduction"]) <= 0.75, "armor gives capped reduction")
	near(float(tanky["max_hp"]) - float(base["max_hp"]), 50.0, 0.01, "gear hp adds")
	var capped := Stats.compute({"strength": 5, "dexterity": 500, "vitality": 5}, {}, {}, 1)
	check(float(capped["crit_chance"]) <= 0.75, "crit capped")

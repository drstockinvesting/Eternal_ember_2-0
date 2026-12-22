extends TestCase


func test_variety_beats_repetition() -> void:
	var varied := StyleMeter.new()
	var spam := StyleMeter.new()
	var moves := ["light_1", "light_2", "light_3", "cyclone"]
	for i in 8:
		varied.register_hit(moves[i % moves.size()], 20.0)
		spam.register_hit("light_1", 20.0)
	check(varied.points > spam.points * 1.5, "varied %f vs spam %f" % [varied.points, spam.points])


func test_rank_drops_on_damage_and_decays() -> void:
	var s := StyleMeter.new()
	s.register_event(500.0)
	check(s.rank() >= 4, "S rank at 500")
	s.take_damage()
	check(s.rank() < 4, "hit drops rank")
	var before := s.points
	s.tick(1.0)
	check(s.points < before, "decays over time")
	check(s.xp_multiplier() >= 1.0, "xp mult at least 1")

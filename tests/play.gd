extends Node
## Play any floor by hand, with a hero geared as if they had fought their way there. Never touches the real save.
## godot res://tests/play.tscn -- <floor or look> [ruined] [fire|poison|lightning|shadow|frost|blood|hands|water] [set] [pieces]
## Looks: crypt cinder ossuary vault library abyss roots court heart. "ruined" after one goes to its second visit.
## Naming a hazard fills every hazard room of the floor (11 and deeper) with it.
## Naming a set (vanguard, storm, cinder, warlord, grave, glass, sky, dusk) dresses the hero in it, all 5 pieces unless told otherwise.


func _ready() -> void:
	Game.save_enabled = false
	var a := OS.get_cmdline_user_args()
	var n := 5
	if a.size() > 0: n = maxi(1, int(a[0]) if a[0].is_valid_int() else Looks.first_floor(a[0], "ruined" in a))
	var set_id := ""
	var pieces := 5
	for w in a.slice(1):
		if Hazards.EFFECTS.has(w): Hazards.only = w
		elif Loot.SETS.has(w): set_id = w
		elif w.is_valid_int(): pieces = clampi(int(w), 1, 5)
		elif w != "ruined": push_warning("Unknown word: %s" % w)
	var mine: Dictionary = Game.profile.settings
	Game.profile = Game.new_profile()
	Game.profile.settings = mine
	Game.profile.tutorial = 99
	Game.recompute()
	Arrive.at(n)
	if set_id != "": Arrive.dress(set_id, pieces, n)
	add_child(load("res://scenes/main.tscn").instantiate())
	_start.call_deferred(n)


func _start(n: int) -> void:
	Game.main.start_game()
	Game.main.go(n)

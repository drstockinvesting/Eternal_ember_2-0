extends Node
## Play any floor by hand, with a hero geared as if they had fought their way there. Never touches the real save.
## godot res://tests/play.tscn -- <floor or look> [ruined] [fire|poison|lightning|shadow|frost|blood|hands|water] [set] [pieces]
## godot res://tests/play.tscn -- <boss> [ruined] ...      straight to that boss: butcher knight witch abbess drowned archivist shades thorn king shatterer
## godot res://tests/play.tscn -- story [village|mountain|cave|hunt|prince]      the opening, from that chapter on
## Looks: crypt cinder ossuary vault library abyss roots court storm heart. "ruined" after one goes to its upper half.
## godot res://tests/play.tscn -- <refuge>      quench warm dock candle chapel garden servants balcony keeper
## Naming a hazard fills every hazard room of the floor (11 and deeper) with it.
## Naming a set (vanguard, storm, cinder, warlord, grave, glass, sky, dusk) dresses the hero in it, all 5 pieces unless told otherwise.


func _ready() -> void:
	Game.save_enabled = false
	var a := OS.get_cmdline_user_args()
	if "story" in a:
		var settings: Dictionary = Game.profile.settings
		Game.profile = Game.new_profile()
		Game.profile.settings = settings
		Game.recompute()
		add_child(load("res://scenes/main.tscn").instantiate())
		var from: Array = Story.CHAPTERS.filter(func(c: String) -> bool: return c in a)
		Game.main.tell.call_deferred(from[0] if from else Story.CHAPTERS[0])
		return
	var n := 5
	var to_boss := a.size() > 0 and Bosses.first_floor(a[0]) > 0
	if to_boss: n = Bosses.first_floor(a[0], "ruined" in a)
	elif a.size() > 0 and Refuge.PLANS.has(a[0]): n = Refuges.ALL.keys().filter(func(f: int) -> bool: return Refuges.ALL[f].id == a[0])[0]
	elif a.size() > 0: n = maxi(1, int(a[0]) if a[0].is_valid_int() else Looks.first_floor(a[0], "ruined" in a))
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
	_start.call_deferred(n, to_boss)


func _start(n: int, to_boss: bool) -> void:
	Game.main.start_game()
	await Game.main.go(n)
	if not to_boss: return
	var d: Dungeon = Game.main.world               # on the threshold of the boss's room
	var r := d.rooms[d.layout.exit]
	var from: Vector3 = d.center(d.rooms[r.links[0]])
	var way := (from - d.center(r)).normalized()
	Game.player.teleport(d.center(r) + way * 21.0, atan2(-way.x, -way.z))
	Game.camera.snap(Game.player.global_position, atan2(way.x, way.z))

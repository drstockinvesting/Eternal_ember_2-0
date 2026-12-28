extends Node
## Play any floor by hand, with a hero geared as if they had fought their way there. Never touches the real save.
## godot res://tests/play.tscn -- <floor> [fire|poison|lightning|shadow|frost|blood|hands|water]
## Naming a hazard fills every hazard room of the floor (11 and deeper) with it.


func _ready() -> void:
	Game.save_enabled = false
	var a := OS.get_cmdline_user_args()
	var n := maxi(1, int(a[0])) if a.size() > 0 else 5
	if a.size() > 1 and Hazards.EFFECTS.has(a[1]): Hazards.only = a[1]
	var mine: Dictionary = Game.profile.settings
	Game.profile = Game.new_profile()
	Game.profile.settings = mine
	Game.profile.tutorial = 99
	Game.recompute()
	Arrive.at(n)
	add_child(load("res://scenes/main.tscn").instantiate())
	_start.call_deferred(n)


func _start(n: int) -> void:
	Game.main.start_game()
	Game.main.go(n)

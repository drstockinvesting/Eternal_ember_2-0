extends Node
## Quick difficulty table, no fighting: how a hero who arrives normally measures up to each floor.
## godot --headless res://tests/curve.tscn -- [seed]      (heroes differ by luck: run several seeds side by side)
const FLOORS: Array[int] = [1, 5, 8, 10, 12, 15, 20, 30, 40, 50, 60, 70, 80, 90, 100]


func _ready() -> void:
	Game.save_enabled = false
	var a := OS.get_cmdline_user_args()
	var sd := int(a[0]) if a.size() > 0 else 1
	seed(sd)
	Game.rng.seed = sd
	Game.profile = Game.new_profile()
	Game.recompute()
	print("floor hero | swings to kill Hollow, Guard, boss | blows to fall Hollow, boss | % health back per swing")
	var at := 1
	for n in FLOORS:
		Arrive.at(n, at)
		at = n
		var st: Dictionary = Game.stats
		# Weapons differ in damage per swing but not much over time, so count in longsword swings.
		var hit: float = st.damage * (11.0 / Loot.WEAPONS[Game.weapon_class()].dmg) * (1.0 + st.crit * st.crit_dmg) * (1.0 + st.fire)
		var hp := Foes.hp_scale(n) / hit
		var blow: float = Foes.dmg_scale(n) * Game.armor_mult(n) / st.hp
		print("%5d %4d | %6.1f %6.1f %7.0f | %5.1f %5.1f | %5.1f" % [n, Game.profile.level, 39.0 * hp, 96.0 * hp, 4340.0 * hp, 1.0 / (18.0 * blow * Foes.mercy(n)), 1.0 / (34.0 * blow), hit * st.lifesteal / st.hp * 100.0])
	get_tree().quit()

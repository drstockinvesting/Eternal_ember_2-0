class_name AttackData
extends RefCounted
## The player's move list. Timings are in seconds at attack_speed 1.0.
## next_light / next_heavy define the combo tree.
##
## Light chain:  L1 > L2 > L3
## Heavy chain:  H1 > H2 (ground slam)
## Branches:     L1/L2 + H = Rising Slash, L3 + H = Cyclone (360 spin)
## Specials:     light out of a dodge = Dash Strike, light after a parry = Riposte,
##               skill button = Ember Nova (AoE, cooldown)

const MOVES := {
	"light_1": {
		"label": "Slash", "damage": 1.0, "windup": 0.08, "active": 0.10, "recovery": 0.22,
		"reach": 2.6, "arc": 110.0, "poise": 10.0, "stamina": 6.0, "lunge": 4.0, "style": 10.0,
		"next_light": "light_2", "next_heavy": "rising_slash", "swing": "right",
	},
	"light_2": {
		"label": "Backslash", "damage": 1.1, "windup": 0.07, "active": 0.10, "recovery": 0.22,
		"reach": 2.6, "arc": 120.0, "poise": 10.0, "stamina": 6.0, "lunge": 4.0, "style": 12.0,
		"next_light": "light_3", "next_heavy": "rising_slash", "swing": "left",
	},
	"light_3": {
		"label": "Thrust", "damage": 1.5, "windup": 0.12, "active": 0.12, "recovery": 0.35,
		"reach": 3.2, "arc": 70.0, "poise": 20.0, "stamina": 9.0, "lunge": 7.0, "style": 18.0,
		"next_light": "", "next_heavy": "cyclone", "swing": "thrust",
	},
	"heavy_1": {
		"label": "Cleave", "damage": 2.2, "windup": 0.30, "active": 0.12, "recovery": 0.40,
		"reach": 3.0, "arc": 150.0, "poise": 35.0, "stamina": 18.0, "lunge": 3.0, "style": 20.0,
		"next_light": "", "next_heavy": "heavy_2", "swing": "overhead", "shake": 0.25,
	},
	"heavy_2": {
		"label": "Ground Slam", "damage": 3.0, "windup": 0.40, "active": 0.14, "recovery": 0.55,
		"reach": 3.4, "arc": 220.0, "poise": 55.0, "stamina": 24.0, "lunge": 2.0, "style": 30.0,
		"next_light": "", "next_heavy": "", "swing": "overhead", "shake": 0.5,
	},
	"rising_slash": {
		"label": "Rising Slash", "damage": 2.0, "windup": 0.16, "active": 0.12, "recovery": 0.38,
		"reach": 2.8, "arc": 130.0, "poise": 45.0, "stamina": 14.0, "lunge": 3.0, "style": 28.0,
		"next_light": "light_3", "next_heavy": "", "swing": "rising", "shake": 0.2,
	},
	"cyclone": {
		"label": "Cyclone", "damage": 2.4, "windup": 0.18, "active": 0.25, "recovery": 0.45,
		"reach": 3.4, "arc": 360.0, "poise": 30.0, "stamina": 20.0, "lunge": 0.0, "style": 40.0,
		"next_light": "", "next_heavy": "", "swing": "spin", "shake": 0.3,
	},
	"dash_strike": {
		"label": "Dash Strike", "damage": 1.4, "windup": 0.05, "active": 0.12, "recovery": 0.28,
		"reach": 2.8, "arc": 100.0, "poise": 20.0, "stamina": 8.0, "lunge": 11.0, "style": 22.0,
		"next_light": "light_2", "next_heavy": "rising_slash", "swing": "thrust",
	},
	"riposte": {
		"label": "Riposte", "damage": 3.5, "windup": 0.06, "active": 0.10, "recovery": 0.35,
		"reach": 3.0, "arc": 120.0, "poise": 100.0, "stamina": 0.0, "lunge": 6.0, "style": 50.0,
		"next_light": "light_2", "next_heavy": "heavy_2", "swing": "thrust", "force_crit": true, "shake": 0.4,
	},
	"ember_nova": {
		"label": "Ember Nova", "damage": 3.2, "windup": 0.25, "active": 0.12, "recovery": 0.40,
		"reach": 5.0, "arc": 360.0, "poise": 60.0, "stamina": 25.0, "lunge": 0.0, "style": 35.0,
		"next_light": "", "next_heavy": "", "swing": "spin", "shake": 0.6, "cooldown": 6.0,
	},
}

const DODGE_DURATION := 0.42
const DODGE_IFRAME_START := 0.03
const DODGE_IFRAME_END := 0.30
const DODGE_SPEED := 13.0
const DODGE_STAMINA := 22.0
## Window after a dodge ends in which a light attack becomes a Dash Strike.
const DASH_ATTACK_WINDOW := 0.25
## Block pressed this recently counts as a parry.
const PARRY_WINDOW := 0.18
const RIPOSTE_WINDOW := 1.4
const BLOCK_DAMAGE_TAKEN := 0.2
const BLOCK_STAMINA_PER_DAMAGE := 1.4
const INPUT_BUFFER := 0.35


static func get_move(id: String) -> Dictionary:
	return MOVES.get(id, {})


## Resolves which move a press leads to, given the current move (or "" when idle).
static func next_move(current: String, press: String) -> String:
	if current == "":
		return "light_1" if press == "light" else "heavy_1"
	var m: Dictionary = MOVES.get(current, {})
	return str(m.get("next_" + press, ""))

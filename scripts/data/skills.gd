class_name Skills
extends RefCounted
## Active skills (two equipped at a time) and passives. Every level grants one point, and Ysolde teaches a skill for each.
## From there on skills get better by being used (Game.train): an active one with every cast, by its cooldown in seconds, so slow ones
## are not left behind; passives, which are at work all the time, by a little for every foe slain.

const ACTIVE := {
	"wave": {"name": "Ember Wave", "cd": 5.0, "dmg": 2.2, "icon": "W", "desc": "Hurl a crescent of fire that pierces everything in its path."},
	"nova": {"name": "Cinder Nova", "cd": 8.0, "dmg": 2.8, "icon": "N", "desc": "Detonate the air around you, burning and hurling foes away."},
	"hook": {"name": "Chain Hook", "cd": 4.0, "dmg": 0.8, "icon": "H", "desc": "Rip up to 3 foes to your feet, staggered. Pulls you to heavy enemies."},
	"storm": {"name": "Blade Storm", "cd": 10.0, "dmg": 0.75, "icon": "S", "desc": "Become a whirlwind for 2s. You can move, and cannot be staggered."},
	"meteor": {"name": "Falling Star", "cd": 14.0, "dmg": 6.0, "icon": "M", "desc": "Call a meteor on your target after a short delay. Huge poise damage."},
	"blink": {"name": "Ash Step", "cd": 6.0, "dmg": 1.8, "icon": "A", "desc": "Vanish and reappear behind your target with a guaranteed critical cut."},
}
const PASSIVE := {
	"edge": {"name": "Honed Edge", "desc": "+4% damage per rank.", "stat": {"dmg_pct": 0.04}},
	"vigor": {"name": "Deep Coals", "desc": "+5% health per rank.", "stat": {"hp_pct": 0.05}},
	"keen": {"name": "Keen Eye", "desc": "+2% crit chance, +6% crit damage per rank.", "stat": {"crit": 0.02, "crit_dmg": 0.06}},
	"flow": {"name": "Unbroken Flow", "desc": "+3% attack speed per rank.", "stat": {"haste": 0.03}},
	"kindle": {"name": "Kindling", "desc": "+8% Ember gain, +6% fire damage per rank.", "stat": {"gauge": 0.08, "fire": 0.06}},
	"wind": {"name": "Second Wind", "desc": "+8 stamina per rank.", "stat": {"stamina": 8.0}},
	"focus": {"name": "Battle Focus", "desc": "-4% cooldowns, +5% skill damage per rank.", "stat": {"cdr": 0.04, "skill_dmg": 0.05}},
	"fortune": {"name": "Scavenger", "desc": "+10% magic find per rank.", "stat": {"magic_find": 0.1}},
}
const MAX_RANK := 5
const NEED: Array[float] = [150.0, 350.0, 700.0, 1200.0]       ## experience from rank 1 to 2, 2 to 3, and so on
const KILL_XP := 0.5


static func need(rank: int) -> float: return NEED[clampi(rank, 1, NEED.size()) - 1]


static func rank_mult(rank: int) -> float:
	return 1.0 + 0.22 * (rank - 1)

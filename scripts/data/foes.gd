class_name Foes
extends RefCounted
## Enemy archetypes and elite modifiers. Bosses are in bosses.gd.
## Attack: wind = telegraph seconds until the blow lands (always readable, regardless of clip length).
## red = cannot be guarded, must be dodged.

const _A := {"kind": "melee", "from": 0.0, "hit": [0.4], "wind": 0.6, "max": 2.4, "min": 0.0, "reach": 2.5, "arc": 110.0, "dmg": 1.0, "lunge": 1.5,
	"cd": 1.4, "red": false, "end": 0.45, "n": 1, "w": 1.0, "phase": 0,
	"until": 99, "next": "", "chained": false, "every": 0.0, "at": "self", "len": 18.0, "width": 2.2, "spread": 0.0, "pull": 0.0, "blink": false, "spikes": "boss_glass_spikes"}      # these are for bosses, see bosses.gd

const MOBS := {
	"minion": {"name": "Hollow", "model": "Skeleton_Minion", "hp": 30.0, "dmg": 9.0, "speed": 4.6, "poise": 8.0, "embers": 6, "weapon": "Skeleton_Blade", "scale": 0.92,
		"attacks": [
			{"id": "slash", "anim": "1H_Melee_Attack_Slice_Diagonal", "hit": [0.42], "wind": 0.62},
			{"id": "chop", "anim": "1H_Melee_Attack_Chop", "from": 0.1, "hit": [0.58], "wind": 0.75, "dmg": 1.3}]},
	"warrior": {"name": "Barrow Guard", "model": "Skeleton_Warrior", "hp": 74.0, "dmg": 15.0, "speed": 3.6, "poise": 42.0, "embers": 14, "weapon": "Skeleton_Axe", "shield": "Skeleton_Shield_Large_A", "scale": 1.08,
		"attacks": [
			{"id": "cleave", "anim": "2H_Melee_Attack_Slice", "hit": [0.38], "wind": 0.75, "arc": 170.0, "reach": 2.9},
			{"id": "bash", "anim": "Block_Attack", "hit": [0.42], "wind": 0.55, "dmg": 0.8, "lunge": 3.5, "max": 4.0},
			{"id": "overhead", "anim": "2H_Melee_Attack_Chop", "from": 0.2, "hit": [0.82], "wind": 1.05, "dmg": 1.7, "red": true, "reach": 3.0, "arc": 80.0}]},
	"rogue": {"name": "Gravestalker", "model": "Skeleton_Rogue", "hp": 40.0, "dmg": 11.0, "speed": 6.2, "poise": 14.0, "embers": 11, "weapon": "dagger", "weapon_l": "dagger", "scale": 0.96,
		"attacks": [
			{"id": "flurry", "anim": "Dualwield_Melee_Attack_Slice", "from": 0.2, "hit": [0.58, 0.75], "wind": 0.55, "dmg": 0.65},
			{"id": "pounce", "anim": "1H_Melee_Attack_Jump_Chop", "from": 0.1, "hit": [0.72], "wind": 0.7, "dmg": 1.3, "lunge": 6.0, "max": 7.0, "min": 3.5}]},
	"archer": {"name": "Bone Arbalist", "model": "Skeleton_Rogue", "hp": 32.0, "dmg": 11.0, "speed": 3.8, "poise": 10.0, "embers": 10, "weapon": "Skeleton_Crossbow", "scale": 0.94, "ranged": 11.0,
		"attacks": [
			{"id": "shot", "kind": "shot", "anim": "2H_Ranged_Shoot", "from": 0.0, "hit": [0.2], "wind": 0.9, "max": 18.0, "cd": 2.8}]},
	"mage": {"name": "Cinder Acolyte", "model": "Skeleton_Mage", "hp": 38.0, "dmg": 13.0, "speed": 3.4, "poise": 12.0, "embers": 13, "weapon": "Skeleton_Staff", "scale": 1.0, "ranged": 12.0,
		"attacks": [
			{"id": "bolts", "kind": "volley", "anim": "Spellcast_Shoot", "hit": [0.3], "wind": 0.85, "max": 18.0, "n": 3, "cd": 3.2, "dmg": 0.8},
			{"id": "eruption", "kind": "zone", "anim": "Spellcast_Raise", "hit": [0.5], "wind": 0.8, "max": 18.0, "cd": 4.5, "red": true, "dmg": 1.3}]},
}

const ELITE := {
	"frenzied": {"name": "Frenzied", "color": Color(1.0, 0.25, 0.2), "desc": "attacks and moves faster"},
	"molten": {"name": "Molten", "color": Color(1.0, 0.55, 0.1), "desc": "erupts on death"},
	"warded": {"name": "Warded", "color": Color(0.35, 0.7, 1.0), "desc": "extra poise, resists damage"},
	"vampiric": {"name": "Vampiric", "color": Color(0.8, 0.15, 0.55), "desc": "heals when it hits"},
	"blinking": {"name": "Blinking", "color": Color(0.65, 0.4, 1.0), "desc": "teleports"},
}


static func attack(src: Dictionary) -> Dictionary:
	var a := _A.duplicate()
	a.merge(src, true)
	return a


## Foes toughen quickly over the opening floors, ease into the middle ones, then grow only as fast as good gear does,
## so floor 100 can be fought. Tune the last two numbers with tests/curve.tscn (quick table) and tests/sim.tscn (a bot plays).
const STEEP_TO := 10
const EASE_TO := 30


static func curve(level: int, early: float, mid: float, late: float) -> float:
	return pow(early, mini(level, STEEP_TO) - 1) * pow(mid, clampi(level, STEEP_TO, EASE_TO) - STEEP_TO) * pow(late, maxi(level - EASE_TO, 0))


static func hp_scale(level: int) -> float:
	return curve(level, 1.23, 1.165, 1.137)


static func dmg_scale(level: int) -> float:
	return curve(level, 1.19, 1.087, 1.116)


## The tower's first floors go easy on a hero: whatever is not a boss hits only half as hard down to here.
const GENTLE_TO := 10
const GENTLE := 0.5


static func mercy(level: int) -> float: return GENTLE if level <= GENTLE_TO else 1.0


## Armour a hero is measured against on this floor.
static func armor_scale(level: int) -> float:
	return curve(level, 1.16, 1.11, 1.11)


## Stagger resistance: the hero's poise damage never grows, so this must stay nearly flat.
static func poise_scale(level: int) -> float:
	return 1.0 + mini(level, STEEP_TO) * 0.03 + maxi(level - STEEP_TO, 0) * 0.003


## How many foes may attack at once.
static func attackers(level: int, ranged: bool) -> int:
	return mini(2 + int(level / 6.0), 4) if ranged else mini(3 + int(level / 4.0), 6)


static func pick_mob(level: int, rng: RandomNumberGenerator) -> String:
	level = mini(level, 20)       # past this the mix stays put, or Hollows would all but vanish
	var w := {"minion": 10.0, "warrior": 1.2 + level * 0.35, "rogue": 1.4 + level * 0.4, "archer": 1.6 + level * 0.15, "mage": 0.0 if level < 2 else 1.4 + level * 0.2}
	var total := 0.0
	for k: String in w: total += w[k]
	var r := rng.randf() * total
	for k: String in w:
		r -= w[k]
		if r < 0.0: return k
	return "minion"

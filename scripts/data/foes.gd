class_name Foes
extends RefCounted
## Enemy archetypes, bosses, elite modifiers.
## Attack: wind = telegraph seconds until the blow lands (always readable, regardless of clip length).
## red = cannot be guarded, must be dodged.

const _A := {"kind": "melee", "from": 0.0, "hit": [0.4], "wind": 0.6, "max": 2.4, "min": 0.0, "reach": 2.5, "arc": 110.0, "dmg": 1.0, "lunge": 1.5,
	"cd": 1.4, "red": false, "end": 0.45, "n": 1, "w": 1.0, "phase": 0}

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

const BOSSES := {
	"butcher": {"name": "Hrodgar, the Pit Butcher", "model": "Barbarian", "hp": 620.0, "dmg": 20.0, "speed": 4.6, "poise": 220.0, "embers": 220, "weapon": "axe_2handed", "scale": 1.75, "tint": Color(1.0, 0.45, 0.35),
		"attacks": [
			{"id": "sweep", "anim": "2H_Melee_Attack_Slice", "hit": [0.38], "wind": 0.8, "arc": 220.0, "reach": 4.6, "max": 4.6, "lunge": 2.5, "cd": 1.3},
			{"id": "crush", "kind": "slam", "anim": "2H_Melee_Attack_Chop", "from": 0.1, "hit": [0.82], "wind": 1.05, "reach": 5.0, "max": 6.0, "red": true, "dmg": 1.5, "lunge": 2.5, "cd": 1.7},
			{"id": "whirl", "anim": "2H_Melee_Attack_Spin", "from": 0.2, "hit": [0.72, 1.15, 1.6], "wind": 0.9, "arc": 360.0, "reach": 4.6, "max": 7.0, "lunge": 6.0, "dmg": 0.8, "cd": 2.0},
			{"id": "leap", "kind": "leap", "anim": "1H_Melee_Attack_Jump_Chop", "hit": [0.72], "wind": 1.0, "reach": 4.8, "min": 6.0, "max": 20.0, "red": true, "dmg": 1.4, "cd": 1.6},
			{"id": "quake", "kind": "rings", "anim": "2H_Melee_Attack_Chop", "from": 0.1, "hit": [0.82], "wind": 1.2, "max": 20.0, "n": 3, "red": true, "cd": 2.4, "phase": 1}]},
	"knight": {"name": "Sir Malgrave, Oathless", "model": "Knight", "hp": 700.0, "dmg": 21.0, "speed": 5.4, "poise": 260.0, "embers": 320, "weapon": "sword_2handed", "scale": 1.6, "tint": Color(0.5, 0.55, 0.85),
		"attacks": [
			{"id": "combo", "anim": "2H_Melee_Attack_Slice", "hit": [0.38], "wind": 0.6, "arc": 180.0, "reach": 4.4, "max": 4.6, "lunge": 3.0, "cd": 0.35},
			{"id": "chop", "anim": "2H_Melee_Attack_Chop", "from": 0.25, "hit": [0.82], "wind": 0.7, "arc": 90.0, "reach": 4.6, "max": 4.8, "lunge": 3.0, "dmg": 1.3, "cd": 1.3},
			{"id": "thrust", "anim": "2H_Melee_Attack_Stab", "hit": [0.38], "wind": 0.85, "arc": 60.0, "reach": 5.0, "min": 4.5, "max": 13.0, "lunge": 11.0, "red": true, "dmg": 1.4, "cd": 1.4},
			{"id": "blades", "kind": "volley", "anim": "2H_Melee_Attack_Slice", "hit": [0.38], "wind": 0.75, "min": 5.0, "max": 20.0, "n": 5, "dmg": 0.7, "cd": 1.6},
			{"id": "judgement", "kind": "zones", "anim": "Spellcast_Raise", "hit": [0.5], "wind": 0.9, "max": 20.0, "n": 7, "red": true, "dmg": 1.2, "cd": 2.2, "phase": 1}]},
	"witch": {"name": "Veyra, the Cinder Witch", "model": "Mage", "hp": 560.0, "dmg": 20.0, "speed": 4.4, "poise": 180.0, "embers": 420, "weapon": "staff", "scale": 1.55, "tint": Color(0.85, 0.4, 0.9), "ranged": 9.0,
		"attacks": [
			{"id": "volley", "kind": "volley", "anim": "Spellcast_Shoot", "hit": [0.3], "wind": 0.7, "max": 20.0, "n": 7, "dmg": 0.7, "cd": 1.4},
			{"id": "eruptions", "kind": "zones", "anim": "Spellcast_Raise", "hit": [0.5], "wind": 0.85, "max": 22.0, "n": 6, "red": true, "cd": 2.0},
			{"id": "nova", "kind": "slam", "anim": "2H_Melee_Attack_Spin", "hit": [0.72], "wind": 0.9, "max": 5.0, "reach": 5.5, "red": true, "dmg": 1.2, "lunge": 0.0, "cd": 1.4, "w": 2.5},
			{"id": "summon", "kind": "summon", "anim": "Spellcast_Summon", "hit": [1.4], "wind": 1.3, "max": 30.0, "n": 3, "cd": 3.0, "w": 0.6},
			{"id": "spiral", "kind": "rings", "anim": "Spellcast_Raise", "hit": [0.5], "wind": 1.0, "max": 30.0, "n": 4, "red": true, "cd": 2.2, "phase": 1}]},
}

const ELITE := {
	"frenzied": {"name": "Frenzied", "color": Color(1.0, 0.25, 0.2), "desc": "attacks and moves faster"},
	"molten": {"name": "Molten", "color": Color(1.0, 0.55, 0.1), "desc": "erupts on death"},
	"warded": {"name": "Warded", "color": Color(0.35, 0.7, 1.0), "desc": "extra poise, resists damage"},
	"vampiric": {"name": "Vampiric", "color": Color(0.8, 0.15, 0.55), "desc": "heals when it hits"},
	"blinking": {"name": "Blinking", "color": Color(0.65, 0.4, 1.0), "desc": "teleports"},
}

const THEMES: Array[Dictionary] = [
	{"name": "The Hollow Crypt", "wall": "ashlar", "moss": Color(0.2, 0.215, 0.15, 0.6), "wet": 0.5, "fog": Color(0.012, 0.017, 0.032), "ambient": Color(0.46, 0.47, 0.54), "sun": Color(0.72, 0.79, 0.95), "torch": Color(1.0, 0.58, 0.22), "banner": "banner_blue", "tint": Color(0.96, 0.96, 1.0)},
	{"name": "The Cinder Halls", "wall": "brick", "moss": Color(0.12, 0.1, 0.095, 0.8), "wet": 0.0, "fog": Color(0.045, 0.014, 0.006), "ambient": Color(0.55, 0.47, 0.44), "sun": Color(1.0, 0.82, 0.7), "torch": Color(1.0, 0.42, 0.12), "banner": "banner_red", "tint": Color(1.0, 0.92, 0.87)},
	{"name": "The Drowned Vault", "wall": "rock", "moss": Color(0.17, 0.225, 0.16, 0.85), "wet": 1.0, "fog": Color(0.006, 0.026, 0.026), "ambient": Color(0.43, 0.5, 0.49), "sun": Color(0.6, 0.92, 0.9), "torch": Color(0.4, 0.95, 0.6), "banner": "banner_green", "tint": Color(0.92, 1.0, 0.98)},
	{"name": "The Pale Abyss", "wall": "ashlar", "moss": Color(0.2, 0.15, 0.17, 0.7), "wet": 0.7, "fog": Color(0.024, 0.01, 0.038), "ambient": Color(0.47, 0.45, 0.54), "sun": Color(0.8, 0.72, 1.0), "torch": Color(0.7, 0.36, 1.0), "banner": "banner_patternC_white", "tint": Color(0.97, 0.93, 1.0)},
]


static func attack(src: Dictionary) -> Dictionary:
	var a := _A.duplicate()
	a.merge(src, true)
	return a


static func theme(level: int) -> Dictionary:
	return THEMES[int((level - 1) / 3.0) % THEMES.size()]


static func boss_for(level: int) -> String:
	return ["butcher", "knight", "witch"][int(level / 3.0 - 1.0) % 3]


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

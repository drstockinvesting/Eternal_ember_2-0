class_name Moves
extends RefCounted
## Data-driven movesets. All times are in *animation seconds*; strike times were measured from
## the actual clips (peak weapon-tip velocity), see tools/measure_strikes.gd.
##
## a anim | s playback speed (negative = reversed, gives rising cuts) | f start | hits strike times
## c cancel-into time | e end | dmg multiplier | r reach | arc degrees | kb knockback | pz poise damage
## lunge max gap-close (m) | up launch velocity | L / H follow-ups | fin finisher | ring shockwave radius

const _B := {"s": 1.6, "f": 0.0, "c": 0.5, "e": 0.8, "dmg": 1.0, "r": 2.6, "arc": 130.0, "kb": 3.0, "pz": 10.0, "lunge": 3.0, "up": 0.0,
	"L": "", "H": "", "fin": false, "ring": 0.0, "heavy": false, "air": false}

const LIB := {
	"sword": {
		"L1": {"a": "1H_Melee_Attack_Slice_Horizontal", "s": 1.5, "f": 0.04, "hits": [0.25], "c": 0.42, "e": 0.85, "L": "L2", "H": "sweep"},
		"L2": {"a": "1H_Melee_Attack_Slice_Diagonal", "s": 1.55, "f": 0.14, "hits": [0.42], "c": 0.58, "e": 0.9, "L": "L3", "H": "launch"},
		"L3": {"a": "1H_Melee_Attack_Chop", "s": 1.7, "f": 0.26, "hits": [0.58], "c": 0.76, "e": 1.0, "dmg": 1.25, "L": "L4", "H": "slam"},
		"L4": {"a": "2H_Melee_Attack_Spin", "s": 2.1, "f": 0.42, "hits": [0.72, 1.15], "c": 1.4, "e": 1.8, "dmg": 1.2, "arc": 360.0, "r": 3.1, "kb": 7.0, "pz": 20.0, "fin": true},
		"H1": {"a": "2H_Melee_Attack_Chop", "s": 1.9, "f": 0.3, "hits": [0.82], "c": 1.02, "e": 1.4, "dmg": 2.3, "arc": 100.0, "r": 3.0, "kb": 6.0, "pz": 34.0, "heavy": true, "H": "sweep", "L": "L2"},
		"sweep": {"a": "2H_Melee_Attack_Slice", "s": 1.35, "f": 0.05, "hits": [0.38], "c": 0.62, "e": 1.0, "dmg": 1.9, "arc": 260.0, "r": 3.4, "kb": 8.0, "pz": 26.0, "heavy": true, "L": "L2", "H": "slam"},
		"slam": {"a": "1H_Melee_Attack_Jump_Chop", "s": 1.75, "f": 0.2, "hits": [0.72], "c": 0.95, "e": 1.25, "dmg": 3.0, "arc": 360.0, "r": 3.8, "kb": 9.0, "pz": 50.0, "heavy": true, "fin": true, "ring": 4.0},
	},
	"great": {
		"L1": {"a": "2H_Melee_Attack_Slice", "s": 1.2, "f": 0.08, "hits": [0.38], "c": 0.6, "e": 1.0, "arc": 190.0, "r": 3.5, "kb": 6.0, "pz": 20.0, "L": "L2", "H": "sweep"},
		"L2": {"a": "2H_Melee_Attack_Chop", "s": 1.5, "f": 0.35, "hits": [0.82], "c": 1.02, "e": 1.4, "dmg": 1.3, "arc": 110.0, "r": 3.6, "kb": 6.0, "pz": 26.0, "L": "L3", "H": "launch"},
		"L3": {"a": "2H_Melee_Attack_Spin", "s": 1.6, "f": 0.42, "hits": [0.72, 1.15], "c": 1.45, "e": 1.9, "dmg": 1.15, "arc": 360.0, "r": 3.9, "kb": 9.0, "pz": 26.0, "fin": true, "H": "slam"},
		"H1": {"a": "2H_Melee_Attack_Chop", "s": 1.35, "f": 0.2, "hits": [0.82], "c": 1.08, "e": 1.5, "dmg": 2.7, "arc": 130.0, "r": 3.8, "kb": 9.0, "pz": 60.0, "heavy": true, "ring": 3.0, "H": "sweep", "L": "L2"},
		"sweep": {"a": "2H_Melee_Attack_Spinning", "s": 1.35, "f": 0.0, "hits": [0.18, 0.38, 0.58], "c": 0.64, "e": 0.67, "dmg": 0.95, "arc": 360.0, "r": 4.0, "kb": 6.0, "pz": 20.0, "heavy": true, "H": "slam", "L": "L2"},
		"slam": {"a": "1H_Melee_Attack_Jump_Chop", "s": 1.45, "f": 0.1, "hits": [0.72], "c": 0.98, "e": 1.3, "dmg": 3.8, "arc": 360.0, "r": 5.0, "kb": 12.0, "pz": 90.0, "heavy": true, "fin": true, "ring": 5.5},
	},
	"twin": {
		"L1": {"a": "Dualwield_Melee_Attack_Slice", "s": 2.2, "f": 0.35, "hits": [0.58, 0.75], "c": 0.84, "e": 1.1, "dmg": 0.6, "pz": 6.0, "r": 2.4, "L": "L2", "H": "sweep"},
		"L2": {"a": "Dualwield_Melee_Attack_Chop", "s": 2.3, "f": 0.25, "hits": [0.48, 0.85], "c": 0.95, "e": 1.2, "dmg": 0.7, "pz": 7.0, "r": 2.4, "L": "L3", "H": "launch"},
		"L3": {"a": "Dualwield_Melee_Attack_Stab", "s": 2.1, "f": 0.1, "hits": [0.38, 0.5], "c": 0.62, "e": 1.0, "dmg": 0.85, "pz": 8.0, "lunge": 4.5, "arc": 80.0, "r": 2.8, "L": "L4", "H": "slam"},
		"L4": {"a": "2H_Melee_Attack_Spinning", "s": 1.9, "f": 0.0, "hits": [0.1, 0.22, 0.34, 0.46, 0.58], "c": 0.64, "e": 0.67, "dmg": 0.5, "arc": 360.0, "r": 2.9, "pz": 7.0, "kb": 3.0, "fin": true, "H": "slam"},
		"H1": {"a": "Dualwield_Melee_Attack_Stab", "s": 1.7, "f": 0.05, "hits": [0.38], "c": 0.6, "e": 1.0, "dmg": 2.1, "arc": 90.0, "r": 3.0, "lunge": 5.0, "kb": 5.0, "pz": 24.0, "heavy": true, "H": "sweep", "L": "L2"},
		"sweep": {"a": "2H_Melee_Attack_Spinning", "s": 2.0, "f": 0.0, "hits": [0.12, 0.3, 0.48], "c": 0.6, "e": 0.67, "dmg": 0.8, "arc": 360.0, "r": 3.0, "pz": 12.0, "heavy": true, "L": "L2", "H": "slam"},
		"slam": {"a": "1H_Melee_Attack_Jump_Chop", "s": 2.0, "f": 0.25, "hits": [0.72], "c": 0.92, "e": 1.15, "dmg": 2.6, "arc": 360.0, "r": 3.4, "kb": 8.0, "pz": 36.0, "heavy": true, "fin": true, "ring": 3.6},
	},
	## Shared by every class (class damage/reach still applies through the weapon).
	"any": {
		"launch": {"a": "1H_Melee_Attack_Chop", "s": -1.7, "f": 0.9, "hits": [0.6], "c": 0.38, "e": 0.1, "dmg": 1.4, "arc": 170.0, "r": 3.1, "kb": 0.5, "pz": 45.0, "up": 11.5, "heavy": true, "lunge": 3.5},
		"stinger": {"a": "1H_Melee_Attack_Stab", "s": 1.25, "f": 0.16, "hits": [0.38], "c": 0.56, "e": 1.0, "dmg": 2.2, "arc": 100.0, "r": 3.2, "kb": 10.0, "pz": 40.0, "lunge": 9.0, "heavy": true, "L": "L2", "H": "launch"},
		"dash": {"a": "1H_Melee_Attack_Slice_Diagonal", "s": 1.9, "f": 0.2, "hits": [0.42], "c": 0.58, "e": 0.9, "dmg": 1.3, "arc": 150.0, "r": 2.9, "lunge": 5.0, "pz": 14.0, "L": "L2", "H": "launch"},
		"riposte": {"a": "2H_Melee_Attack_Stab", "s": 1.6, "f": 0.1, "hits": [0.38], "c": 0.7, "e": 1.1, "dmg": 4.5, "arc": 110.0, "r": 3.4, "kb": 6.0, "pz": 70.0, "lunge": 6.0, "heavy": true, "fin": true, "L": "L2", "H": "launch"},
		"A1": {"a": "1H_Melee_Attack_Slice_Horizontal", "s": 1.8, "f": 0.08, "hits": [0.25], "c": 0.4, "e": 0.7, "dmg": 0.9, "arc": 170.0, "r": 2.9, "kb": 1.0, "up": 3.2, "air": true, "L": "A2", "H": "plunge", "lunge": 4.0},
		"A2": {"a": "1H_Melee_Attack_Slice_Diagonal", "s": 1.8, "f": 0.2, "hits": [0.42], "c": 0.56, "e": 0.85, "dmg": 0.95, "arc": 170.0, "r": 2.9, "kb": 1.0, "up": 3.2, "air": true, "L": "A3", "H": "plunge", "lunge": 4.0},
		"A3": {"a": "2H_Melee_Attack_Spinning", "s": 1.7, "f": 0.0, "hits": [0.14, 0.34, 0.54], "c": 0.62, "e": 0.67, "dmg": 0.65, "arc": 360.0, "r": 3.1, "kb": 2.0, "up": 3.4, "air": true, "fin": true, "H": "plunge", "lunge": 3.0},
		"plunge": {"a": "1H_Melee_Attack_Jump_Chop", "s": 1.9, "f": 0.35, "hits": [0.72], "c": 0.95, "e": 1.25, "dmg": 2.6, "arc": 360.0, "r": 3.8, "kb": 8.0, "pz": 45.0, "air": true, "heavy": true, "fin": true, "ring": 4.2, "lunge": 0.0},
	},
}

static var _cache := {}


static func has(cls: String, id: String) -> bool:
	return LIB[cls].has(id) or LIB["any"].has(id)


static func fetch(cls: String, id: String) -> Dictionary:
	var key := cls + "/" + id
	if not _cache.has(key):
		var src: Dictionary = LIB[cls].get(id, LIB["any"].get(id, {}))
		assert(not src.is_empty(), "Unknown move " + key)
		var m := _B.duplicate()
		m.merge(src, true)
		m["id"] = id
		if LIB["any"].has(id) and not id in ["riposte"]:
			if cls == "great":
				m.r += 0.7
				m.pz *= 1.4
				m.s *= 0.88
			elif cls == "twin":
				m.s *= 1.15
		_cache[key] = m
	return _cache[key]

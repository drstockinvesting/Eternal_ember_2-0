class_name Bosses
extends RefCounted
## The ten bosses, where they wait, and what they do. How each kind of attack plays out is in scripts/actors/boss.gd and foe.gd.
##
## Beyond the fields in foes.gd an attack can have:
##   phase   from which phase on (0 at once). Phase 2 only exists from floor 49 on.
##   next    the attack that follows without a pause.   chained = only ever comes that way.
##   every   seconds before it can come again.
##   len, width, spread   lanes: how long and wide, and the angle the fan of n covers.

const ALL := {
	"butcher": {"name": "Hrodgar, the Pit Butcher", "model": "Barbarian", "hp": 620.0, "dmg": 20.0, "speed": 4.6, "poise": 220.0, "embers": 220, "weapon": "axe_2handed", "scale": 1.75, "tint": Color(1.0, 0.45, 0.35),
		"attacks": [
			{"id": "sweep", "anim": "2H_Melee_Attack_Slice", "hit": [0.38], "wind": 0.8, "arc": 220.0, "reach": 4.6, "max": 4.6, "lunge": 2.5, "cd": 1.3},
			{"id": "crush", "kind": "slam", "anim": "2H_Melee_Attack_Chop", "from": 0.1, "hit": [0.82], "wind": 1.05, "reach": 5.0, "max": 6.0, "red": true, "dmg": 1.5, "lunge": 2.5, "cd": 1.7},
			{"id": "whirl", "anim": "2H_Melee_Attack_Spin", "from": 0.2, "hit": [0.72, 1.15, 1.6], "wind": 0.9, "arc": 360.0, "reach": 4.6, "max": 7.0, "lunge": 6.0, "dmg": 0.8, "cd": 2.0},
			{"id": "leap", "kind": "leap", "anim": "1H_Melee_Attack_Jump_Chop", "hit": [0.72], "wind": 1.0, "reach": 4.8, "min": 6.0, "max": 20.0, "red": true, "dmg": 1.4, "cd": 1.6},
			{"id": "quake", "kind": "rings", "anim": "2H_Melee_Attack_Chop", "from": 0.1, "hit": [0.82], "wind": 1.2, "max": 20.0, "n": 3, "red": true, "cd": 2.4, "phase": 1},
			{"id": "rampage", "kind": "leap", "anim": "1H_Melee_Attack_Jump_Chop", "hit": [0.72], "wind": 1.0, "reach": 4.2, "max": 24.0, "red": true, "dmg": 1.1, "end": 0.12, "phase": 2, "every": 14.0, "w": 3.0, "next": "rampage2"},
			{"id": "rampage2", "kind": "leap", "anim": "1H_Melee_Attack_Jump_Chop", "from": 0.2, "hit": [0.72], "wind": 0.8, "reach": 4.2, "max": 24.0, "red": true, "dmg": 1.1, "end": 0.12, "chained": true, "next": "rampage3"},
			{"id": "rampage3", "kind": "leap", "anim": "1H_Melee_Attack_Jump_Chop", "from": 0.1, "hit": [0.72], "wind": 0.95, "reach": 5.4, "max": 24.0, "red": true, "dmg": 1.4, "end": 1.1, "cd": 2.0, "chained": true}]},
	"knight": {"name": "Sir Malgrave, Oathless", "model": "Knight", "hp": 700.0, "dmg": 21.0, "speed": 5.4, "poise": 260.0, "embers": 320, "weapon": "sword_2handed", "scale": 1.6, "tint": Color(0.5, 0.55, 0.85), "bolt": Color(0.45, 0.6, 1.0),
		"attacks": [
			{"id": "combo", "anim": "2H_Melee_Attack_Slice", "hit": [0.38], "wind": 0.6, "arc": 180.0, "reach": 4.4, "max": 4.6, "lunge": 3.0, "cd": 0.35},
			{"id": "chop", "anim": "2H_Melee_Attack_Chop", "from": 0.25, "hit": [0.82], "wind": 0.7, "arc": 90.0, "reach": 4.6, "max": 4.8, "lunge": 3.0, "dmg": 1.3, "cd": 1.3},
			{"id": "thrust", "anim": "2H_Melee_Attack_Stab", "hit": [0.38], "wind": 0.85, "arc": 60.0, "reach": 5.0, "min": 4.5, "max": 13.0, "lunge": 11.0, "red": true, "dmg": 1.4, "cd": 1.4},
			{"id": "blades", "kind": "volley", "anim": "2H_Melee_Attack_Slice", "hit": [0.38], "wind": 0.75, "min": 5.0, "max": 20.0, "n": 5, "dmg": 0.7, "cd": 1.6},
			{"id": "judgement", "kind": "zones", "anim": "Spellcast_Raise", "hit": [0.5], "wind": 0.9, "max": 20.0, "n": 7, "red": true, "dmg": 1.2, "cd": 2.2, "phase": 1},
			{"id": "broken_oath", "kind": "lanes", "at": "hero", "anim": "Spellcast_Raise", "hit": [0.5], "wind": 1.15, "max": 24.0, "n": 4, "len": 26.0, "width": 2.2, "spread": 180.0, "red": true, "dmg": 1.2, "cd": 1.8, "phase": 2, "every": 11.0, "w": 3.0, "spikes": "boss_blades"}]},
	"witch": {"name": "Veyra, the Cinder Witch", "model": "Mage", "hp": 560.0, "dmg": 20.0, "speed": 4.4, "poise": 180.0, "embers": 420, "weapon": "staff", "scale": 1.55, "tint": Color(0.85, 0.4, 0.9), "ranged": 9.0,
		"attacks": [
			{"id": "volley", "kind": "volley", "anim": "Spellcast_Shoot", "hit": [0.3], "wind": 0.7, "max": 20.0, "n": 7, "dmg": 0.7, "cd": 1.4},
			{"id": "eruptions", "kind": "zones", "anim": "Spellcast_Raise", "hit": [0.5], "wind": 0.85, "max": 22.0, "n": 6, "red": true, "cd": 2.0},
			{"id": "nova", "kind": "slam", "anim": "2H_Melee_Attack_Spin", "hit": [0.72], "wind": 0.9, "max": 5.0, "reach": 5.5, "red": true, "dmg": 1.2, "lunge": 0.0, "cd": 1.4, "w": 2.5},
			{"id": "summon", "kind": "summon", "anim": "Spellcast_Summon", "hit": [1.4], "wind": 1.3, "max": 30.0, "n": 3, "cd": 3.0, "w": 0.6},
			{"id": "spiral", "kind": "rings", "anim": "Spellcast_Raise", "hit": [0.5], "wind": 1.0, "max": 30.0, "n": 4, "red": true, "cd": 2.2, "phase": 1},
			{"id": "wildfire", "kind": "march", "anim": "Spellcast_Raise", "hit": [0.5], "wind": 0.9, "max": 30.0, "n": 6, "spread": 100.0, "red": true, "dmg": 1.1, "cd": 2.2, "phase": 2, "every": 11.0, "w": 3.0}]},

	# Hides in one of several pillars of ice. Her icicles give away which.
	"abbess": {"name": "Eirwen, the Winter Abbess", "model": "Rogue_Hooded", "hp": 560.0, "dmg": 20.0, "speed": 4.6, "poise": 200.0, "embers": 420, "weapon": "boss_ice_staff", "scale": 1.65, "tint": Color(0.95, 1.0, 1.1), "dye": Color(0.86, 0.88, 0.9, 0.92), "ranged": 6.5, "wear": {"head": "boss_ice_crown"}, "bolt": Color(0.5, 0.8, 1.0), "glow": Color(0.5, 0.8, 1.0),
		"attacks": [
			{"id": "scythe", "anim": "2H_Melee_Attack_Slice", "hit": [0.38], "wind": 0.75, "arc": 200.0, "reach": 4.4, "max": 4.6, "lunge": 2.0, "cd": 1.1, "w": 1.6},
			{"id": "icicles", "kind": "volley", "anim": "Spellcast_Shoot", "hit": [0.3], "wind": 0.75, "min": 4.0, "max": 24.0, "n": 5, "dmg": 0.7, "cd": 1.4},
			{"id": "breath", "kind": "breath", "anim": "Spellcasting", "hit": [0.1, 0.4, 0.7, 1.0, 1.3], "wind": 1.05, "arc": 56.0, "reach": 9.5, "max": 8.5, "red": true, "dmg": 0.7, "end": 0.6, "cd": 1.7, "w": 1.6},
			{"id": "pillars", "kind": "hide", "anim": "Spellcast_Raise", "hit": [0.5], "wind": 1.0, "max": 30.0, "n": 4, "phase": 1, "every": 26.0, "w": 9.0},
			{"id": "hail", "kind": "zones", "anim": "Spellcast_Raise", "hit": [0.5], "wind": 0.85, "max": 24.0, "n": 7, "red": true, "cd": 2.0, "phase": 1},
			{"id": "glacier", "kind": "lanes", "anim": "2H_Melee_Attack_Chop", "from": 0.1, "hit": [0.82], "wind": 1.15, "max": 26.0, "n": 5, "len": 22.0, "width": 2.0, "spread": 130.0, "red": true, "dmg": 1.2, "cd": 1.8, "phase": 2, "every": 10.0, "w": 3.0, "spikes": "boss_ice_spikes"}]},

	# The anchor drags the hero in; the waves can only be jumped.
	"drowned": {"name": "Captain Orrin, the Drowned", "model": "Skeleton_Minion", "hp": 640.0, "dmg": 20.0, "speed": 4.4, "poise": 240.0, "embers": 420, "weapon": "boss_anchor", "scale": 1.85, "tint": Color(0.5, 0.85, 0.78), "dye": Color(0.08, 0.2, 0.2, 0.8), "wear": {"head": "boss_tricorn", "chest": "boss_barnacles"},
		"attacks": [
			{"id": "sweep", "anim": "2H_Melee_Attack_Slice", "hit": [0.38], "wind": 0.85, "arc": 220.0, "reach": 4.9, "max": 4.9, "lunge": 2.5, "cd": 1.3},
			{"id": "drop", "kind": "slam", "anim": "2H_Melee_Attack_Chop", "from": 0.1, "hit": [0.82], "wind": 1.05, "reach": 4.8, "max": 6.0, "red": true, "dmg": 1.4, "lunge": 2.5, "cd": 1.6},
			{"id": "anchor", "kind": "hook", "anim": "Throw", "hit": [0.55], "wind": 0.95, "min": 4.5, "max": 17.0, "len": 17.0, "width": 2.0, "red": true, "dmg": 0.5, "end": 0.75, "cd": 1.5, "w": 1.8, "next": "haul"},
			{"id": "haul", "anim": "2H_Melee_Attack_Slice", "hit": [0.38], "wind": 0.7, "arc": 180.0, "reach": 4.8, "max": 30.0, "dmg": 1.1, "cd": 1.4, "chained": true},
			{"id": "waves", "kind": "waves", "anim": "Spellcast_Raise", "hit": [0.5], "wind": 0.9, "max": 40.0, "n": 1, "red": true, "dmg": 1.1, "end": 1.0, "cd": 1.6, "every": 13.0, "w": 3.0, "until": 1},
			{"id": "tide", "kind": "waves", "anim": "Spellcast_Raise", "hit": [0.5], "wind": 0.9, "max": 40.0, "n": 3, "red": true, "dmg": 1.1, "end": 1.0, "cd": 1.6, "phase": 1, "every": 13.0, "w": 3.0},
			{"id": "maelstrom", "kind": "slam", "anim": "2H_Melee_Attack_Spin", "from": 0.1, "hit": [0.72], "wind": 2.1, "reach": 6.5, "max": 30.0, "pull": 4.6, "red": true, "dmg": 1.6, "lunge": 0.0, "end": 0.9, "cd": 2.0, "phase": 2, "every": 13.0, "w": 3.0}]},

	# Puts out the lights and walks among copies of himself. Only he has a burning candle.
	"archivist": {"name": "The Archivist", "model": "Skeleton_Mage", "hp": 540.0, "dmg": 24.0, "speed": 4.4, "poise": 180.0, "embers": 420, "weapon": "boss_quill", "weapon_l": "boss_candle", "scale": 1.6, "tint": Color(0.55, 0.6, 1.1), "dye": Color(0.16, 0.15, 0.34, 0.85), "ranged": 8.0, "bolt": Color(0.95, 0.88, 0.7), "glow": Color(1.0, 0.72, 0.35),
		"attacks": [
			{"id": "pages", "kind": "volley", "anim": "Spellcast_Shoot", "hit": [0.3], "wind": 0.7, "max": 24.0, "n": 7, "dmg": 0.65, "cd": 1.3},
			{"id": "strike_out", "anim": "1H_Melee_Attack_Slice_Diagonal", "hit": [0.42], "wind": 0.65, "arc": 170.0, "reach": 4.2, "max": 4.4, "lunge": 2.0, "cd": 1.0, "w": 2.0},
			{"id": "ink", "kind": "zones", "anim": "Spellcast_Raise", "hit": [0.5], "wind": 0.85, "max": 24.0, "n": 6, "red": true, "cd": 1.9},
			{"id": "hush", "kind": "slam", "anim": "2H_Melee_Attack_Spin", "hit": [0.72], "wind": 0.95, "max": 5.0, "reach": 5.2, "red": true, "dmg": 1.2, "lunge": 0.0, "cd": 1.4, "w": 1.6},
			{"id": "lights_out", "kind": "dark", "anim": "Spellcast_Raise", "hit": [0.5], "wind": 1.0, "max": 40.0, "n": 4, "phase": 1, "every": 24.0, "w": 9.0},
			{"id": "footnotes", "kind": "closing", "anim": "Spellcast_Raise", "hit": [0.5], "wind": 0.9, "max": 40.0, "n": 16, "dmg": 0.8, "cd": 1.6, "phase": 2, "every": 9.0, "w": 3.0}]},

	# Two at once. They take turns to strike; when one falls, the other rages.
	"shades": {"name": "The Twin Shades", "model": "Skeleton_Rogue", "hp": 370.0, "dmg": 18.5, "speed": 6.0, "poise": 150.0, "embers": 210, "weapon": "dagger", "weapon_l": "dagger", "scale": 1.45, "tint": Color(0.5, 0.36, 0.85), "dye": Color(0.1, 0.07, 0.2, 0.7), "bolt": Color(0.75, 0.45, 1.0), "wear": {"head": "boss_shade_horns"}, "pair": "shades", "with": "shades2",
		"attacks": [
			{"id": "flurry", "anim": "Dualwield_Melee_Attack_Slice", "from": 0.2, "hit": [0.58, 0.75], "wind": 0.6, "arc": 130.0, "reach": 3.8, "max": 4.2, "lunge": 2.5, "dmg": 0.65, "cd": 0.9},
			{"id": "behind", "blink": true, "anim": "1H_Melee_Attack_Slice_Diagonal", "hit": [0.42], "wind": 0.8, "arc": 140.0, "reach": 4.0, "min": 5.0, "max": 24.0, "lunge": 2.0, "cd": 1.1},
			{"id": "pounce", "kind": "leap", "anim": "1H_Melee_Attack_Jump_Chop", "hit": [0.72], "wind": 0.95, "reach": 3.8, "min": 5.0, "max": 20.0, "red": true, "dmg": 1.3, "cd": 1.4},
			{"id": "ravage", "anim": "Dualwield_Melee_Attack_Chop", "hit": [0.45], "wind": 0.55, "arc": 120.0, "reach": 4.0, "max": 5.0, "lunge": 3.0, "dmg": 0.9, "end": 0.1, "phase": 1, "w": 2.0, "next": "pounce"},
			{"id": "eclipse", "kind": "rings", "anim": "Spellcast_Raise", "hit": [0.5], "wind": 1.0, "max": 30.0, "n": 3, "red": true, "cd": 1.8, "phase": 2, "every": 9.0, "w": 3.0}]},
	"shades2": {"name": "The Twin Shades", "model": "Skeleton_Rogue", "hp": 370.0, "dmg": 18.5, "speed": 5.2, "poise": 150.0, "embers": 210, "weapon": "boss_shade_scythe", "scale": 1.55, "tint": Color(0.95, 0.85, 1.15), "dye": Color(0.5, 0.44, 0.6, 0.8), "bolt": Color(0.85, 0.8, 1.0), "wear": {"head": "boss_shade_horns"}, "pair": "shades",
		"attacks": [
			{"id": "reap", "anim": "2H_Melee_Attack_Slice", "hit": [0.38], "wind": 0.8, "arc": 220.0, "reach": 4.6, "max": 4.8, "lunge": 2.0, "cd": 1.2},
			{"id": "crescents", "kind": "volley", "anim": "2H_Melee_Attack_Slice", "hit": [0.38], "wind": 0.8, "min": 4.5, "max": 24.0, "n": 5, "dmg": 0.7, "cd": 1.4},
			{"id": "rift", "kind": "dash", "anim": "2H_Melee_Attack_Stab", "hit": [0.38], "wind": 0.95, "min": 4.0, "max": 16.0, "len": 15.0, "width": 2.4, "red": true, "dmg": 1.3, "end": 0.6, "cd": 1.5},
			{"id": "harrow", "anim": "2H_Melee_Attack_Slice", "hit": [0.38], "wind": 0.6, "arc": 220.0, "reach": 4.6, "max": 5.0, "lunge": 2.5, "dmg": 0.9, "end": 0.1, "phase": 1, "w": 2.0, "next": "rift"},
			{"id": "umbra", "kind": "march", "anim": "2H_Melee_Attack_Chop", "from": 0.1, "hit": [0.82], "wind": 1.0, "max": 30.0, "n": 5, "spread": 90.0, "red": true, "dmg": 1.1, "cd": 1.8, "phase": 2, "every": 9.0, "w": 3.0}]},

	# Roots erupt in lines. Her blooms heal her unless they are cut down.
	"thorn": {"name": "Old Mother Thorn", "model": "Mage", "bare": true, "hp": 600.0, "dmg": 26.0, "speed": 3.9, "poise": 230.0, "embers": 420, "weapon": "boss_root_staff", "scale": 1.8, "tint": Color(0.62, 0.72, 0.42), "dye": Color(0.34, 0.24, 0.1, 0.85), "ranged": 6.5, "bolt": Color(0.75, 0.95, 0.3), "wear": {"head": "boss_antlers", "chest": "boss_briar"},
		"attacks": [
			{"id": "switch", "anim": "2H_Melee_Attack_Slice", "hit": [0.38], "wind": 0.8, "arc": 200.0, "reach": 4.7, "max": 4.8, "lunge": 1.5, "cd": 1.2, "w": 1.6},
			{"id": "roots", "kind": "lanes", "anim": "2H_Melee_Attack_Chop", "from": 0.1, "hit": [0.82], "wind": 1.05, "max": 24.0, "n": 3, "len": 20.0, "width": 2.2, "spread": 70.0, "red": true, "dmg": 1.2, "cd": 1.7, "w": 1.5, "spikes": "boss_root_spikes"},
			{"id": "thorns", "kind": "volley", "anim": "Spellcast_Shoot", "hit": [0.3], "wind": 0.75, "min": 4.0, "max": 24.0, "n": 5, "dmg": 0.7, "cd": 1.4},
			{"id": "blooms", "kind": "blooms", "anim": "Spellcast_Summon", "hit": [1.4], "wind": 1.2, "max": 40.0, "n": 3, "cd": 1.4, "every": 24.0, "w": 3.0},
			{"id": "upheaval", "kind": "lanes", "at": "hero", "anim": "Spellcast_Raise", "hit": [0.5], "wind": 1.15, "max": 26.0, "n": 3, "len": 24.0, "width": 2.2, "spread": 180.0, "red": true, "dmg": 1.2, "cd": 1.8, "phase": 1, "w": 1.5, "spikes": "boss_root_spikes"},
			{"id": "briar_ring", "kind": "cage", "anim": "Spellcast_Raise", "hit": [0.5], "wind": 0.8, "max": 30.0, "n": 11, "red": true, "dmg": 1.2, "end": 0.8, "cd": 2.0, "phase": 2, "every": 11.0, "w": 3.0}]},

	# A duel. Hits hardly shake his stance, perfect guards break it; swinging into his raised guard is answered.
	"king": {"name": "King Aurelian, the Gilded", "model": "Knight", "bare": true, "hp": 660.0, "dmg": 15.0, "speed": 5.4, "poise": 260.0, "steady": 0.4, "parry": 0.34, "embers": 420, "weapon": "boss_kingsword", "scale": 1.7, "tint": Color(1.45, 1.1, 0.5), "dye": Color(0.42, 0.05, 0.06, 0.9), "wear": {"head": "boss_crown"},
		"attacks": [
			{"id": "salute", "anim": "2H_Melee_Attack_Slice", "hit": [0.38], "wind": 0.7, "arc": 180.0, "reach": 4.4, "max": 4.8, "lunge": 3.0, "dmg": 0.9, "end": 0.12, "next": "measure"},
			{"id": "measure", "anim": "1H_Melee_Attack_Slice_Horizontal", "hit": [0.42], "wind": 0.55, "arc": 180.0, "reach": 4.4, "max": 30.0, "lunge": 2.5, "dmg": 0.8, "end": 0.12, "chained": true, "next": "verdict"},
			{"id": "verdict", "anim": "2H_Melee_Attack_Chop", "from": 0.2, "hit": [0.82], "wind": 0.95, "arc": 100.0, "reach": 4.7, "max": 30.0, "lunge": 3.0, "dmg": 1.3, "cd": 1.5, "chained": true},
			{"id": "feint", "anim": "2H_Melee_Attack_Chop", "from": 0.1, "hit": [0.82], "wind": 1.2, "arc": 100.0, "reach": 4.7, "max": 5.5, "lunge": 4.0, "dmg": 1.3, "cd": 1.2},
			{"id": "lunge", "kind": "dash", "anim": "2H_Melee_Attack_Stab", "hit": [0.38], "wind": 0.95, "min": 4.5, "max": 18.0, "len": 15.0, "width": 2.4, "red": true, "dmg": 1.3, "end": 0.7, "cd": 1.4, "w": 1.5},
			{"id": "stance", "kind": "stance", "anim": "Blocking", "hit": [0.1], "wind": 1.7, "max": 7.0, "end": 0.0, "cd": 0.5, "every": 9.0, "w": 1.5},
			{"id": "answer", "anim": "2H_Melee_Attack_Slice", "from": 0.1, "hit": [0.38], "wind": 0.5, "arc": 200.0, "reach": 4.8, "max": 30.0, "lunge": 2.5, "dmg": 1.1, "cd": 1.0, "chained": true},
			{"id": "pursuit", "kind": "dash", "anim": "2H_Melee_Attack_Stab", "hit": [0.38], "wind": 0.85, "min": 3.0, "max": 20.0, "len": 16.0, "width": 2.4, "red": true, "dmg": 1.1, "end": 0.32, "cd": 1.4, "phase": 1, "every": 7.0, "w": 2.0, "next": "salute"},
			{"id": "coronation", "anim": "2H_Melee_Attack_Slice", "hit": [0.38], "wind": 0.65, "arc": 180.0, "reach": 4.4, "max": 6.0, "lunge": 3.0, "dmg": 0.8, "end": 0.08, "phase": 2, "every": 9.0, "w": 4.0, "next": "coronation2"},
			{"id": "coronation2", "anim": "1H_Melee_Attack_Slice_Horizontal", "hit": [0.42], "wind": 0.5, "arc": 180.0, "reach": 4.4, "max": 30.0, "lunge": 2.5, "dmg": 0.8, "end": 0.08, "chained": true, "next": "coronation3"},
			{"id": "coronation3", "anim": "1H_Melee_Attack_Slice_Diagonal", "hit": [0.42], "wind": 0.5, "arc": 180.0, "reach": 4.4, "max": 30.0, "lunge": 2.5, "dmg": 0.8, "end": 0.08, "chained": true, "next": "coronation4"},
			{"id": "coronation4", "kind": "slam", "anim": "2H_Melee_Attack_Chop", "from": 0.1, "hit": [0.82], "wind": 1.1, "reach": 5.4, "max": 30.0, "lunge": 2.5, "red": true, "dmg": 1.5, "end": 1.0, "cd": 2.0, "chained": true}]},

	# The last one, floor 100. Three phases, and the tricks of those before him.
	"shatterer": {"name": "The Shatterer", "model": "Skeleton_Warrior", "hp": 860.0, "dmg": 20.0, "speed": 4.9, "poise": 280.0, "embers": 900, "weapon": "boss_hammer", "scale": 2.1, "tint": Color(0.2, 0.17, 0.2), "bolt": Color(1.0, 0.5, 0.15), "glow": Color(1.0, 0.45, 0.12), "wear": {"head": "boss_shard_crown", "chest": "boss_shards"}, "cuts": [0.68, 0.36],
		"attacks": [
			{"id": "swing", "anim": "2H_Melee_Attack_Slice", "hit": [0.38], "wind": 0.85, "arc": 210.0, "reach": 5.2, "max": 5.2, "lunge": 2.5, "end": 0.15, "next": "smash"},
			{"id": "smash", "kind": "slam", "anim": "2H_Melee_Attack_Chop", "from": 0.1, "hit": [0.82], "wind": 1.0, "reach": 5.2, "max": 30.0, "red": true, "dmg": 1.4, "lunge": 2.0, "cd": 1.6, "chained": true},
			{"id": "leap", "kind": "leap", "anim": "1H_Melee_Attack_Jump_Chop", "hit": [0.72], "wind": 1.0, "reach": 5.0, "min": 6.0, "max": 24.0, "red": true, "dmg": 1.3, "cd": 1.6},
			{"id": "fault_lines", "kind": "lanes", "anim": "2H_Melee_Attack_Chop", "from": 0.1, "hit": [0.82], "wind": 1.1, "min": 3.0, "max": 26.0, "n": 3, "len": 22.0, "width": 2.2, "spread": 70.0, "red": true, "dmg": 1.2, "cd": 1.6, "spikes": "boss_glass_spikes"},
			{"id": "tide", "kind": "waves", "anim": "Spellcast_Raise", "hit": [0.5], "wind": 0.95, "max": 40.0, "n": 2, "red": true, "dmg": 1.1, "end": 0.9, "cd": 1.6, "phase": 1, "every": 16.0, "w": 3.0},
			{"id": "pillars", "kind": "hide", "anim": "Spellcast_Raise", "hit": [0.5], "wind": 1.0, "max": 30.0, "n": 4, "phase": 1, "until": 2, "every": 40.0, "w": 6.0},
			{"id": "blooms", "kind": "blooms", "anim": "Spellcast_Summon", "hit": [1.4], "wind": 1.2, "max": 40.0, "n": 3, "cd": 1.4, "phase": 1, "until": 2, "every": 30.0, "w": 2.0},
			{"id": "lights_out", "kind": "dark", "anim": "Spellcast_Raise", "hit": [0.5], "wind": 1.0, "max": 40.0, "n": 4, "phase": 2, "every": 40.0, "w": 8.0},
			{"id": "charge", "kind": "dash", "anim": "2H_Melee_Attack_Stab", "hit": [0.38], "wind": 0.95, "min": 4.0, "max": 20.0, "len": 17.0, "width": 2.8, "red": true, "dmg": 1.2, "end": 0.32, "cd": 1.5, "phase": 2, "w": 1.5, "next": "swing"},
			{"id": "collapse", "kind": "slam", "anim": "2H_Melee_Attack_Spin", "from": 0.1, "hit": [0.72], "wind": 2.1, "reach": 6.8, "max": 30.0, "pull": 4.4, "red": true, "dmg": 1.6, "lunge": 0.0, "end": 0.9, "cd": 1.8, "phase": 2, "every": 14.0, "w": 2.5}]},
}

const LAST := 100
const WORSE_FROM := 49        ## from this floor on every boss has a third phase
## The tenth floor of a region belongs to its own boss, who holds the stairs to the next refuge. Two more wait on the way there, beaten before or met again.
## The first region has the three that bring no region of their own.
const FLOORS := {
	3: "butcher", 6: "witch", 10: "knight", 14: "butcher", 17: "knight", 20: "witch", 24: "butcher", 27: "witch", 30: "abbess",
	34: "knight", 37: "abbess", 40: "drowned", 44: "abbess", 47: "drowned", 50: "archivist", 54: "drowned", 57: "archivist", 60: "shades",
	64: "archivist", 67: "shades", 70: "thorn", 74: "shades", 77: "thorn", 80: "king", 84: "thorn", 87: "king", 90: "knight",
	94: "butcher", 97: "king", 100: "shatterer"}


## The boss on a floor, or "" if guardians hold it. Past the last one the regions go round again, bosses and all.
static func at(level: int) -> String:
	if level > LAST: level = 1 + (level - LAST - 1) % (Looks.SPAN * (Looks.ALL.size() - 1))
	return FLOORS.get(level, "")


static func title(level: int) -> String:
	return ALL[at(level)].name


## Has it a third phase on this floor?
static func worse(level: int) -> bool: return level >= WORSE_FROM


## Shares of health at which it moves on to its next phase.
static func cuts(id: String, level: int) -> Array:
	if ALL[id].has("cuts"): return ALL[id].cuts
	return [0.5, 0.25] if worse(level) else [0.5]


static func attack(id: String, move: String) -> Dictionary:
	for a: Dictionary in ALL[id].attacks:
		if a.id == move: return Foes.attack(a)
	return {}


## First floor where a boss waits, or the first where it has its third phase. 0 if there is no such boss.
static func first_floor(id: String, third := false) -> int:
	for n: int in FLOORS:
		if FLOORS[n] == id and (worse(n) or not third): return n
	return 0

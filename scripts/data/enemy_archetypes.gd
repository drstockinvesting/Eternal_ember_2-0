class_name EnemyArchetypes
extends RefCounted
## Mob definitions. behavior selects the AI routine in actors/enemy.gd.

const TYPES := {
	"husk": {
		"name": "Ashen Husk", "behavior": "melee", "hp": 40.0, "damage": 9.0, "speed": 3.6,
		"poise": 20.0, "xp": 12, "reach": 1.9, "arc": 90.0, "windup": 0.65, "recovery": 0.8,
		"cooldown": 1.3, "color": Color(0.55, 0.5, 0.45), "scale": 1.0, "loot_chance": 0.22,
		"shard_drop": [1, 3],
	},
	"stalker": {
		"name": "Cinder Stalker", "behavior": "lunger", "hp": 28.0, "damage": 7.0, "speed": 6.2,
		"poise": 12.0, "xp": 14, "reach": 2.0, "arc": 80.0, "windup": 0.4, "recovery": 0.6,
		"cooldown": 1.0, "color": Color(0.95, 0.45, 0.15), "scale": 0.8, "loot_chance": 0.2,
		"lunge": 9.0, "shard_drop": [1, 3],
	},
	"brute": {
		"name": "Molten Brute", "behavior": "heavy", "hp": 170.0, "damage": 24.0, "speed": 2.5,
		"poise": 90.0, "xp": 50, "reach": 3.0, "arc": 150.0, "windup": 1.1, "recovery": 1.2,
		"cooldown": 2.0, "color": Color(0.45, 0.12, 0.08), "scale": 1.6, "loot_chance": 0.65,
		"shard_drop": [4, 8],
	},
	"acolyte": {
		"name": "Ember Acolyte", "behavior": "ranged", "hp": 30.0, "damage": 11.0, "speed": 3.2,
		"poise": 15.0, "xp": 18, "reach": 14.0, "arc": 360.0, "windup": 0.8, "recovery": 0.5,
		"cooldown": 2.2, "color": Color(0.5, 0.2, 0.6), "scale": 0.95, "loot_chance": 0.3,
		"preferred_range": 9.0, "projectile_speed": 13.0, "shard_drop": [1, 4],
	},
}

## Which types appear from which wave, with spawn weights.
const WAVE_TABLE := [
	{"type": "husk", "from_wave": 1, "weight": 6.0},
	{"type": "stalker", "from_wave": 2, "weight": 4.0},
	{"type": "acolyte", "from_wave": 3, "weight": 3.0},
	{"type": "brute", "from_wave": 4, "weight": 1.5},
]

const ELITE_AFFIXES := ["Blazing", "Ironhide", "Swift", "Vampiric"]


static func get_type(id: String) -> Dictionary:
	return TYPES.get(id, TYPES["husk"])


static func pick_type(wave: int, rng: RandomNumberGenerator) -> String:
	var total := 0.0
	for row in WAVE_TABLE:
		if wave >= int(row["from_wave"]):
			total += float(row["weight"])
	var r := rng.randf() * total
	for row in WAVE_TABLE:
		if wave >= int(row["from_wave"]):
			r -= float(row["weight"])
			if r <= 0.0:
				return str(row["type"])
	return "husk"


static func wave_size(wave: int) -> int:
	return 4 + wave * 2


static func elite_chance(wave: int) -> float:
	if wave < 3:
		return 0.0
	return minf(0.35, 0.08 + 0.03 * float(wave))


static func is_boss_wave(wave: int) -> bool:
	return wave > 0 and wave % 5 == 0

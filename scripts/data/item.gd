class_name Item
extends RefCounted
## One piece of gear. Pure data, safe to save to JSON.

enum Slot { WEAPON, HELM, CHEST, GLOVES, BOOTS, RING, AMULET }

const SLOT_NAMES := ["Weapon", "Helm", "Chest", "Gloves", "Boots", "Ring", "Amulet"]
## Per upgrade level, base stats grow by this fraction.
const UPGRADE_BASE_STEP := 0.10
const UPGRADE_AFFIX_STEP := 0.05

static var _next_uid := 1

var uid: int
var name: String = ""
var slot: int = Slot.WEAPON
var rarity: int = Rarity.Tier.COMMON
var item_level: int = 1
var base_stats: Dictionary = {}
var affixes: Dictionary = {}
var set_id: String = ""
var upgrade_level: int = 0


func _init() -> void:
	uid = _next_uid
	_next_uid += 1


static func slot_name(s: int) -> String:
	return SLOT_NAMES[clampi(s, 0, SLOT_NAMES.size() - 1)]


func display_name() -> String:
	if upgrade_level > 0:
		return "%s +%d" % [name, upgrade_level]
	return name


func color() -> Color:
	return Rarity.color_of(rarity)


func max_upgrade() -> int:
	return Rarity.MAX_UPGRADE[rarity]


func can_upgrade() -> bool:
	return upgrade_level < max_upgrade()


## Ember shards needed for the next upgrade.
func upgrade_cost() -> int:
	return (upgrade_level + 1) * 4 * (rarity + 1)


## Ember shards gained by salvaging.
func salvage_value() -> int:
	return (rarity + 1) * (rarity + 1) * 2 + item_level / 3 + upgrade_level * 2


## Final stats including rarity and upgrades.
func total_stats() -> Dictionary:
	var out := {}
	var base_mult: float = Rarity.STAT_MULT[rarity] * (1.0 + UPGRADE_BASE_STEP * upgrade_level)
	for k in base_stats:
		out[k] = out.get(k, 0.0) + float(base_stats[k]) * base_mult
	var affix_mult := 1.0 + UPGRADE_AFFIX_STEP * upgrade_level
	for k in affixes:
		out[k] = out.get(k, 0.0) + float(affixes[k]) * affix_mult
	return out


## Rough single number for quick comparisons and sorting.
func power_score() -> float:
	var s := total_stats()
	var weights := {
		"damage": 3.0, "armor": 1.5, "max_hp": 0.3, "strength": 2.0, "dexterity": 2.0,
		"vitality": 2.0, "crit_chance": 300.0, "crit_mult": 40.0, "attack_speed": 150.0,
		"move_speed": 100.0, "life_on_hit": 4.0, "magic_find": 60.0, "damage_pct": 200.0,
		"max_stamina": 0.4,
	}
	var score := 0.0
	for k in s:
		score += float(s[k]) * float(weights.get(k, 1.0))
	return score


func to_dict() -> Dictionary:
	return {
		"name": name, "slot": slot, "rarity": rarity, "item_level": item_level,
		"base_stats": base_stats, "affixes": affixes, "set_id": set_id,
		"upgrade_level": upgrade_level,
	}


static func from_dict(d: Dictionary) -> Item:
	var it := Item.new()
	it.name = str(d.get("name", "Unknown"))
	it.slot = int(d.get("slot", 0))
	it.rarity = int(d.get("rarity", 0))
	it.item_level = int(d.get("item_level", 1))
	it.base_stats = d.get("base_stats", {}).duplicate()
	it.affixes = d.get("affixes", {}).duplicate()
	it.set_id = str(d.get("set_id", ""))
	it.upgrade_level = int(d.get("upgrade_level", 0))
	return it


static func stat_label(key: String) -> String:
	match key:
		"damage": return "Damage"
		"armor": return "Armor"
		"max_hp": return "Max HP"
		"max_stamina": return "Max Stamina"
		"strength": return "Strength"
		"dexterity": return "Dexterity"
		"vitality": return "Vitality"
		"crit_chance": return "Crit Chance"
		"crit_mult": return "Crit Damage"
		"attack_speed": return "Attack Speed"
		"move_speed": return "Move Speed"
		"life_on_hit": return "Life on Hit"
		"magic_find": return "Magic Find"
		"damage_pct": return "Damage %"
	return key.capitalize()


static func format_stat(key: String, value: float) -> String:
	if key in ["crit_chance", "attack_speed", "move_speed", "magic_find", "damage_pct", "crit_mult"]:
		return "+%d%% %s" % [roundi(value * 100.0), stat_label(key)]
	return "+%d %s" % [roundi(value), stat_label(key)]

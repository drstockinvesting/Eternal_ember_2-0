class_name ItemGenerator
extends RefCounted
## Rolls random gear. Seedable so tests are deterministic.

const BASE_NAMES := {
	Item.Slot.WEAPON: ["Longsword", "Greataxe", "Twin Blades", "Warhammer", "Scythe"],
	Item.Slot.HELM: ["Helm", "Crown", "Hood", "Visage"],
	Item.Slot.CHEST: ["Cuirass", "Robe", "Brigandine", "Plate"],
	Item.Slot.GLOVES: ["Gauntlets", "Grips", "Wraps"],
	Item.Slot.BOOTS: ["Greaves", "Treads", "Sabatons"],
	Item.Slot.RING: ["Band", "Signet", "Loop"],
	Item.Slot.AMULET: ["Amulet", "Talisman", "Pendant"],
}

const PREFIXES := [
	[],
	["Sturdy", "Keen", "Tempered", "Fine"],
	["Grim", "Ashen", "Savage", "Smoldering"],
	["Infernal", "Dread", "Cinderborn", "Wrathful"],
	["Eternal", "Godforged", "Worldburner", "Ember-Crowned"],
	[],
]

## affix key -> [min, max] at item level 1. Values grow with item level.
const AFFIX_POOL := {
	"strength": [2.0, 6.0],
	"dexterity": [2.0, 6.0],
	"vitality": [2.0, 6.0],
	"crit_chance": [0.01, 0.04],
	"crit_mult": [0.05, 0.25],
	"attack_speed": [0.02, 0.07],
	"move_speed": [0.02, 0.06],
	"life_on_hit": [1.0, 3.0],
	"magic_find": [0.03, 0.10],
	"max_hp": [10.0, 35.0],
	"armor": [3.0, 10.0],
	"damage_pct": [0.03, 0.10],
}
## Percent-style affixes grow slower with level than flat ones.
const PERCENT_AFFIXES := ["crit_chance", "crit_mult", "attack_speed", "move_speed", "magic_find", "damage_pct"]

var rng := RandomNumberGenerator.new()


func _init(seed_value: int = -1) -> void:
	if seed_value >= 0:
		rng.seed = seed_value
	else:
		rng.randomize()


## forced_rarity / forced_slot: -1 means roll it. min_rarity floors the roll.
func generate(item_level: int, magic_find: float = 0.0, forced_rarity: int = -1, forced_slot: int = -1, min_rarity: int = 0) -> Item:
	var rarity := forced_rarity if forced_rarity >= 0 else Rarity.roll(rng, magic_find, min_rarity)
	if rarity == Rarity.Tier.SET:
		return generate_set_item(item_level, "", forced_slot)
	var it := Item.new()
	it.rarity = rarity
	it.item_level = maxi(1, item_level)
	it.slot = forced_slot if forced_slot >= 0 else rng.randi_range(0, Item.SLOT_NAMES.size() - 1)
	it.base_stats = base_stats_for(it.slot, it.item_level)
	it.affixes = roll_affixes(Rarity.AFFIX_COUNT[rarity], it.item_level)
	it.name = _make_name(it.slot, rarity)
	return it


func generate_set_item(item_level: int, set_id: String = "", slot: int = -1) -> Item:
	var ids := ItemSets.ids()
	if set_id == "" or not ItemSets.SETS.has(set_id):
		set_id = ids[rng.randi_range(0, ids.size() - 1)]
	var def: Dictionary = ItemSets.SETS[set_id]
	var pieces: Array = def["pieces"]
	if slot < 0 or not pieces.has(slot):
		slot = pieces[rng.randi_range(0, pieces.size() - 1)]
	var it := Item.new()
	it.rarity = Rarity.Tier.SET
	it.set_id = set_id
	it.slot = slot
	it.item_level = maxi(1, item_level)
	it.base_stats = base_stats_for(slot, it.item_level)
	it.affixes = roll_affixes(Rarity.AFFIX_COUNT[Rarity.Tier.SET], it.item_level)
	it.name = "%s %s" % [def["name"], _base_name(slot)]
	return it


func base_stats_for(slot: int, ilvl: int) -> Dictionary:
	var l := float(ilvl)
	match slot:
		Item.Slot.WEAPON:
			return {"damage": 8.0 + l * 2.5}
		Item.Slot.CHEST:
			return {"armor": 6.0 + l * 2.2, "max_hp": 10.0 + l * 3.0}
		Item.Slot.HELM:
			return {"armor": 4.0 + l * 1.5}
		Item.Slot.GLOVES:
			return {"armor": 2.0 + l * 0.8, "attack_speed": 0.02}
		Item.Slot.BOOTS:
			return {"armor": 3.0 + l * 1.0, "move_speed": 0.03}
		Item.Slot.RING:
			return {"crit_chance": 0.02 + l * 0.001}
		Item.Slot.AMULET:
			return {"damage_pct": 0.04 + l * 0.003}
	return {}


func roll_affixes(count: int, ilvl: int) -> Dictionary:
	var out := {}
	var pool: Array = AFFIX_POOL.keys()
	for i in count:
		if pool.is_empty():
			break
		var idx := rng.randi_range(0, pool.size() - 1)
		var key: String = pool[idx]
		pool.remove_at(idx)
		var r: Array = AFFIX_POOL[key]
		var growth := 0.02 if PERCENT_AFFIXES.has(key) else 0.08
		var v: float = rng.randf_range(r[0], r[1]) * (1.0 + growth * float(ilvl - 1))
		out[key] = snappedf(v, 0.001)
	return out


func _base_name(slot: int) -> String:
	var names: Array = BASE_NAMES[slot]
	return names[rng.randi_range(0, names.size() - 1)]


func _make_name(slot: int, rarity: int) -> String:
	var base := _base_name(slot)
	var prefixes: Array = PREFIXES[rarity]
	if prefixes.is_empty():
		return base
	return "%s %s" % [prefixes[rng.randi_range(0, prefixes.size() - 1)], base]

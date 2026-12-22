class_name ItemSets
extends RefCounted
## Set item definitions. Wearing N pieces of one set unlocks every bonus
## whose threshold is <= N (bonuses stack).

const SETS := {
	"ashen_vanguard": {
		"name": "Ashen Vanguard",
		"pieces": [Item.Slot.HELM, Item.Slot.CHEST, Item.Slot.GLOVES, Item.Slot.BOOTS],
		"bonuses": {
			2: {"max_hp": 80.0, "armor": 20.0},
			4: {"damage_pct": 0.30, "life_on_hit": 4.0},
		},
	},
	"stormdancer": {
		"name": "Stormdancer",
		"pieces": [Item.Slot.WEAPON, Item.Slot.GLOVES, Item.Slot.BOOTS, Item.Slot.RING],
		"bonuses": {
			2: {"attack_speed": 0.15, "max_stamina": 30.0},
			4: {"crit_chance": 0.15, "crit_mult": 0.5, "move_speed": 0.10},
		},
	},
	"ember_lord": {
		"name": "Ember Lord's Regalia",
		"pieces": [Item.Slot.WEAPON, Item.Slot.CHEST, Item.Slot.AMULET, Item.Slot.RING],
		"bonuses": {
			2: {"damage": 12.0, "strength": 10.0},
			3: {"magic_find": 0.25},
			4: {"damage_pct": 0.50},
		},
	},
}


static func ids() -> Array:
	return SETS.keys()


static func display_name(set_id: String) -> String:
	return str(SETS.get(set_id, {}).get("name", set_id))


## equipped: Dictionary slot -> Item. Returns set_id -> piece count.
static func count_pieces(equipped: Dictionary) -> Dictionary:
	var counts := {}
	for s in equipped:
		var it: Item = equipped[s]
		if it != null and it.set_id != "":
			counts[it.set_id] = int(counts.get(it.set_id, 0)) + 1
	return counts


## Summed stat bonuses from all active set thresholds.
static func active_bonuses(equipped: Dictionary) -> Dictionary:
	var out := {}
	var counts := count_pieces(equipped)
	for set_id in counts:
		if not SETS.has(set_id):
			continue
		var bonuses: Dictionary = SETS[set_id]["bonuses"]
		for threshold in bonuses:
			if counts[set_id] >= int(threshold):
				var b: Dictionary = bonuses[threshold]
				for k in b:
					out[k] = float(out.get(k, 0.0)) + float(b[k])
	return out


## Human-readable lines for UI.
static func describe(set_id: String, worn: int) -> Array[String]:
	var lines: Array[String] = []
	if not SETS.has(set_id):
		return lines
	var def: Dictionary = SETS[set_id]
	lines.append("%s (%d/%d)" % [def["name"], worn, def["pieces"].size()])
	for threshold in def["bonuses"]:
		var parts: Array[String] = []
		var b: Dictionary = def["bonuses"][threshold]
		for k in b:
			parts.append(Item.format_stat(k, b[k]))
		var mark := "[x]" if worn >= int(threshold) else "[ ]"
		lines.append("  %s %d pc: %s" % [mark, threshold, ", ".join(parts)])
	return lines

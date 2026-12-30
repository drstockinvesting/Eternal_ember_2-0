class_name Loot
extends RefCounted
## Item database + generator. Items are plain Dictionaries so they save as JSON.

enum { COMMON, MAGIC, RARE, EPIC, LEGENDARY, SET }
const RARITY: Array[String] = ["Common", "Magic", "Rare", "Epic", "Legendary", "Set"]
const COLORS: Array[Color] = [Color("c9c4b8"), Color("5b9dff"), Color("ffd84a"), Color("b65cff"), Color("ff7a1f"), Color("3ddc84")]
const AFFIX_COUNT: Array[int] = [0, 1, 3, 4, 4, 3]
## A rarer tier is also a better one: with ROLL as narrow as it is, the worst of a tier beats the best of the tier below on the same floor.
const RARITY_MULT: Array[float] = [1.0, 1.1, 1.2, 1.32, 1.45, 1.32]      # a set piece is an Epic at heart: its strength is the set
const ROLL := Vector2(0.96, 1.04)          # luck in the damage or armour of one piece
const LEGENDARY_FROM := 10                 # there are none above this floor
## Per cent of drops, Common to Legendary, for a hero without Magic Find or style. Where a tier is left out, the others share its part.
const WEIGHTS: Array[float] = [70.0, 15.0, 10.0, 4.0, 1.0]       # sets have odds of their own: SET_SHARE
const SLOTS: Array[String] = ["weapon1", "weapon2", "helm", "chest", "gloves", "boots", "amulet", "ring"]
const SLOT_NAMES := {"weapon1": "Weapon I", "weapon2": "Weapon II", "helm": "Helm", "chest": "Chest", "gloves": "Gloves",
	"boots": "Boots", "amulet": "Amulet", "ring": "Ring", "weapon": "Weapon"}
const MAX_PLUS := 10

## stat -> [label, base roll, growth per item level (multiplicative for flat, 0 for %), is_percent]
const STATS := {
	"damage": ["Damage", 0.0, 0.0, false],
	"armor": ["Armor", 0.0, 0.0, false],
	"hp": ["Max Health", 14.0, 0.11, false],
	"dmg_pct": ["Damage", 0.07, 0.0, true],
	"crit": ["Critical Chance", 0.04, 0.0, true],
	"crit_dmg": ["Critical Damage", 0.14, 0.0, true],
	"haste": ["Attack Speed", 0.045, 0.0, true],
	"fire": ["Fire Damage", 0.12, 0.0, true],
	"skill_dmg": ["Skill Damage", 0.11, 0.0, true],
	"cdr": ["Cooldown Reduction", 0.05, 0.0, true],
	"lifesteal": ["Life Steal", 0.006, 0.0, true],
	"stamina": ["Stamina", 9.0, 0.02, false],
	"move": ["Move Speed", 0.035, 0.0, true],
	"gauge": ["Ember Gain", 0.1, 0.0, true],
	"magic_find": ["Magic Find", 0.09, 0.0, true],
	"armor_pct": ["Armor", 0.1, 0.0, true],
	"hp_pct": ["Max Health", 0.05, 0.0, true],
}
const POOLS := {
	"weapon": ["dmg_pct", "crit", "crit_dmg", "haste", "fire", "lifesteal", "skill_dmg", "gauge"],
	"helm": ["hp", "armor_pct", "cdr", "skill_dmg", "crit", "gauge", "magic_find"],
	"chest": ["hp", "hp_pct", "armor_pct", "fire", "stamina", "lifesteal"],
	"gloves": ["crit", "crit_dmg", "haste", "dmg_pct", "fire", "gauge"],
	"boots": ["move", "stamina", "hp", "armor_pct", "cdr", "magic_find"],
	"amulet": ["crit", "crit_dmg", "skill_dmg", "cdr", "lifesteal", "magic_find", "dmg_pct"],
	"ring": ["crit", "haste", "fire", "dmg_pct", "gauge", "hp", "magic_find"],
}
## Weapon class: which moveset it uses + which meshes it can roll.
const WEAPONS := {
	"sword": {"name": "Sword", "dmg": 11.0, "models": {"sword_1handed": ["Longsword", "Arming Sword", "Vigil Blade"], "axe_1handed": ["Hatchet", "War Axe"],
		"Skeleton_Blade": ["Bone Falchion", "Grave Cleaver"]}, "desc": "Balanced. Four-hit string, quick launcher."},
	"great": {"name": "Greatweapon", "dmg": 17.0, "models": {"sword_2handed": ["Claymore", "Zweihander"], "axe_2handed": ["Greataxe", "Executioner"],
		"sword_2handed_color": ["Royal Greatsword"]}, "desc": "Slow, vast arcs. Shatters poise, flings mobs."},
	"twin": {"name": "Twin Blades", "dmg": 7.6, "models": {"dagger": ["Twin Fangs", "Stiletto Pair", "Gutters"], "Skeleton_Axe": ["Ossuary Hooks"]},
		"desc": "Very fast. Rapid multi-hits, builds style quickly."},
}
## Chest armour class swaps the hero's visible body.
const ARMORS := {
	"plate": {"model": "Knight", "armor": 15.0, "bonus": ["hp", 10.0], "chest": ["Cuirass", "Plate"], "helm": ["Greathelm", "Sallet"], "gloves": ["Gauntlets"], "boots": ["Sabatons"]},
	"hide": {"model": "Barbarian", "armor": 11.0, "bonus": ["dmg_pct", 0.04], "chest": ["War Harness", "Hide Vest"], "helm": ["Horned Cap", "Beast Hood"], "gloves": ["Grips"], "boots": ["Treads"]},
	"leather": {"model": "Rogue_Hooded", "armor": 9.0, "bonus": ["crit", 0.03], "chest": ["Jerkin", "Shadowcloak"], "helm": ["Cowl", "Mask"], "gloves": ["Handwraps"], "boots": ["Softboots"]},
	"robe": {"model": "Mage", "armor": 7.0, "bonus": ["skill_dmg", 0.07], "chest": ["Vestment", "Robe"], "helm": ["Circlet", "Pointed Hat"], "gloves": ["Wraps"], "boots": ["Sandals"]},
}
const JEWELS := {"amulet": ["Pendant", "Reliquary", "Locket"], "ring": ["Band", "Signet", "Loop"]}
const SLOT_ARMOR := {"helm": 0.7, "chest": 1.25, "gloves": 0.5, "boots": 0.55}
const PREFIX: Array[String] = ["Smouldering", "Ashen", "Grim", "Forsaken", "Gilded", "Vicious", "Hallowed", "Dread", "Kindled", "Umbral", "Savage", "Pale", "Sovereign", "Cruel"]
const SUFFIX: Array[String] = ["of Cinders", "of the Wake", "of Ruin", "of the Long Night", "of Thorns", "of the Pyre", "of Echoes", "of the Fallen King", "of Hunger", "of the Vigil"]

const POWERS := {
	"chain": {"name": "Stormcaller", "slots": ["weapon", "gloves", "amulet"], "desc": "Critical hits arc lightning to 3 nearby foes for 45% damage."},
	"dodge_nova": {"name": "Afterimage", "slots": ["boots", "chest"], "desc": "Perfect dodges detonate your afterimage for 220% damage."},
	"corpse": {"name": "Pyremaker", "slots": ["weapon", "helm", "ring"], "desc": "Slain foes have a 35% chance to explode for 150% damage."},
	"wave": {"name": "Horizon", "slots": ["weapon"], "desc": "Combo finishers release a travelling blade of fire (120% damage)."},
	"parry_heal": {"name": "Unbroken Oath", "slots": ["chest", "gloves", "ring"], "desc": "Perfect guards restore 12% health and 15 Ember."},
	"undying": {"name": "Last Coal", "slots": ["chest", "amulet", "helm"], "desc": "Once per floor, a killing blow leaves you at 35% health instead."},
	"berserk": {"name": "Red Hunger", "slots": ["ring", "gloves", "amulet"], "desc": "Deal up to 50% more damage the lower your health falls."},
	"gravity": {"name": "Event Horizon", "slots": ["weapon", "ring"], "desc": "Launchers drag every foe within 7m into the air with their target."},
	"swap": {"name": "Turncoat", "slots": ["boots", "gloves"], "desc": "Swapping weapons mid-combo empowers your next hit by 90%."},
}
## 2, 4, 5 = what the player reads. two = stats from two pieces on; the rest acts in play, mostly in actors/player.gd.
const SETS := {
	"vanguard": {"name": "Ashen Vanguard", "class": "plate", "two": {"armor_pct": 0.25, "hp_pct": 0.12},
		2: "+25% Armor, +12% Health",
		4: "Perfect guards erupt in a 250% fire nova and your next hit deals double damage.",
		5: "The window for a perfect guard is 50% longer, and blocked blows cost no health."},
	"storm": {"name": "Stormdancer", "class": "leather", "two": {"haste": 0.12, "crit": 0.08},
		2: "+12% Attack Speed, +8% Crit",
		4: "Perfect dodges grant 5s of guaranteed crits.",
		5: "While they last, dodging costs no stamina and each kill adds 1.5s, up to 10s."},
	"cinder": {"name": "Cinderlord", "class": "robe", "two": {"fire": 0.35, "skill_dmg": 0.20},
		2: "+35% Fire Damage, +20% Skill Damage",
		4: "Burning foes explode on death. Ember gauge fills 50% faster.",
		5: "Ember lasts 15s instead of 10, and unleashing it burns every foe within 8m for 300% damage."},
	"warlord": {"name": "Pit Warlord", "class": "hide", "two": {"dmg_pct": 0.15, "lifesteal": 0.03},
		2: "+15% Damage, +3% Life Steal",
		4: "Kills grant +6% damage for 8s, stacking 10 times.",
		5: "At 10 stacks you take 25% less damage and cannot be staggered."},
	"grave": {"name": "Gravewalker", "class": "plate", "two": {"hp_pct": 0.15},
		2: "+15% Health. Room hazards hurt you 25% less.",
		4: "Room hazards cannot hold, slow or stagger you.",
		5: "In a hazard room, and for 20s after, foes hurt you 20% less and you regain 1% health a second."},
	"glass": {"name": "Stormglass", "class": "robe", "two": {"skill_dmg": 0.20, "cdr": 0.10},
		2: "+20% Skill Damage, +10% Cooldown Reduction",
		4: "Foes in a hazard room lose 2% of their health a second.",
		5: "Harm from a room hazard or a perfect dodge charges you, once every 6s: your next skill deals double damage and strikes up to 4 foes with lightning for 150%."},
	"sky": {"name": "Skybreaker", "class": "hide", "two": {"crit_dmg": 0.25, "haste": 0.10},
		2: "+25% Critical Damage, +10% Attack Speed",
		4: "Your hits in the air deal 40% more damage.",
		5: "Plunges send out a 250% shockwave, with 25% more for each hit you landed in the air before it, up to 10."},
	"dusk": {"name": "Duskblade", "class": "leather", "two": {"dmg_pct": 0.10, "crit": 0.08},
		2: "+10% Damage, +8% Crit",
		4: "+5% damage per style rank, up to 35% at SSS.",
		5: "Getting hit no longer lowers your style. Reaching rank S or higher readies both skills, once every 10s."},
}
const SET_TIERS: Array[int] = [2, 4, 5]
const SET_FROM := 20            # no set gear above this floor
const SET_SHARE := 0.06         # of all drops from there on, whatever the magic find
const SET_LEAN := 0.5           # of set drops belong to the set worn most, and as many of those fill a slot it lacks
const SET_SLOTS: Array[String] = ["helm", "chest", "gloves", "boots", "amulet"]


static func roll_rarity(rng: RandomNumberGenerator, magic_find := 0.0, floor_rarity := 0, ilvl := 1) -> int:
	if ilvl >= SET_FROM and rng.randf() < SET_SHARE: return SET
	var w: Array[float] = []
	var total := 0.0
	for i in WEIGHTS.size():
		var v: float = 0.0 if i < floor_rarity or (i == LEGENDARY and ilvl < LEGENDARY_FROM) else WEIGHTS[i] * (1.0 if i == 0 else 1.0 + magic_find * (1.0 + 0.35 * i))
		w.append(v)
		total += v
	var r := rng.randf() * total
	for i in w.size():
		r -= w[i]
		if r < 0.0:
			return i
	return floor_rarity


## `worn` = {"set", "missing"} of the set the hero wears most of (Game.worn_set): set drops lean toward it.
static func generate(rng: RandomNumberGenerator, ilvl: int, rarity := -1, slot := "", magic_find := 0.0, worn := {}) -> Dictionary:
	if rarity < 0:
		rarity = roll_rarity(rng, magic_find, 0, ilvl)
	var set_id := ""
	if rarity == SET:
		set_id = worn.set if not worn.is_empty() and rng.randf() < SET_LEAN else SETS.keys()[rng.randi() % SETS.size()]
		if slot == "" and set_id == worn.get("set") and not worn.missing.is_empty() and rng.randf() < SET_LEAN:
			slot = worn.missing[rng.randi() % worn.missing.size()]
	if slot == "":
		slot = "weapon" if rng.randf() < 0.26 else ["helm", "chest", "gloves", "boots", "amulet", "ring"][rng.randi() % 6]
	if rarity == SET and not slot in SET_SLOTS:
		slot = SET_SLOTS[rng.randi() % SET_SLOTS.size()]
	var it := {"uid": "%x%x" % [rng.randi(), rng.randi()], "slot": slot, "rarity": rarity, "ilvl": ilvl, "plus": 0, "cls": "", "model": "",
		"base": {}, "affixes": [], "power": "", "set": set_id, "name": "", "fav": false}
	var mult: float = RARITY_MULT[rarity]
	var base_name := ""
	match slot:
		"weapon":
			it.cls = WEAPONS.keys()[rng.randi() % WEAPONS.size()]
			var w: Dictionary = WEAPONS[it.cls]
			it.model = w.models.keys()[rng.randi() % w.models.size()]
			base_name = w.models[it.model][rng.randi() % w.models[it.model].size()]
			it.base["damage"] = snappedf(w.dmg * pow(1.13, ilvl - 1) * mult * rng.randf_range(ROLL.x, ROLL.y), 0.1)
		"amulet":
			base_name = JEWELS.amulet[rng.randi() % 3]
			it.base["hp"] = _roll("hp", ilvl, rng, mult)
		"ring":
			base_name = JEWELS.ring[rng.randi() % 3]
			it.base["dmg_pct"] = _roll("dmg_pct", ilvl, rng, mult)
		_:
			it.cls = ARMORS.keys()[rng.randi() % ARMORS.size()]
	if rarity == SET and slot != "amulet": it.cls = SETS[set_id]["class"]
	if slot in SLOT_ARMOR:
		var a: Dictionary = ARMORS[it.cls]
		it.model = a.model
		base_name = a[slot][rng.randi() % a[slot].size()]
		it.base["armor"] = roundf(a.armor * SLOT_ARMOR[slot] * pow(1.11, ilvl - 1) * mult * rng.randf_range(ROLL.x, ROLL.y))
		if slot == "chest":
			it.base[a.bonus[0]] = a.bonus[1]
	# Affixes: no duplicates
	var pool: Array = POOLS[slot].duplicate()
	for i in AFFIX_COUNT[rarity]:
		if pool.is_empty():
			break
		var s: String = pool.pop_at(rng.randi() % pool.size())
		it.affixes.append([s, _roll(s, ilvl, rng, mult)])
	if rarity == LEGENDARY:
		var fits := POWERS.keys().filter(func(k: String) -> bool: return slot in POWERS[k].slots)
		it.power = fits[rng.randi() % fits.size()]
	match rarity:
		COMMON: it.name = base_name
		MAGIC: it.name = "%s %s" % [PREFIX[rng.randi() % PREFIX.size()], base_name]
		RARE, EPIC: it.name = "%s %s %s" % [PREFIX[rng.randi() % PREFIX.size()], base_name, SUFFIX[rng.randi() % SUFFIX.size()]]
		LEGENDARY: it.name = "%s, %s" % [POWERS[it.power].name, base_name]
		SET: it.name = "%s's %s" % [SETS[it.set].name, base_name]
	return it


static func _roll(stat: String, ilvl: int, rng: RandomNumberGenerator, mult: float) -> float:
	var d: Array = STATS[stat]
	var v: float = d[1] * rng.randf_range(0.7, 1.15) * mult
	if d[3]:
		return snappedf(v * (1.0 + minf(ilvl, 30) * 0.015), 0.001)
	return roundf(v * pow(1.0 + d[2], ilvl - 1))


## +N upgrades scale base stats 9% and affixes 3% per level.
static func item_stats(it: Dictionary) -> Dictionary:
	var out := {}
	for k: String in it.base:
		out[k] = out.get(k, 0.0) + it.base[k] * (1.0 + 0.09 * it.plus)
	for a: Array in it.affixes:
		out[a[0]] = out.get(a[0], 0.0) + a[1] * (1.0 + 0.03 * it.plus)
	return out


## Which picture in assets/gear shows this item (made by tools/make_gear_art.gd). Helms and jewels differ by their
## name, which every saved item already carries.
static func art_id(it: Dictionary) -> String:
	match it.slot:
		"weapon": return "weapon_" + it.model
		"chest", "gloves", "boots": return "%s_%s" % [it.slot, it.cls]
	var kinds: Array = ARMORS[it.cls].helm if it.slot == "helm" else JEWELS[it.slot]
	for k: String in kinds:
		if it.name.contains(k): return "%s_%s" % [it.slot, k.to_snake_case()]
	return "%s_%s" % [it.slot, kinds[0].to_snake_case()]


static func upgrade_cost(it: Dictionary) -> Dictionary:
	var p: int = it.plus
	return {"embers": int(60 * pow(1.12, it.ilvl) * pow(1.42, p) * (1.0 + it.rarity * 0.18)), "shards": 2 + p * 2 + int(it.rarity)}


static func reroll_cost(it: Dictionary) -> Dictionary:
	return {"embers": int(150 * pow(1.12, it.ilvl) * (1.0 + it.rarity * 0.3)), "shards": 6 + 3 * int(it.rarity)}


static func salvage_value(it: Dictionary) -> int:
	return [1, 2, 4, 8, 16, 16][it.rarity] + int(it.plus) * 2


## What an item says it is: its tier, or that it is only what the prince had with him.
static func label(it: Dictionary) -> String: return "Hunting Gear" if it.get("gear", "") == "hunting" else RARITY[it.rarity]


## Rough single-number power used for "better?" arrows and auto-salvage decisions.
static func score(it: Dictionary) -> float:
	if it.is_empty():
		return 0.0
	var s := 0.0
	var st := item_stats(it)
	for k: String in st:
		match k:
			"damage": s += st[k] * (11.0 / WEAPONS[it.cls].dmg) * 6.0
			"armor": s += st[k] * 1.2
			"hp": s += st[k] * 0.5
			"stamina": s += st[k] * 0.4
			_: s += st[k] * 130.0 * pow(1.08, it.ilvl) * (3.0 if k in ["crit", "haste", "lifesteal"] else 1.0)
	if it.power != "" or it.set != "":
		s *= 1.2
	return s


## Large amounts as people read them: 98765, 123.4k, 5.2M, 1.3B, 7.0T. Deep floors deal in billions.
static func short(n: float) -> String:
	if absf(n) < 100000.0: return str(roundi(n))
	for u: Array in [[1e12, "T"], [1e9, "B"], [1e6, "M"]]:
		if absf(n) >= u[0]: return "%.1f%s" % [n / u[0], u[1]]
	return "%.1fk" % (n / 1000.0)


static func fmt(stat: String, v: float) -> String:
	return ("+%.1f%% %s" % [v * 100.0, STATS[stat][0]]) if STATS[stat][3] else ("+%s %s" % [short(v), STATS[stat][0]])

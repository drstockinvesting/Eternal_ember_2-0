class_name Progression
extends RefCounted
## XP, levels and attribute points.

signal leveled_up(new_level: int)

const POINTS_PER_LEVEL := 3
const MAX_LEVEL := 60
const ATTRIBUTES := ["strength", "dexterity", "vitality"]

var level := 1
var xp := 0
var unspent_points := 0
var attributes := {"strength": 5, "dexterity": 5, "vitality": 5}


static func xp_to_next(lvl: int) -> int:
	return int(round(100.0 * pow(float(lvl), 1.5)))


## Adds XP and returns how many levels were gained.
func add_xp(amount: int) -> int:
	if level >= MAX_LEVEL or amount <= 0:
		return 0
	xp += amount
	var gained := 0
	while level < MAX_LEVEL and xp >= xp_to_next(level):
		xp -= xp_to_next(level)
		level += 1
		unspent_points += POINTS_PER_LEVEL
		gained += 1
		leveled_up.emit(level)
	if level >= MAX_LEVEL:
		xp = 0
	return gained


func spend_point(attr: String) -> bool:
	if unspent_points <= 0 or not ATTRIBUTES.has(attr):
		return false
	attributes[attr] = int(attributes[attr]) + 1
	unspent_points -= 1
	return true


func to_dict() -> Dictionary:
	return {"level": level, "xp": xp, "unspent_points": unspent_points, "attributes": attributes}


static func from_dict(d: Dictionary) -> Progression:
	var p := Progression.new()
	p.level = int(d.get("level", 1))
	p.xp = int(d.get("xp", 0))
	p.unspent_points = int(d.get("unspent_points", 0))
	var a: Dictionary = d.get("attributes", {})
	for k in ATTRIBUTES:
		p.attributes[k] = int(a.get(k, 5))
	return p

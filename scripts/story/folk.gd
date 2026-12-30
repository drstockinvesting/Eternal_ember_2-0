class_name Folk
extends RefCounted
## How the people of the story look: the game's own figures, dressed for the part.
## off = parts taken off, wear = [bone, piece], dye = colour over cloth and leather.

const LOOKS := {
	"boy": {"model": "Mage", "hair": Color(0.3, 0.27, 0.235), "off": ["helmet", "cape"], "dye": Color(1.15, 0.74, 0.4, 0.92), "size": 0.82},
	"girl": {"model": "Mage", "hair": Color(0.41, 0.3, 0.245), "off": ["helmet", "cape"], "dye": Color(0.42, 0.66, 1.05, 0.9), "wear": [["hips", "skirt_blue"], ["chest", "braid"]], "size": 0.8},
	"mother": {"model": "Mage", "hair": Color(0.34, 0.28, 0.24), "off": ["helmet", "cape"], "dye": Color(1.05, 0.62, 0.26, 0.88), "wear": [["hips", "skirt_ochre"]], "size": 0.95},
	"woodcutter": {"model": "Barbarian", "off": ["helmet", "cape"], "weapon": "axe_1handed", "size": 1.02},
	"farmer": {"model": "Rogue_Hooded", "off": ["cape"], "dye": Color(0.85, 0.7, 0.42, 0.85), "size": 0.96},
	"child": {"model": "Mage", "hair": Color(0.45, 0.42, 0.34), "off": ["helmet", "cape"], "dye": Color(0.6, 0.86, 0.36, 0.88), "size": 0.62},
	"prince": {"model": "Rogue_Hooded", "off": ["cape"], "dye": Color(1.1, 0.62, 0.3, 0.92)},
	"captain": {"model": "Knight", "off": [], "weapon": "sword_1handed", "left": "Skeleton_Shield_Large_A", "size": 1.04},
	"hunter": {"model": "Rogue_Hooded", "off": [], "weapon": "Skeleton_Crossbow", "size": 0.98},
	"townsman": {"model": "Barbarian", "hair": Color(0.28, 0.26, 0.24), "off": ["helmet", "cape"], "dye": Color(0.6, 0.6, 0.72, 0.7), "weapon": "axe_2handed", "size": 1.0},
}


## Dresses a figure that has already been given its model (the player's own, for the boy).
static func dress(m: ActorModel, who: String) -> void:
	var l: Dictionary = LOOKS[who]
	if l.has("hair"): m.hair(l.hair)
	for p: String in l.off: m.strip(p)
	for w: Array in l.get("wear", []): m.wear(w[0], w[1])
	m.scale = Vector3.ONE * l.size


static func make(who: String, clip := "Idle") -> ActorModel:
	var l: Dictionary = LOOKS[who]
	var m := ActorModel.new()
	m.dye = l.get("dye", m.dye)
	m.setup(l.model)
	m.equip(l.get("weapon", ""))
	m.equip(l.get("left", ""), true)
	dress(m, who)
	m.loop(clip)
	m.anim.advance(randf() * 2.0)
	return m

class_name Looks
extends RefCounted
## The ten looks of the tower, and which floors wear them. The pieces they name are baked by tools/bake_art.gd and tools/bake_looks.gd.
## Each region has ten floors: the first five whole, the last five in ruins. The Shattered Heart is the finale. From the second region on, the first
## floor of each is a refuge that wears a look of its own (refuges.gd).

const SPAN := 10            # floors per region
const TOP := 100            # past this, the ruined regions go round again

## What a look has unless it says otherwise.
const DEFAULTS := {
	"wall": "ashlar", "floor": "floor_flag", "path": "floor_dirt", "grates": true,       # floor: rooms, path: corridors
	"moss": Color(0.2, 0.2, 0.15, 0.5), "wet": 0.0, "dirt": 1.0, "snow": Color(1, 1, 1, 0),   # growth low on walls and over floors, puddles, earth, snow
	"torch": Color(1.0, 0.58, 0.22), "sconce": "torch_mounted", "flame": 1.1, "cold": 0.0,      # cold = 1 burns in the torch's own colour, without the orange
	"hang": "banner_blue", "breakables": ["barrel_large", "crates_stacked", "box_large", "keg_decorated", "box_stacked"], "debris": Color(0.5, 0.33, 0.18),
	"landmark": "", "mark_light": 0.0, "bits": [], "carpet": "",      # bits: [mesh, chance per tile]
	"unlit": false, "day": false,                               # no fires beside the stairs; open to the sky
	"storm": 0.0,                                            # rain, wind and lightning over roofless halls (world/storm.gd)
	"ruined": false, "ruin_walls": 0.0, "broken": 0.0, "rubble": "bits_rubble",     # share of wall panels and of free-standing pillars that are broken
}

## "ruin" = what changes in the upper half of a region.
const ALL: Array[Dictionary] = [
	{"id": "crypt", "name": "The Hollow Crypt", "wall": "ashlar", "moss": Color(0.2, 0.215, 0.15, 0.6), "wet": 0.5, "fog": Color(0.012, 0.017, 0.032), "ambient": Color(0.46, 0.47, 0.54), "sun": Color(0.72, 0.79, 0.95), "torch": Color(1.0, 0.58, 0.22), "hang": "banner_blue", "tint": Color(0.96, 0.96, 1.0),
		"breakables": ["urn_clay", "barrel_large", "urn_tall", "box_large"], "landmark": "mark_tomb", "mark_light": 1.6,
		"ruin": {"fog": Color(0.014, 0.022, 0.012), "ambient": Color(0.4, 0.43, 0.38), "sun": Color(0.66, 0.78, 0.6), "torch": Color(0.72, 0.9, 0.28), "cold": 0.8, "tint": Color(0.7, 0.73, 0.66), "moss": Color(0.15, 0.21, 0.08, 0.95), "wet": 0.8, "hang": "hang_torn_blue"}},
	{"id": "cinder", "name": "The Cinder Halls", "wall": "brick", "moss": Color(0.12, 0.1, 0.095, 0.8), "fog": Color(0.045, 0.014, 0.006), "ambient": Color(0.55, 0.47, 0.44), "sun": Color(1.0, 0.82, 0.7), "torch": Color(1.0, 0.42, 0.12), "hang": "banner_red", "tint": Color(1.0, 0.92, 0.87),
		"breakables": ["coal_crate", "barrel_large", "keg_decorated", "crates_stacked"], "landmark": "mark_forge", "mark_light": 4.0,
		"ruin": {"fog": Color(0.02, 0.018, 0.017), "ambient": Color(0.46, 0.44, 0.43), "sun": Color(0.88, 0.84, 0.8), "torch": Color(0.95, 0.84, 0.7), "cold": 0.9, "tint": Color(0.64, 0.61, 0.6), "moss": Color(0.19, 0.185, 0.18, 1.0), "snow": Color(0.3, 0.29, 0.285, 0.7), "hang": "hang_torn_red"}},
	{"id": "ossuary", "name": "The Frozen Ossuary", "wall": "ossuary", "moss": Color(0.5, 0.58, 0.68, 0.7), "wet": 0.9, "dirt": 0.35, "snow": Color(0.46, 0.53, 0.62, 0.6), "fog": Color(0.016, 0.028, 0.05), "ambient": Color(0.46, 0.52, 0.62), "sun": Color(0.74, 0.86, 1.0), "torch": Color(0.42, 0.72, 1.0), "cold": 1.0, "hang": "hang_icicles", "tint": Color(0.86, 0.95, 1.08),
		"breakables": ["bone_heap", "ice_block", "urn_tall"], "debris": Color(0.7, 0.75, 0.8), "landmark": "mark_ice", "mark_light": 2.4, "bits": [["bits_bones", 0.1]],
		"ruin": {"fog": Color(0.006, 0.026, 0.03), "ambient": Color(0.36, 0.46, 0.5), "sun": Color(0.6, 0.86, 0.88), "torch": Color(0.3, 1.0, 0.82), "tint": Color(0.62, 0.72, 0.78), "snow": Color(0.44, 0.55, 0.6, 1.0)}},
	{"id": "vault", "name": "The Drowned Vault", "wall": "rock", "moss": Color(0.17, 0.225, 0.16, 0.85), "wet": 1.0, "fog": Color(0.006, 0.026, 0.026), "ambient": Color(0.43, 0.5, 0.49), "sun": Color(0.6, 0.92, 0.9), "torch": Color(0.4, 0.95, 0.6), "hang": "banner_green", "tint": Color(0.92, 1.0, 0.98),
		"breakables": ["amphora", "barrel_large", "coral", "keg_decorated"], "landmark": "mark_anchor", "mark_light": 2.0, "bits": [["bits_shells", 0.08]],
		"ruin": {"fog": Color(0.004, 0.012, 0.034), "ambient": Color(0.35, 0.41, 0.52), "sun": Color(0.5, 0.7, 1.0), "torch": Color(0.28, 0.52, 1.0), "cold": 0.9, "tint": Color(0.68, 0.78, 0.84), "moss": Color(0.1, 0.2, 0.16, 1.0), "hang": "hang_torn_green"}},
	{"id": "library", "name": "The Starless Library", "wall": "shelf", "floor": "floor_planks", "path": "floor_planks", "grates": false, "moss": Color(0.1, 0.09, 0.1, 0.5), "dirt": 0.25, "fog": Color(0.008, 0.01, 0.034), "ambient": Color(0.52, 0.56, 0.8), "sun": Color(0.6, 0.7, 1.0), "torch": Color(1.0, 0.74, 0.4), "sconce": "sconce_candles", "flame": 0.5, "hang": "hang_ladder", "tint": Color(0.94, 0.93, 1.0),
		"breakables": ["book_stack", "lectern", "box_large"], "debris": Color(0.6, 0.52, 0.4), "landmark": "mark_orrery", "mark_light": 2.6, "bits": [["bits_books", 0.13]],
		"ruin": {"fog": Color(0.012, 0.006, 0.026), "ambient": Color(0.62, 0.62, 0.86), "sun": Color(0.66, 0.66, 1.0), "torch": Color(0.55, 0.62, 1.0), "cold": 1.0, "tint": Color(0.8, 0.79, 0.88), "dirt": 0.7, "moss": Color(0.09, 0.09, 0.1, 0.7), "rubble": "bits_boards"}},
	{"id": "abyss", "name": "The Pale Abyss", "wall": "ashlar", "moss": Color(0.2, 0.15, 0.17, 0.7), "wet": 0.7, "fog": Color(0.024, 0.01, 0.038), "ambient": Color(0.47, 0.45, 0.54), "sun": Color(0.8, 0.72, 1.0), "torch": Color(0.7, 0.36, 1.0), "hang": "banner_patternC_white", "tint": Color(0.97, 0.93, 1.0),
		"breakables": ["crystal_pale", "urn_tall", "crystal_pale", "box_stacked"], "debris": Color(0.6, 0.5, 0.8), "landmark": "mark_gate", "mark_light": 2.6,
		"ruin": {"fog": Color(0.024, 0.014, 0.022), "ambient": Color(0.44, 0.41, 0.45), "sun": Color(0.92, 0.78, 0.88), "torch": Color(0.95, 0.56, 0.8), "cold": 1.0, "tint": Color(0.7, 0.68, 0.72), "moss": Color(0.12, 0.1, 0.13, 1.0), "hang": "hang_torn_white"}},
	{"id": "roots", "name": "The Rootworks", "wall": "roots", "floor": "floor_dirt", "grates": false, "moss": Color(0.13, 0.17, 0.085, 1.0), "wet": 0.25, "fog": Color(0.014, 0.018, 0.006), "ambient": Color(0.46, 0.48, 0.38), "sun": Color(0.82, 0.92, 0.68), "torch": Color(1.0, 0.64, 0.2), "sconce": "sconce_fungus", "flame": 0.0, "hang": "hang_fungi", "tint": Color(0.96, 0.95, 0.84),
		"breakables": ["fungus_pod", "toadstools", "crates_stacked"], "debris": Color(0.75, 0.5, 0.2), "landmark": "mark_tree", "mark_light": 3.4, "bits": [["bits_roots", 0.2]],
		"ruin": {"fog": Color(0.018, 0.012, 0.012), "ambient": Color(0.42, 0.39, 0.38), "sun": Color(0.82, 0.7, 0.64), "torch": Color(1.0, 0.44, 0.24), "tint": Color(0.7, 0.64, 0.6), "moss": Color(0.12, 0.09, 0.08, 1.0)}},
	{"id": "court", "name": "The Gilded Court", "wall": "court", "floor": "floor_marble", "path": "floor_marble", "grates": false, "moss": Color(0.2, 0.17, 0.13, 0.35), "wet": 0.2, "dirt": 0.35, "fog": Color(0.026, 0.017, 0.012), "ambient": Color(0.52, 0.48, 0.45), "sun": Color(1.0, 0.9, 0.74), "torch": Color(1.0, 0.7, 0.34), "sconce": "sconce_gold", "flame": 0.75, "hang": "hang_royal", "tint": Color(0.68, 0.64, 0.59),
		"breakables": ["vase_gold", "chair_gilt", "vase_gold", "keg_decorated"], "debris": Color(0.9, 0.75, 0.45), "landmark": "mark_king", "mark_light": 2.0, "bits": [["bits_gold", 0.07]], "carpet": "carpet",
		"ruin": {"fog": Color(0.008, 0.011, 0.026), "ambient": Color(0.38, 0.41, 0.5), "sun": Color(0.62, 0.74, 1.0), "torch": Color(0.62, 0.74, 1.0), "cold": 1.0, "tint": Color(0.47, 0.49, 0.55), "dirt": 1.0, "moss": Color(0.12, 0.13, 0.12, 0.9), "landmark": "mark_king_broken", "carpet": "carpet_torn"}},
	{"id": "storm", "name": "The Storm Stair", "wall": "storm", "moss": Color(0.17, 0.2, 0.2, 0.5), "wet": 1.0, "fog": Color(0.13, 0.165, 0.215), "ambient": Color(0.62, 0.68, 0.8), "sun": Color(0.7, 0.8, 1.0), "torch": Color(1.0, 0.8, 0.46), "hang": "hang_torn_grey", "tint": Color(0.86, 0.92, 1.0),
		"breakables": ["slates", "barrel_large", "storm_lamps", "slates"], "debris": Color(0.5, 0.56, 0.64), "landmark": "mark_rod", "mark_light": 2.4, "bits": [["bits_rubble", 0.06]], "storm": 1.0,
		"ruin": {"fog": Color(0.098, 0.1, 0.155), "ambient": Color(0.58, 0.6, 0.76), "sun": Color(0.62, 0.66, 1.0), "torch": Color(0.62, 0.72, 1.0), "cold": 1.0, "tint": Color(0.66, 0.7, 0.8), "storm": 1.8}},
	{"id": "heart", "name": "The Shattered Heart", "wall": "glass", "floor": "floor_glass", "path": "floor_glass", "grates": false, "moss": Color(0.09, 0.075, 0.075, 0.6), "dirt": 0.15, "fog": Color(0.03, 0.007, 0.004), "ambient": Color(0.72, 0.62, 0.68), "sun": Color(1.0, 0.85, 0.95), "torch": Color(1.0, 0.4, 0.1), "sconce": "sconce_shard", "flame": 0.0, "hang": "hang_shards", "tint": Color(1.0, 1.0, 1.0),
		"breakables": ["shard_cluster", "ember_stone"], "debris": Color(1.0, 0.45, 0.15), "landmark": "mark_ember", "mark_light": 5.0, "bits": [["bits_shards", 0.14]]},
]
const RUIN := {"ruined": true, "ruin_walls": 0.4, "broken": 0.6}       # the same for every region
const RUBBLE := 0.16        # chance per tile of a ruined room

static var _made := {}


## Which of ALL a floor wears.
static func index(level: int) -> int:
	if level <= TOP: return int((level - 1) / float(SPAN))
	return int((level - TOP - 1) / float(SPAN)) % (ALL.size() - 1)


static func ruined(level: int) -> bool:
	return index(level) < ALL.size() - 1 and (level > TOP or (level - 1) % SPAN >= SPAN / 2)


## Everything World needs to build a floor. Shared, so never change what it returns.
static func theme(level: int) -> Dictionary:
	var key := [index(level), ruined(level)]
	if not _made.has(key): _made[key] = make(ALL[key[0]], key[1])
	return _made[key]


static func make(look: Dictionary, ruin := false) -> Dictionary:
	var t := DEFAULTS.duplicate()
	t.merge(look, true)
	if ruin:
		t.merge(RUIN, true)
		t.merge(look.get("ruin", {}), true)
		t["bits"] = (t.bits as Array) + [[t.rubble, RUBBLE]]
	t.erase("ruin")
	return t


## First floor to fight on of a look by its id, or of its ruined version. 0 if there is no such look.
static func first_floor(id: String, ruin := false) -> int:
	for n in range(1, TOP + 1):
		if not Refuges.has(n) and ALL[index(n)].id == id and (ruined(n) == ruin or index(n) == ALL.size() - 1): return n
	return 0


## "Floor 12", or in the upper half of a region "Floor 18, in ruins".
static func floor_line(level: int) -> String:
	return "Floor %d%s" % [level, ", in ruins" if ruined(level) else ""]

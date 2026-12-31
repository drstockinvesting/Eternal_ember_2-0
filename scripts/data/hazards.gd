class_name Hazards
extends RefCounted
## Room-wide hazards: what each one is, and which rooms of a floor get them. How they behave is in world/room_hazard.gd.
## Every loss is a share of maximum health, so a hazard means as much on floor 90 as on floor 11.

const FROM := 11            # first floor with hazards
const FULL := 80            # floor where they stop getting more common
const LINKED_FROM := 40     # one switch or Keeper may hold two or three rooms
const PAIRS_FROM := 61      # a room may have two effects at once

## mode = look in shaders/hazard.gdshader. hint = what to do about it.
const EFFECTS := {
	"fire": {"name": "Burning Vents", "keeper": "Keeper of the Vents", "from": 11, "mode": 0, "color": Color(1.0, 0.42, 0.1), "hint": "Step off the vents before they erupt"},
	"poison": {"name": "Poison Gas", "keeper": "Keeper of the Gas", "from": 11, "mode": 1, "color": Color(0.45, 0.85, 0.2), "hint": "Breathe in the pockets of clean air"},
	"lightning": {"name": "Storm-Struck", "keeper": "Keeper of the Storm", "from": 11, "mode": 2, "color": Color(0.5, 0.72, 1.0), "hint": "Leave the marks. Lightning hurts foes too"},
	"shadow": {"name": "Living Dark", "keeper": "Keeper of the Dark", "from": 11, "mode": 3, "color": Color(0.62, 0.45, 0.95), "hint": "Stay near the torches"},
	"frost": {"name": "Killing Frost", "keeper": "Keeper of the Frost", "from": 30, "mode": 4, "color": Color(0.6, 0.9, 1.0), "hint": "Keep moving or freeze"},
	"blood": {"name": "Blood Tithe", "keeper": "Keeper of the Tithe", "from": 30, "mode": 5, "color": Color(0.9, 0.12, 0.16), "hint": "It drains you. Kills give some back"},
	"hands": {"name": "Grave Hands", "keeper": "Keeper of the Graves", "from": 50, "mode": 6, "color": Color(0.72, 0.78, 0.5), "hint": "Dodge or jump to break free"},
	"water": {"name": "Rising Water", "keeper": "Keeper of the Flood", "from": 50, "mode": 7, "color": Color(0.2, 0.62, 0.72), "hint": "It slows you more as it climbs"},
}
const ENDS := {
	"switch": "Find its switch in another room",
	"keeper": "Slay its Keeper, marked on the map",
	"braziers": "Light the three braziers inside",
}
## Pairs that ask for opposite things at once, or whose safe spots would not overlap.
const CLASH: Array = [["poison", "shadow"], ["frost", "hands"], ["frost", "water"], ["blood", "shadow"], ["blood", "poison"]]


## The hazard a region is known for: every floor of it has one room of it at least, whatever "from" says. Those in the refuge below warn of it (refuges.gd).
const HOME := {"cinder": "fire", "ossuary": "frost", "storm": "lightning"}

static var only := ""       # tests/play.gd: every hazard room gets this effect


static func count(level: int) -> int:
	if level < FROM: return 0
	return roundi(lerpf(2.0, 6.0, clampf((level - FROM) / float(FULL - FROM), 0.0, 1.0)))


static func clash(a: String, b: String) -> bool:
	return a == b or [a, b] in CLASH or [b, a] in CLASH


## Adds "hazards" to a floor layout: [{effects, rooms, end, source}]. Has dice of its own, so the layout itself never changes.
## Sources are laid out so that they can be reached in list order without ever crossing a room that is still dangerous.
static func plan(layout: Dictionary) -> void:
	var level: int = layout.level
	var out: Array[Dictionary] = []
	layout["hazards"] = out
	var left := count(level)
	if left == 0: return
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([layout.seed, "hazards"])
	var rooms: Array = layout.rooms
	var pool: Array[int] = []
	for r: Dictionary in rooms:
		if r.type == "combat": pool.append(r.id)
	_shuffle(pool, rng)
	var kinds := []
	var last := ""
	while left > 0 and not pool.is_empty():
		var n := 1
		if level >= LINKED_FROM and left > 1 and rng.randf() < 0.5: n = 3 if left > 2 and rng.randf() < 0.4 else 2
		n = mini(n, pool.size())
		if kinds.is_empty():                       # every effect once before any comes back
			kinds = EFFECTS.keys().filter(func(k: String) -> bool: return level >= EFFECTS[k].from)
			_shuffle(kinds, rng)
			var home: String = HOME.get(Looks.theme(level).id, "")
			if home != "" and out.is_empty():
				kinds.erase(home)
				kinds.append(home)
		var effects: Array[String] = [kinds.pop_back()]
		if level >= PAIRS_FROM and rng.randf() < 0.35:
			var fits := EFFECTS.keys().filter(func(k: String) -> bool: return not clash(k, effects[0]))
			effects.append(fits[rng.randi() % fits.size()])
		if only != "": effects = [only]
		var ends := ["switch", "keeper"] if n > 1 else ["switch", "keeper", "braziers"]
		ends.erase(last)
		last = ends[rng.randi() % ends.size()]
		var ids: Array[int] = []
		for i in n: ids.append(pool.pop_back())
		out.append({"effects": effects, "rooms": ids, "end": last, "source": -1})
		left -= n
	var used := {}
	for g in out: for id: int in g.rooms: used[id] = true
	for i in out.size():                           # rooms split off below go at the end and need no source
		var g := out[i]
		if g.end == "braziers": continue
		var blocked := {layout.exit: true}
		for j in out.size():
			if j >= i or out[j].end == "braziers":
				for id: int in out[j].rooms: blocked[id] = true
		var ways := reach(layout, blocked).filter(func(id: int) -> bool:
			return id != 0 and not used.has(id) and (g.end == "switch" or rooms[id].type == "combat"))
		if ways.is_empty():                        # nowhere fair to put it: the way out is inside, room by room
			g.end = "braziers"
			for id: int in g.rooms.slice(1): out.append({"effects": g.effects.duplicate(), "rooms": [id] as Array[int], "end": "braziers", "source": -1})
			g.rooms = [g.rooms[0]] as Array[int]
		else:
			g.source = ways[rng.randi() % ways.size()]
			used[g.source] = true


## Rooms that can be walked to from the stairs without entering any in `blocked`.
static func reach(layout: Dictionary, blocked: Dictionary) -> Array[int]:
	var seen: Array[int] = [0]
	var i := 0
	while i < seen.size():
		for n: int in layout.rooms[seen[i]].links:
			if n not in seen and not blocked.has(n): seen.append(n)
		i += 1
	return seen


static func _shuffle(a: Array, rng: RandomNumberGenerator) -> void:
	for i in range(a.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var t: Variant = a[i]
		a[i] = a[j]
		a[j] = t

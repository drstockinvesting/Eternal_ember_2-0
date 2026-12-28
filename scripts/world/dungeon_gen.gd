class_name DungeonGen
extends RefCounted
## Pure-data floor layout: deterministic from (seed, level) so a death can be revisited.

const CELL := 11
const BIG_FROM := 5        # floors 1 to 4 are small and introductory; from this one on they have twice the rooms
const DIRS: Array[Vector2i] = [Vector2i.RIGHT, Vector2i.LEFT, Vector2i.DOWN, Vector2i.UP]


static func is_big(level: int) -> bool:
	return level >= BIG_FROM


static func generate(seed_v: int, level: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v
	var scale := 2 if is_big(level) else 1       # special rooms double along with the rest
	var count := (6 + mini(4, int(level / 2.0))) * scale
	var cells: Array[Vector2i] = [Vector2i.ZERO]
	var links: Array = []
	while cells.size() < count:
		# Favour recent cells so floors snake outward instead of clumping.
		var from: Vector2i = cells[maxi(rng.randi() % cells.size(), rng.randi() % cells.size())]
		var to: Vector2i = from + DIRS[rng.randi() % 4]
		if to in cells: continue
		links.append([cells.find(from), cells.size()])
		cells.append(to)
	for i in cells.size():              # a few loops
		for d in DIRS:
			var j := cells.find(cells[i] + d)
			if j > i and not [i, j] in links and rng.randf() < 0.18: links.append([i, j])
	var depth := _bfs(cells.size(), links)
	var exit := 0
	for i in cells.size():
		if depth[i] > depth[exit]: exit = i
	var degree: Array[int] = []
	degree.resize(cells.size())
	degree.fill(0)
	for l: Array in links:
		degree[l[0]] += 1
		degree[l[1]] += 1
	var boss := Bosses.at(level) != ""
	var rooms: Array[Dictionary] = []
	var treasure := 0
	for i in cells.size():
		var type := "combat"
		if i == 0: type = "start"
		elif i == exit: type = "boss" if boss else "guardian"
		elif degree[i] == 1 and treasure < 2 * scale:
			type = "treasure"
			treasure += 1
		var w := rng.randi_range(5, 8)
		var h := rng.randi_range(5, 8)
		if type == "start": w = 5; h = 5
		elif type == "boss": w = 9; h = 9
		elif type == "guardian": w = 8; h = 8
		elif type == "treasure": w = 5; h = 5
		var c := cells[i] * CELL + Vector2i(5, 5)
		rooms.append({"id": i, "type": type, "cell": cells[i], "rect": Rect2i(c - Vector2i(w, h) / 2, Vector2i(w, h)), "center": c, "depth": depth[i], "links": []})
	var plain: Array[int] = []
	for r in rooms:
		if r.type == "combat": plain.append(r.id)
	for n in scale:
		for s: Array in [["elite", 3], ["shrine", 4]]:
			if plain.size() < s[1]: continue
			var k := plain.filter(func(i: int) -> bool: return rooms[i].type == "combat")
			rooms[k[rng.randi() % k.size()]].type = s[0]
	var tiles := {}
	for r in rooms:
		for x in range(r.rect.position.x, r.rect.end.x):
			for y in range(r.rect.position.y, r.rect.end.y): tiles[Vector2i(x, y)] = r.id
	for l: Array in links:
		rooms[l[0]].links.append(l[1])
		rooms[l[1]].links.append(l[0])
		var a: Vector2i = rooms[l[0]].center
		var b: Vector2i = rooms[l[1]].center
		var horizontal := a.y == b.y
		for t in range(mini(a.x, b.x) if horizontal else mini(a.y, b.y), (maxi(a.x, b.x) if horizontal else maxi(a.y, b.y)) + 1):
			for o in [-1, 0]:
				var p := Vector2i(t, a.y + o) if horizontal else Vector2i(a.x + o, t)
				if not tiles.has(p): tiles[p] = -1
	var layout := {"rooms": rooms, "tiles": tiles, "links": links, "exit": exit, "level": level, "seed": seed_v}
	Hazards.plan(layout)
	return layout


static func _bfs(n: int, links: Array) -> Array[int]:
	var d: Array[int] = []
	d.resize(n)
	d.fill(-1)
	d[0] = 0
	var q: Array[int] = [0]
	while not q.is_empty():
		var c: int = q.pop_front()
		for l: Array in links:
			for s: Array in [[l[0], l[1]], [l[1], l[0]]]:
				if s[0] == c and d[s[1]] < 0:
					d[s[1]] = d[c] + 1
					q.append(s[1])
	return d

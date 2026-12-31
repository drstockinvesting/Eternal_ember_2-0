extends "res://tools/bake_looks.gd"
## The Storm Stair, and what stands in the nine refuges (scripts/world/refuge.gd).
## godot --headless --path . -s tools/bake_art.gd -- refuges

const OAK := Color(0.46, 0.35, 0.25)
const STEEL := Color(0.52, 0.53, 0.56)
const LINEN := Color(0.62, 0.59, 0.52)
const SLATE := Color(0.4, 0.43, 0.48)
const BRASS := Color(0.68, 0.52, 0.27)


func bake(baker: SceneTree) -> void:
	b = baker
	storm()
	smithy()
	kitchen()
	dock()
	archive()
	chapel()
	garden()
	passage()
	balcony()
	keeper()


func plank(s: Bake.Soup, size: Vector3, p: Vector3, turn := Vector3.ZERO, c := OAK) -> void:
	box(s, size, at(p, turn), Bake.WOOD, c * rng.randf_range(0.86, 1.1))


## A small fire: logs, embers. Its flame is World._fire's.
func logs(s: Bake.Soup, r: float) -> void:
	for i in 5:
		var a := i * TAU / 5.0
		tube(s, [Vector3(sin(a) * r, 0.05, cos(a) * r), Vector3(sin(a + 2.6) * r * 0.25, 0.22, cos(a + 2.6) * r * 0.25)], [0.075, 0.06], 6, Bake.BARK, STONE * 0.7, 1)
	s.glow = 2.6
	for i in 9: rock(s, Vector3(rng.randf_range(-0.5, 0.5) * r, 0.05, rng.randf_range(-0.5, 0.5) * r), Vector3.ONE * 0.08, Bake.BONE, Color(1.0, 0.36, 0.08))
	s.glow = 0.0


# --- floors 81 to 90 ---------------------------------------------------------------------------
func storm() -> void:
	b.stairs(["storm"])
	b.pier("pier_storm", Bake.ASHLAR, 0.62, 4.1)
	b.pier("post_storm", Bake.ASHLAR, 0.42, 1.3)
	make("pier_storm_broken", _stump.bind(Bake.ASHLAR))
	for kind: String in ["plain", "rib", "niche", "ruin"]:
		rng.seed = hash(kind) + 11
		var jag := []
		for i in 14: jag.append(rng.randf_range(-0.16, 0.16))
		# every panel is 3.45 m high where it meets the next; how far it has fallen in between is what tells them apart
		var fall: float = {"plain": 0.0, "rib": -0.55, "niche": 1.9, "ruin": 2.75}[kind]
		b.wall("wall_storm_" + kind, Bake.ASHLAR, "rib" if kind == "rib" else "ruin", {"relief": 0.17, "top": func(u: float) -> float:
			var k := floorf(u * 12.99)
			return 3.45 + (jag[int(k)] - fall * smoothstep(0.06, 0.34, u) * (1.0 - smoothstep(0.66, 0.94, u))) * smoothstep(0.0, 0.08, u) * smoothstep(0.0, 0.08, 1.0 - u)})
	make("hang_torn_grey", func(s: Bake.Soup) -> void:
		drape(s, 1.25, 3.2, 2.2, 0.45, Color(0.24, 0.28, 0.36), 0.85)
		tube(s, [Vector3(-0.8, 3.3, 0.46), Vector3(0.75, 3.1, 0.48)], [0.04, 0.04], 6, Bake.WOOD, DARKWOOD, 1), 0.5, false)
	make("slates", func(s: Bake.Soup) -> void:            # roof tiles that came down
		for i in 26:
			var a := rng.randf() * TAU
			var d := sqrt(rng.randf()) * 0.55
			box(s, Vector3(0.5, 0.05, 0.34), at(Vector3(sin(a) * d, 0.06 + i * 0.026, cos(a) * d), Vector3(rng.randf_range(-0.35, 0.35), rng.randf() * TAU, rng.randf_range(-0.35, 0.35))), Bake.ROCK, SLATE * rng.randf_range(0.8, 1.2))
		for i in 3: plank(s, Vector3(0.13, 0.13, 1.6), Vector3(rng.randf_range(-0.3, 0.3), 0.5 + i * 0.14, 0), Vector3(rng.randf_range(-0.4, 0.4), i * 1.1, 0), DARKWOOD))
	make("storm_lamps", func(s: Bake.Soup) -> void:
		for e: Array in [[-0.3, 0.1, 1.0], [0.38, 0.25, 0.8], [0.05, -0.4, 0.9]]: _lamp(s, at(Vector3(e[0], 0, e[1]), Vector3(0, e[0] * 3.0, 0), e[2] * 1.5), true))
	make("mark_rod", func(s: Bake.Soup) -> void:          # a lightning rod on the stump of a turret
		box(s, Vector3(2.4, 0.35, 2.4), at(Vector3(0, 0.17, 0)), Bake.ASHLAR, STONE)
		lathe(s, [[0.35, 1.05], [0.6, 0.95], [1.5, 0.9], [1.62, 1.08], [1.9, 1.08], [1.92, 0.0]], 8, Bake.ASHLAR, STONE)
		tube(s, [Vector3(0, 1.8, 0), Vector3(0.05, 3.6, 0.02), Vector3(0.0, 5.6, 0)], [0.13, 0.09, 0.03], 7, Bake.METAL, BRASS, 1)
		for i in 3: ring(s, at(Vector3(0.04, 2.7 + i * 0.75, 0), Vector3(PI / 2 + 0.05, 0, 0)), 0.52 - i * 0.13, 0.05, Bake.METAL, BRASS, 0.0, TAU, 16)
		s.glow = 2.2
		for i in 3: ball(s, Vector3(0.04, 2.7 + i * 0.75, 0), Vector3.ONE * (0.17 - i * 0.03), 8, 6, Bake.BONE, Color(0.6, 0.78, 1.0))
		s.glow = 0.0
		for i in 14:                                          # chain to the ground
			var p := Vector3(0.95 + i * 0.03, maxf(2.0 - i * 0.16, 0.06), 0.35 + i * 0.05)
			ring(s, at(p, Vector3(0, i * PI / 2, 0.3)), 0.1, 0.028, Bake.METAL, IRON, 0.0, TAU, 8)
		for i in 9:
			var a := i * 0.7
			rock(s, Vector3(sin(a) * 1.35, 0.1, cos(a) * 1.35), Vector3.ONE * rng.randf_range(0.14, 0.3), Bake.ASHLAR, STONE))


func _lamp(s: Bake.Soup, xf: Transform3D, lit: bool) -> void:
	lathe(s, [[0.0, 0.17], [0.05, 0.17], [0.07, 0.13], [0.075, 0.0]], 8, Bake.METAL, IRON, xf)
	lathe(s, [[0.42, 0.13], [0.45, 0.18], [0.56, 0.05], [0.6, 0.0]], 8, Bake.METAL, IRON, xf)
	for i in 4:
		var a := i * PI / 2 + PI / 4
		tube(s, [xf * Vector3(sin(a) * 0.13, 0.05, cos(a) * 0.13), xf * Vector3(sin(a) * 0.13, 0.44, cos(a) * 0.13)], [0.014, 0.014], 4, Bake.METAL, IRON, 1)
	ring(s, xf * at(Vector3(0, 0.66, 0)), 0.07, 0.014, Bake.METAL, IRON, 0.0, TAU, 10)
	if not lit: return
	s.glow = 4.5
	lathe(s, [[0.08, 0.05], [0.18, 0.09], [0.3, 0.06], [0.38, 0.0]], 7, Bake.BONE, FIRE, xf)
	s.glow = 0.0


# --- 11, the Quenching Room ----------------------------------------------------------------------
func smithy() -> void:
	make("trough", func(s: Bake.Soup) -> void:            # 2.6 x 7 m, water at 0.62 (Refuge.water)
		for k: float in [-1.0, 1.0]:
			box(s, Vector3(0.3, 0.8, 7.0), at(Vector3(k * 1.15, 0.4, 0)), Bake.BRICK, STONE)
			box(s, Vector3(0.42, 0.12, 7.14), at(Vector3(k * 1.15, 0.84, 0)), Bake.ASHLAR, STONE * 1.1)
			box(s, Vector3(2.0, 0.8, 0.3), at(Vector3(0, 0.4, k * 3.35)), Bake.BRICK, STONE)
			box(s, Vector3(2.0, 0.12, 0.42), at(Vector3(0, 0.84, k * 3.35)), Bake.ASHLAR, STONE * 1.1)
		s.glow = 1.4
		for e: Array in [[-0.4, -1.8, 0.4], [0.3, 0.6, -0.5], [-0.2, 2.1, 0.2]]:   # blades left to cool, still red at the tip
			box(s, Vector3(0.12, 0.9, 0.04), at(Vector3(e[0], 0.85, e[1]), Vector3(e[2], 0.4, 0.5)), Bake.METAL, Color(1.0, 0.4, 0.14))
		s.glow = 0.0)
	make("anvil", func(s: Bake.Soup) -> void:
		lathe(s, [[0.0, 0.48], [0.5, 0.42], [0.62, 0.44], [0.63, 0.0]], 12, Bake.BARK, STONE)
		box(s, Vector3(0.34, 0.12, 0.6), at(Vector3(0, 0.7, 0)), Bake.METAL, IRON)
		box(s, Vector3(0.2, 0.2, 0.4), at(Vector3(0, 0.84, 0)), Bake.METAL, IRON)
		box(s, Vector3(0.34, 0.2, 0.72), at(Vector3(0, 1.02, -0.05)), Bake.METAL, IRON * 1.2)
		tube(s, [Vector3(0, 1.04, 0.3), Vector3(0, 1.07, 0.72)], [0.14, 0.02], 8, Bake.METAL, IRON * 1.2, 1)
		tube(s, [Vector3(0.05, 1.16, -0.3), Vector3(0.75, 1.14, 0.1)], [0.025, 0.025], 5, Bake.WOOD, OAK, 1)
		box(s, Vector3(0.16, 0.16, 0.3), at(Vector3(0.02, 1.2, -0.32), Vector3(0, 0.5, 0)), Bake.METAL, IRON * 1.3))
	make("tool_rack", func(s: Bake.Soup) -> void:         # against a wall: back at z = 0
		for y: float in [1.3, 2.2]: plank(s, Vector3(2.6, 0.12, 0.1), Vector3(0, y, 0.4))
		for i in 8:
			var x := -1.1 + i * 0.32
			var l := rng.randf_range(0.6, 1.1)
			tube(s, [Vector3(x, 2.15, 0.5), Vector3(x + 0.02, 2.15 - l, 0.5)], [0.025, 0.025], 5, Bake.METAL if i % 3 else Bake.WOOD, IRON if i % 3 else OAK, 1)
			if i % 3 == 0: box(s, Vector3(0.24, 0.13, 0.13), at(Vector3(x, 2.15 - l, 0.5)), Bake.METAL, IRON)
			elif i % 3 == 1: ring(s, at(Vector3(x, 2.05 - l, 0.5)), 0.1, 0.02, Bake.METAL, IRON, 0.4, TAU - 0.4, 10), 0.5, false)
	make("door_bar", func(s: Bake.Soup) -> void:          # a barred door across the way up: 2.4 x 2.9, foot at the origin
		for i in 6: plank(s, Vector3(0.39, 2.9, 0.16), Vector3(-1.0 + i * 0.4, 1.45, 0))
		for y: float in [0.6, 2.3]: box(s, Vector3(2.4, 0.16, 0.08), at(Vector3(0, y, 0.12)), Bake.METAL, IRON)
		plank(s, Vector3(2.9, 0.26, 0.18), Vector3(0, 1.45, 0.25), Vector3(0, 0, 0.03), OAK * 1.2)
		s.glow = 2.6                                       # the heat behind it shows through every joint
		for i in 7: box(s, Vector3(0.035, 2.9, 0.1), at(Vector3(-1.2 + i * 0.4, 1.45, -0.02)), Bake.BONE, Color(1.0, 0.42, 0.1))
		box(s, Vector3(2.4, 0.05, 0.1), at(Vector3(0, 0.02, 0.0)), Bake.BONE, Color(1.0, 0.5, 0.14))
		s.glow = 0.0, 0.5, false)


# --- 21, the Warm Room -----------------------------------------------------------------------------
func kitchen() -> void:
	make("kettle", func(s: Bake.Soup) -> void:            # over a fire of its own, r = 1.2 to the stones
		for i in 13:
			var a := i * TAU / 13.0
			rock(s, Vector3(sin(a) * 1.15, 0.13, cos(a) * 1.15), Vector3(0.27, 0.2, 0.27), Bake.ROCK, STONE)
		logs(s, 0.8)
		var top := Vector3(0, 3.0, 0)
		for i in 3:
			var a := i * TAU / 3.0 + 0.5
			tube(s, [Vector3(sin(a) * 1.35, 0, cos(a) * 1.35), top + Vector3(-sin(a), 0.5, -cos(a)) * 0.2], [0.07, 0.05], 6, Bake.BARK, STONE, 1)
		for i in 5: ring(s, at(top - Vector3(0, 0.1 + i * 0.16, 0), Vector3(0, i * PI / 2, 0)), 0.09, 0.022, Bake.METAL, IRON, 0.0, TAU, 8)
		ring(s, at(Vector3(0, 1.62, 0)), 0.74, 0.03, Bake.METAL, IRON, 0.0, PI, 14)
		lathe(s, [[0.72, 0.0], [0.74, 0.4], [0.95, 0.72], [1.3, 0.84], [1.55, 0.76], [1.62, 0.84], [1.68, 0.84], [1.68, 0.74], [1.56, 0.7]], 18, Bake.METAL, IRON)
		lathe(s, [[1.54, 0.72], [1.56, 0.3], [1.57, 0.0]], 14, Bake.BONE, Color(0.5, 0.3, 0.13))
		tube(s, [Vector3(0.2, 1.5, 0.1), Vector3(0.62, 2.1, 0.35)], [0.03, 0.03], 5, Bake.WOOD, OAK, 1))
	make("bench", func(s: Bake.Soup) -> void:
		plank(s, Vector3(2.2, 0.1, 0.46), Vector3(0, 0.52, 0))
		for x: float in [-0.85, 0.85]:
			for z: float in [-0.14, 0.14]: tube(s, [Vector3(x, 0.5, z), Vector3(x * 1.08, 0, z * 1.7)], [0.05, 0.045], 6, Bake.WOOD, OAK * 0.9, 1))
	for e: Array in [["bedroll_red", Color(0.42, 0.16, 0.12)], ["bedroll_blue", Color(0.2, 0.27, 0.38)]]:
		make(e[0], func(s: Bake.Soup) -> void:
			hull(s, 12, 8, func(u: float, v: float) -> Vector3:
				var w := sin(v * PI) ** 0.25
				return Vector3(sin(u * TAU) * 0.46 * w, maxf(0.02, 0.16 + cos(u * TAU) * 0.13 * w + 0.02 * sin(v * 40.0)), (v - 0.5) * 2.0), Bake.CLOTH, e[1])
			ball(s, Vector3(0, 0.2, -0.82), Vector3(0.36, 0.13, 0.2), 10, 6, Bake.CLOTH, LINEN))
	make("window_ice", func(s: Bake.Soup) -> void:        # on a wall, back at z = 0.3
		for x: float in [-0.75, 0.0, 0.75]: plank(s, Vector3(0.12, 1.9, 0.16), Vector3(x, 2.1, 0.44), Vector3.ZERO, DARKWOOD)
		for y: float in [1.15, 2.1, 3.05]: plank(s, Vector3(1.62, 0.12, 0.16), Vector3(0, y, 0.44), Vector3.ZERO, DARKWOOD)
		s.glow = 0.75
		box(s, Vector3(1.5, 1.9, 0.04), at(Vector3(0, 2.1, 0.4)), Bake.MARBLE, Color(0.42, 0.62, 0.86))
		s.glow = 0.3
		for i in 16:                                       # frost creeping in from the corners
			var c := Vector3([-0.72, 0.72][i % 2], [1.2, 3.0][(i / 2) % 2], 0.44)
			gem(s, c, Vector3(-signf(c.x) * rng.randf(), signf(2.1 - c.y) * rng.randf(), 0.12), 0.05, rng.randf_range(0.25, 0.6), Bake.MARBLE, ICE * 1.3, 4)
		for i in 7: gem(s, Vector3(-0.75 + i * 0.25, 1.1, 0.5), Vector3(0, -1, 0), 0.05, rng.randf_range(0.15, 0.5), Bake.MARBLE, ICE, 5)
		s.glow = 0.0, 0.5, false)
	make("larder", func(s: Bake.Soup) -> void:            # against a wall: shelves of loaves and jars, strings of onions
		for x: float in [-1.3, 1.3]: plank(s, Vector3(0.12, 2.6, 0.6), Vector3(x, 1.3, 0.4))
		for y: float in [0.35, 1.1, 1.85, 2.55]: plank(s, Vector3(2.7, 0.08, 0.62), Vector3(0, y, 0.4))
		for r in 3:
			var x := -1.1
			while x < 1.1:
				var y := [0.39, 1.14, 1.89][r] as float
				if rng.randf() < 0.45:
					ball(s, Vector3(x + 0.12, y + 0.1, 0.42), Vector3(0.2, 0.12, 0.15), 9, 5, Bake.BONE, Color(0.55, 0.34, 0.16))
					x += 0.44
				else:
					_urn(s, [Color(0.5, 0.36, 0.27), Color(0.36, 0.4, 0.36)][rng.randi() % 2], Bake.BONE, rng.randf_range(0.3, 0.46), 0.13, at(Vector3(x, y, 0.42)))
					x += 0.3
		for k: float in [-0.9, 0.2, 0.95]:
			for i in 6: ball(s, Vector3(k + 0.05 * (i % 2), 2.42 - i * 0.12, 0.78), Vector3.ONE * 0.075, 7, 5, Bake.BONE, Color(0.62, 0.36, 0.2)))


# --- 31, the Lantern Dock ---------------------------------------------------------------------------
func dock() -> void:
	make("boat", func(s: Bake.Soup) -> void:              # 5 m, keel at y = 0, bow toward +Z
		var rib := func(v: float, u: float, out: float) -> Vector3:
			var z := (v - 0.5) * 5.0
			var w := 0.98 * pow(sin(clampf(v * 0.92 + 0.1, 0.0, 1.0) * PI), 0.55) * out
			var a := (u - 0.5) * PI
			var rise := 0.35 * pow(absf(v - 0.45) * 2.0, 2.4)
			return Vector3(sin(a) * w, 0.78 * out * (1.0 - cos(a)) + rise + (1.0 - out) * 0.75, z)
		for side: Array in [[1.0, 1.0], [0.93, -1.0]]:
			for j in 12:
				for i in 10:
					var q := [rib.call(j / 12.0, i / 10.0, side[0]), rib.call(j / 12.0, (i + 1) / 10.0, side[0]), rib.call((j + 1) / 12.0, (i + 1) / 10.0, side[0]), rib.call((j + 1) / 12.0, i / 10.0, side[0])]
					var mid: Vector3 = (q[0] + q[2]) * 0.5
					var inside: Vector3 = Vector3(0, 0.9, mid.z) if side[1] > 0.0 else mid + (mid - Vector3(0, 0.9, mid.z)) * 2.0
					var c := _c(OAK * (0.72 if i % 2 else 0.92), Bake.WOOD)
					tri(s, q[0], q[1], q[2], inside, c)
					tri(s, q[0], q[2], q[3], inside, c)
		for k: float in [0.0, 1.0]:
			var rail := []
			for j in 13: rail.append(rib.call(j / 12.0, k, 1.0) + Vector3.UP * 0.03)
			tube(s, rail, rail.map(func(_v: Vector3) -> float: return 0.05), 5, Bake.WOOD, OAK * 1.2, 1)
		for z: float in [-1.0, 0.7]: plank(s, Vector3(1.55, 0.07, 0.34), Vector3(0, 0.62, z), Vector3.ZERO, OAK * 1.2)
		tube(s, [Vector3(-0.35, 0.72, -1.7), Vector3(0.3, 0.75, 1.9)], [0.035, 0.035], 5, Bake.WOOD, OAK, 1)
		box(s, Vector3(0.24, 0.05, 0.7), at(Vector3(0.36, 0.76, 2.1), Vector3(0, 0.18, 0)), Bake.WOOD, OAK), 0.6, false)
	make("lantern", func(s: Bake.Soup) -> void:           # hangs: its ring is at the origin
		_lamp(s, at(Vector3(0, -1.15, 0), Vector3.ZERO, 1.7), true), 0.4, false)
	make("rope", func(s: Bake.Soup) -> void: tube(s, [Vector3.ZERO, Vector3(0, 1.0, 0)], [0.025, 0.025], 5, Bake.CLOTH, Color(0.5, 0.4, 0.27), 1), 0.4, false)      # 1 m, to be stretched
	make("pile", func(s: Bake.Soup) -> void:              # a post of the jetty, standing in the water beside it
		lathe(s, [[-1.6, 0.24], [0.6, 0.21], [1.05, 0.2], [1.1, 0.14], [1.11, 0.0]], 9, Bake.BARK, STONE)
		for i in 4: ring(s, at(Vector3(0, 0.62 + i * 0.07, 0), Vector3(PI / 2, 0, 0)), 0.23, 0.035, Bake.CLOTH, Color(0.52, 0.42, 0.28), 0.0, TAU, 12), 0.6, false)
	make("jetty", func(s: Bake.Soup) -> void:             # one tile of boards on beams, top at y = 0
		for i in 10: plank(s, Vector3(3.98, 0.1, 0.37), Vector3(0, -0.06 + rng.randf_range(-0.012, 0.012), -1.8 + i * 0.4), Vector3(0, rng.randf_range(-0.012, 0.012), 0), OAK * 0.95)
		for x: float in [-1.6, 1.6]: box(s, Vector3(0.24, 0.3, 4.0), at(Vector3(x, -0.26, 0)), Bake.WOOD, DARKWOOD), 0.6, false)
	make("quay", func(s: Bake.Soup) -> void:              # the edge of a stone floor over water, along x, facing -Z
		for i in 3: box(s, Vector3(1.32, 0.95, 0.5), at(Vector3(-1.34 + i * 1.34, -0.5, 0.22 + rng.randf_range(-0.03, 0.03))), Bake.ROCK, STONE * rng.randf_range(0.85, 1.05))
		box(s, Vector3(4.02, 0.12, 0.62), at(Vector3(0, 0.0, 0.24)), Bake.ASHLAR, STONE), 0.6, false)
	make("nets", func(s: Bake.Soup) -> void:
		for i in 9: ring(s, at(Vector3(rng.randf_range(-0.15, 0.15), 0.06 + i * 0.05, rng.randf_range(-0.15, 0.15)), Vector3(PI / 2 + rng.randf_range(-0.1, 0.1), 0, 0)), 0.55 - i * 0.035, 0.05, Bake.CLOTH, Color(0.45, 0.42, 0.33), 0.0, TAU, 14)
		for i in 5: ball(s, Vector3(sin(i * 1.3) * 0.62, 0.12, cos(i * 1.3) * 0.62), Vector3.ONE * 0.12, 8, 6, Bake.BONE, Color(0.5, 0.24, 0.13)))


# --- 41, the Last Candle ------------------------------------------------------------------------------
func archive() -> void:
	make("record_desk", func(s: Bake.Soup) -> void:       # its one candle burns at (-0.95, 1.55, -0.1)
		plank(s, Vector3(2.8, 0.12, 1.3), Vector3(0, 1.0, 0), Vector3.ZERO, DARKWOOD * 1.3)
		for x: float in [-1.15, 1.15]: plank(s, Vector3(0.42, 0.95, 1.1), Vector3(x, 0.48, 0), Vector3.ZERO, DARKWOOD * 1.1)
		var y := 1.06
		for i in 5:
			book(s, at(Vector3(1.0, y + 0.06, -0.2), Vector3(0, rng.randf_range(-0.4, 0.4), 0)), Vector3(0.44, 0.12, 0.58))
			y += 0.125
		for k: float in [-1.0, 1.0]:                          # the great record, open
			box(s, Vector3(0.52, 0.09, 0.74), at(Vector3(k * 0.27, 1.12, 0.12), Vector3(0, 0, k * 0.1)), Bake.BONE, WAX)
			box(s, Vector3(0.58, 0.04, 0.82), at(Vector3(k * 0.29, 1.08, 0.12), Vector3(0, 0, k * 0.1)), Bake.LEATHER, Color(0.38, 0.13, 0.1))
			for i in 6: box(s, Vector3(0.36, 0.005, 0.018), at(Vector3(k * 0.27, 1.17 + k * k * 0.0, -0.13 + i * 0.09), Vector3(0, 0, k * 0.1)), Bake.BONE, WAX * 0.3)
		for i in 5: tri(s, Vector3(0.0, 1.2, -0.2 + i * 0.13), Vector3(0.0, 1.2, -0.07 + i * 0.13), Vector3(0.09 + 0.05 * (i % 2), 1.27, -0.13 + i * 0.13), Vector3(0, 0, 0), _c(WAX, Bake.BONE))      # what is left of a page torn out
		candle(s, Vector3(-0.95, 1.06, -0.1), 0.42, 0.09)
		lathe(s, [[1.06, 0.2], [1.09, 0.22], [1.1, 0.0]], 10, Bake.METAL, BRASS, at(Vector3(-0.95, 0, -0.1))))
	make("book_tower", func(s: Bake.Soup) -> void:
		for e: Array in [[0.0, 0.0, 24], [0.62, 0.25, 13], [-0.45, 0.5, 9], [0.2, -0.62, 17]]:
			var y := 0.0
			for i: int in e[2]:
				var t := rng.randf_range(0.08, 0.16)
				book(s, at(Vector3(e[0] + rng.randf_range(-0.05, 0.05), y + t * 0.5, e[1] + rng.randf_range(-0.05, 0.05)), Vector3(0, rng.randf_range(-0.5, 0.5), 0)), Vector3(0.44, t, 0.58))
				y += t)
	make("dead_candles", func(s: Bake.Soup) -> void:      # hundreds of them burnt down
		for i in 22:
			var a := rng.randf() * TAU
			var d := sqrt(rng.randf()) * 0.8
			lathe(s, [[0.0, 0.1], [0.02, 0.07], [rng.randf_range(0.04, 0.12), 0.05], [0.125, 0.0]], 6, Bake.BONE, WAX * rng.randf_range(0.6, 0.9), at(Vector3(sin(a) * d, 0, cos(a) * d))), 0.3)


# --- 51, the Empty Chapel --------------------------------------------------------------------------------
func chapel() -> void:
	make("pew", func(s: Bake.Soup) -> void:               # 5 m, faces -Z
		plank(s, Vector3(5.0, 0.1, 0.56), Vector3(0, 0.55, 0), Vector3.ZERO, DARKWOOD * 1.2)
		plank(s, Vector3(5.0, 0.72, 0.08), Vector3(0, 0.98, 0.3), Vector3(-0.1, 0, 0), DARKWOOD * 1.2)
		plank(s, Vector3(5.0, 0.1, 0.16), Vector3(0, 1.36, 0.34), Vector3.ZERO, DARKWOOD * 1.4)
		for x: float in [-2.45, 0.0, 2.45]: plank(s, Vector3(0.12, 1.36, 0.66), Vector3(x, 0.68, 0.05), Vector3.ZERO, DARKWOOD))
	make("armour_laid", func(s: Bake.Soup) -> void:       # a guard's armour, laid out as if it lay in state: 0.9 x 2.4 m, head toward -Z
		box(s, Vector3(1.05, 0.04, 2.5), at(Vector3(0, 0.02, 0)), Bake.CLOTH, Color(0.2, 0.23, 0.36))
		s.block = true
		ball(s, Vector3(0, 0.2, -0.95), Vector3(0.21, 0.2, 0.25), 12, 8, Bake.METAL, STEEL)
		box(s, Vector3(0.05, 0.05, 0.42), at(Vector3(0, 0.39, -0.95)), Bake.METAL, BRASS)
		box(s, Vector3(0.3, 0.05, 0.1), at(Vector3(0, 0.33, -0.8), Vector3(0.9, 0, 0)), Bake.METAL, Color(0.05, 0.05, 0.06))
		hull(s, 14, 6, func(u: float, v: float) -> Vector3:
			var w := lerpf(0.36, 0.26, v)
			return Vector3(sin(u * TAU) * w, 0.17 + cos(u * TAU) * 0.15 * (1.0 - 0.3 * v), lerpf(-0.62, 0.02, v)), Bake.METAL, STEEL)
		for k: float in [-1.0, 1.0]:
			ball(s, Vector3(k * 0.4, 0.17, -0.52), Vector3(0.15, 0.13, 0.18), 9, 6, Bake.METAL, STEEL)
			tube(s, [Vector3(k * 0.43, 0.1, -0.35), Vector3(k * 0.4, 0.1, 0.1)], [0.075, 0.06], 7, Bake.METAL, STEEL, 1)
			tube(s, [Vector3(k * 0.15, 0.11, 0.2), Vector3(k * 0.17, 0.1, 0.95)], [0.1, 0.075], 8, Bake.METAL, STEEL, 1)
			ball(s, Vector3(k * 0.17, 0.1, 1.08), Vector3(0.08, 0.09, 0.16), 8, 5, Bake.METAL, STEEL * 0.9)
		s.block = false
		box(s, Vector3(0.07, 0.025, 1.15), at(Vector3(0, 0.36, 0.12)), Bake.METAL, STEEL * 1.15)
		box(s, Vector3(0.34, 0.05, 0.05), at(Vector3(0, 0.36, -0.42)), Bake.METAL, BRASS)
		box(s, Vector3(0.05, 0.05, 0.2), at(Vector3(0, 0.36, -0.54)), Bake.LEATHER, Color(0.25, 0.16, 0.11)))
	make("altar", func(s: Bake.Soup) -> void:
		box(s, Vector3(3.6, 0.2, 1.7), at(Vector3(0, 0.1, 0)), Bake.ASHLAR, STONE)
		box(s, Vector3(2.8, 0.85, 1.0), at(Vector3(0, 0.6, 0)), Bake.MARBLE, Color(0.62, 0.6, 0.62))
		box(s, Vector3(3.1, 0.12, 1.2), at(Vector3(0, 1.06, 0)), Bake.MARBLE, Color(0.7, 0.68, 0.7))
		box(s, Vector3(0.9, 0.015, 1.24), at(Vector3(0, 1.13, 0)), Bake.CLOTH, LINEN)
		for x: float in [-1.35, -1.15, -0.95, 0.95, 1.15, 1.35]: candle(s, Vector3(x, 1.12, rng.randf_range(-0.2, 0.2)), rng.randf_range(0.2, 0.55), 0.06))
	make("rose_window", func(s: Bake.Soup) -> void:       # stands before a wall, middle at 3.3 m, 2 m across
		var mid := Vector3(0, 3.0, 0.62)
		s.glow = 1.9
		for i in 12:
			var a := i * TAU / 12.0
			var c := [Color(0.78, 0.72, 0.95), Color(0.52, 0.46, 0.82), Color(0.9, 0.86, 0.92)][i % 3] as Color
			var p := mid + Vector3(sin(a - 0.24), cos(a - 0.24), 0) * 1.42
			var q := mid + Vector3(sin(a + 0.24), cos(a + 0.24), 0) * 1.42
			tri(s, mid + Vector3(sin(a), cos(a), 0) * 0.45, p, q, mid - Vector3(0, 0, 1), _c(c, Bake.MARBLE))
		lathe(s, [[0.0, 0.36], [0.02, 0.0]], 12, Bake.MARBLE, Color(1.0, 0.94, 0.86), Transform3D(Basis(Vector3.RIGHT, PI / 2), mid))
		s.glow = 0.0
		ring(s, at(mid), 1.55, 0.13, Bake.ASHLAR, STONE * 1.2, 0.0, TAU, 28)
		ring(s, at(mid), 0.42, 0.06, Bake.ASHLAR, STONE * 1.2, 0.0, TAU, 16)
		for i in 12:
			var a := (i + 0.5) * TAU / 12.0
			tube(s, [mid + Vector3(sin(a), cos(a), 0) * 0.42, mid + Vector3(sin(a), cos(a), 0) * 1.5], [0.04, 0.05], 5, Bake.ASHLAR, STONE * 1.2, 1), 0.5, false)


# --- 61, the Queen's Garden -----------------------------------------------------------------------------
func garden() -> void:
	make("flower_bed", func(s: Bake.Soup) -> void:        # 3.4 x 1.6
		for k: float in [-1.0, 1.0]:
			box(s, Vector3(3.4, 0.36, 0.16), at(Vector3(0, 0.18, k * 0.72)), Bake.ASHLAR, STONE)
			box(s, Vector3(0.16, 0.36, 1.3), at(Vector3(k * 1.62, 0.18, 0)), Bake.ASHLAR, STONE)
		box(s, Vector3(3.1, 0.3, 1.3), at(Vector3(0, 0.16, 0)), Bake.DIRT, STONE)
		for i in 46:
			var p := Vector3(rng.randf_range(-1.45, 1.45), 0.3, rng.randf_range(-0.55, 0.55))
			var h := rng.randf_range(0.2, 0.5)
			var q := p + Vector3(rng.randf_range(-0.08, 0.08), h, rng.randf_range(-0.08, 0.08))
			tube(s, [p, q], [0.014, 0.01], 3, Bake.CLOTH, Color(0.24, 0.36, 0.14), 1)
			ball(s, q, Vector3(0.09, 0.05, 0.09), 6, 4, Bake.CLOTH, [Color(0.36, 0.5, 0.86), Color(0.92, 0.88, 0.74), Color(0.86, 0.46, 0.5), Color(0.9, 0.7, 0.24)][rng.randi() % 4])
			if i % 2 == 0: tri(s, p, p + Vector3(0.16, 0.12, 0.05), p + Vector3(0.05, 0.2, -0.06), p - Vector3(0, 1, 0), _c(Color(0.22, 0.34, 0.13), Bake.CLOTH)))
	make("stair_house", func(s: Bake.Soup) -> void:       # over the stairs up, for one sees it above the wall. Origin at the sill
		for k: float in [-1.0, 1.0]: for i in 8: for j in 8:                                    # courses of stone, not one block
			var off := 0.5 * (i % 2)
			box(s, Vector3(0.3, 0.6, 0.99), at(Vector3(k * (2.0 + rng.randf_range(0.0, 0.06)), 0.3 + i * 0.61, -0.75 - j * 0.98 + off * 0.5)), Bake.ASHLAR, STONE * rng.randf_range(0.8, 1.08))
		for z: float in [-0.36, -8.2]: for i in 8: for j in 4:
			box(s, Vector3(1.0, 0.6, 0.3), at(Vector3(-1.6 + j * 1.07, 0.3 + i * 0.61, z)), Bake.ASHLAR, STONE * rng.randf_range(0.8, 1.08))
		for k: float in [-1.0, 1.0]: for i in 5: for j in 9:                                    # slates in courses
			var u := (i + 0.5) / 5.0
			box(s, Vector3(0.66, 0.08, 0.96), at(Vector3(k * lerpf(2.4, 0.2, u), lerpf(4.85, 6.35, u) + 0.05 * (i % 2), -0.4 - j * 0.99 + 0.3 * (i % 2)), Vector3(0, 0, -k * 0.62)), Bake.ROCK, SLATE * rng.randf_range(0.8, 1.15))
		for z: float in [-0.36, -8.2]:                                                           # gables
			for k: float in [0.0, 1.0]: tri(s, Vector3(-2.2, 4.8, z - 0.14 + 0.28 * k), Vector3(2.2, 4.8, z - 0.14 + 0.28 * k), Vector3(0, 6.3, z - 0.14 + 0.28 * k), Vector3(0, 5.2, z), _c(STONE, Bake.ASHLAR))
		tube(s, [Vector3(0, 6.45, 0.1), Vector3(0, 6.45, -8.7)], [0.12, 0.12], 6, Bake.ROCK, SLATE, 1))
	make("mushroom_bed", func(s: Bake.Soup) -> void:      # logs she grew them on, as on the mountain
		for e: Array in [[Vector3(-0.2, 0.22, 0), 0.1, 1.5], [Vector3(0.3, 0.2, 0.62), -0.25, 1.3], [Vector3(0.0, 0.55, 0.3), 0.3, 1.2]]:
			var d: Vector3 = Vector3(cos(e[1]), 0, sin(e[1])) * e[2] * 0.75
			tube(s, [e[0] - d, e[0] + d], [0.24, 0.21], 9, Bake.BARK, STONE, 1, 0.05)
			for i in 9:
				var p: Vector3 = e[0] + d * rng.randf_range(-0.9, 0.9) + Vector3(rng.randf_range(-0.12, 0.12), 0.19, rng.randf_range(-0.12, 0.12))
				var h := rng.randf_range(0.07, 0.2)
				tube(s, [p, p + Vector3.UP * h], [0.035, 0.028], 5, Bake.BONE, Color(0.72, 0.64, 0.5), 1)
				lathe(s, [[-0.01, 0.03], [-0.02, 0.12], [0.03, 0.115], [0.08, 0.06], [0.095, 0.0]], 8, Bake.BONE, Color(0.6, 0.33, 0.18), at(p + Vector3.UP * h, Vector3.ZERO, rng.randf_range(0.8, 1.5))))
	make("stone_bench", func(s: Bake.Soup) -> void:
		box(s, Vector3(2.4, 0.16, 0.7), at(Vector3(0, 0.55, 0)), Bake.MARBLE, Color(0.62, 0.61, 0.56))
		for x: float in [-0.85, 0.85]: box(s, Vector3(0.3, 0.5, 0.56), at(Vector3(x, 0.25, 0)), Bake.MARBLE, Color(0.55, 0.54, 0.5))
		hull(s, 14, 10, func(u: float, v: float) -> Vector3:                                     # a shawl left on it
			var z := lerpf(-0.36, 0.4, minf(v * 1.6, 1.0))
			var x := 0.6 + (u - 0.5) * (0.62 + 0.1 * sin(v * 9.0)) + 0.06 * sin(v * 5.0)
			return Vector3(x, 0.655 + 0.012 * sin(u * 31.0 + v * 5.0) - maxf(0.0, v - 0.625) * 0.95, z + 0.025 * sin(u * 26.0) * maxf(0.0, v - 0.6) * 3.0), Bake.CLOTH, Color(0.3, 0.34, 0.46)))
	make("fountain", func(s: Bake.Soup) -> void:          # water at 0.55, r = 1.3
		var w := Color(0.62, 0.61, 0.57)
		lathe(s, [[0.0, 1.6], [0.12, 1.6], [0.14, 1.5], [0.6, 1.5], [0.72, 1.62], [0.74, 1.3], [0.2, 1.25], [0.2, 0.0]], 12, Bake.MARBLE, w)
		lathe(s, [[0.2, 0.26], [0.5, 0.18], [1.25, 0.15], [1.35, 0.5], [1.5, 0.72], [1.54, 0.66], [1.42, 0.3], [1.42, 0.0]], 12, Bake.MARBLE, w))


# --- 71, the Servants' Passage ------------------------------------------------------------------------------
func passage() -> void:
	make("gold_cracks", func(s: Bake.Soup) -> void:       # light of the Gilded Court between the boards; back at z = 0.3
		s.glow = 1.7
		box(s, Vector3(2.3, 3.0, 0.03), at(Vector3(0, 1.75, 0.39)), Bake.BONE, Color(1.0, 0.62, 0.2))
		s.glow = 0.0
		for i in 6: plank(s, Vector3(0.34, 3.2, 0.07), Vector3(-0.98 + i * 0.4, 1.75, 0.45), Vector3(0, 0, rng.randf_range(-0.03, 0.03)), DARKWOOD * 1.1)
		for y: float in [0.7, 2.9]: plank(s, Vector3(2.4, 0.16, 0.08), Vector3(0, y, 0.51), Vector3(0, 0, rng.randf_range(-0.03, 0.03)), DARKWOOD), 0.5, false)
	make("washing", func(s: Bake.Soup) -> void:           # a line across a passage, 7.6 m, at 3.1 m
		tube(s, [Vector3(-3.8, 3.4, 0), Vector3(0, 3.1, 0), Vector3(3.8, 3.4, 0)], [0.02, 0.02, 0.02], 4, Bake.CLOTH, Color(0.5, 0.42, 0.3), 4)
		for e: Array in [[-2.4, 1.3, LINEN], [-0.75, 1.1, Color(0.46, 0.12, 0.11)], [0.9, 1.4, LINEN * 0.92], [2.5, 1.0, Color(0.55, 0.45, 0.2)]]:
			var from := s.v.size()
			drape(s, e[1], 3.16, 1.25, 0.0, e[2], 0.05)
			for i in range(from, s.v.size()): s.v[i].x += e[0], 0.4, false)
	make("stove", func(s: Bake.Soup) -> void:
		for x: float in [-0.5, 0.5]:
			for z: float in [-0.35, 0.35]: lathe(s, [[0.0, 0.07], [0.22, 0.05]], 6, Bake.METAL, IRON, at(Vector3(x, 0, z)))
		box(s, Vector3(1.3, 0.95, 0.95), at(Vector3(0, 0.68, 0)), Bake.METAL, IRON)
		box(s, Vector3(1.46, 0.09, 1.1), at(Vector3(0, 1.2, 0)), Bake.METAL, IRON * 1.2)
		tube(s, [Vector3(0.3, 1.2, -0.25), Vector3(0.3, 4.6, -0.25)], [0.14, 0.14], 9, Bake.METAL, IRON * 0.9, 1)
		s.glow = 3.0
		for i in 4: box(s, Vector3(0.52, 0.05, 0.03), at(Vector3(-0.05, 0.52 + i * 0.12, 0.485)), Bake.BONE, Color(1.0, 0.46, 0.12))
		s.glow = 0.0
		_urn(s, Color(0.5, 0.28, 0.18), Bake.METAL, 0.42, 0.2, at(Vector3(-0.3, 1.24, 0.1))))
	make("linen", func(s: Bake.Soup) -> void:
		lathe(s, [[0.0, 0.42], [0.45, 0.58], [0.5, 0.6], [0.5, 0.52], [0.3, 0.0]], 12, Bake.CLOTH, Color(0.5, 0.38, 0.22), Transform3D.IDENTITY, 0.06)
		for i in 6: ball(s, Vector3(sin(i * 1.1) * 0.24, 0.5 + 0.05 * (i % 3), cos(i * 1.1) * 0.24), Vector3(0.26, 0.16, 0.22), 9, 5, Bake.CLOTH, LINEN * rng.randf_range(0.8, 1.05)))


# --- 81, the Broken Balcony -----------------------------------------------------------------------------------
func balcony() -> void:
	# The valley's houses and trees are hundreds of metres away: a third of their triangles will do
	for id: String in ["house_a", "house_b", "pine_a", "wall_tower", "gatehouse"]:
		var full: ArrayMesh = load(Bake.OUT + id + ".res")
		var few := ImporterMesh.new()
		few.add_surface(Mesh.PRIMITIVE_TRIANGLES, full.surface_get_arrays(0), [], {}, null, "", 0)
		few.generate_lods(60.0, 25.0, [])
		var arrays := full.surface_get_arrays(0)
		arrays[Mesh.ARRAY_INDEX] = few.get_surface_lod_indices(0, 1 if id == "pine_a" else 0)
		var far := ArrayMesh.new()
		far.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, full.surface_get_format(0) & Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES)
		b.save(far, "far_" + id)
	make("broken_edge", func(s: Bake.Soup) -> void:       # one tile's length of floor broken off, along x, falling away toward -Z
		for i in 9:
			var x := -1.8 + i * 0.45
			var out := rng.randf_range(0.2, 1.3)
			box(s, Vector3(0.5, rng.randf_range(0.3, 0.6), out), at(Vector3(x, -0.26, -out * 0.5), Vector3(rng.randf_range(0.0, 0.14), rng.randf_range(-0.12, 0.12), 0)), Bake.ASHLAR, STONE * rng.randf_range(0.85, 1.1))
		box(s, Vector3(4.0, 1.4, 0.5), at(Vector3(0, -1.0, 0.1)), Bake.ASHLAR, STONE * 0.7)
		for i in 4: rock(s, Vector3(rng.randf_range(-1.7, 1.7), 0.1, rng.randf_range(0.0, 0.5)), Vector3.ONE * rng.randf_range(0.14, 0.32), Bake.ASHLAR, STONE))
	make("campfire", func(s: Bake.Soup) -> void:
		for i in 9:
			var a := i * TAU / 9.0
			rock(s, Vector3(sin(a) * 0.62, 0.08, cos(a) * 0.62), Vector3(0.18, 0.14, 0.18), Bake.ROCK, STONE)
		logs(s, 0.5))


# --- 91, the Ember Keeper's Room --------------------------------------------------------------------------------
func keeper() -> void:
	make("keeper_bed", func(s: Bake.Soup) -> void:
		for x: float in [-0.7, 0.7]: plank(s, Vector3(0.1, 0.32, 2.4), Vector3(x, 0.42, 0))
		plank(s, Vector3(1.5, 1.1, 0.1), Vector3(0, 0.55, -1.2))
		plank(s, Vector3(1.5, 0.7, 0.1), Vector3(0, 0.35, 1.2))
		box(s, Vector3(1.3, 0.22, 2.3), at(Vector3(0, 0.55, 0)), Bake.CLOTH, LINEN * 0.9)
		box(s, Vector3(1.38, 0.1, 1.6), at(Vector3(0, 0.68, 0.32)), Bake.CLOTH, Color(0.4, 0.17, 0.11))
		ball(s, Vector3(0, 0.74, -0.82), Vector3(0.42, 0.13, 0.22), 10, 6, Bake.CLOTH, LINEN))
	make("great_lens", func(s: Bake.Soup) -> void:        # ground glass in a brass ring, spare for the lantern above; cracked
		plank(s, Vector3(1.9, 0.2, 0.8), Vector3(0, 0.1, 0), Vector3.ZERO, DARKWOOD)
		for k: float in [-1.0, 1.0]: tube(s, [Vector3(k * 0.85, 0.15, 0), Vector3(k * 1.08, 1.0, 0), Vector3(k * 1.06, 1.5, 0)], [0.08, 0.07, 0.09], 7, Bake.METAL, BRASS)
		ring(s, at(Vector3(0, 1.5, 0)), 1.02, 0.09, Bake.METAL, BRASS, 0.0, TAU, 28)
		s.glow = 0.5
		ball(s, Vector3(0, 1.5, 0), Vector3(0.98, 0.98, 0.17), 24, 12, Bake.MARBLE, Color(0.86, 0.62, 0.44))
		s.glow = 0.0
		for e: Array in [[0.0, 0.9], [0.9, 0.7], [2.2, 0.95], [3.9, 0.8], [5.1, 0.6]]:
			for z: float in [-0.18, 0.18]: tube(s, [Vector3(0.1, 1.55, z), Vector3(0.1 + sin(e[0] + 0.25) * 0.4 * e[1], 1.55 + cos(e[0] + 0.25) * 0.4 * e[1], z * 0.93), Vector3(sin(e[0]) * e[1], 1.5 + cos(e[0]) * e[1], z * 0.35)], [0.014, 0.012, 0.008], 4, Bake.METAL, Color(0.1, 0.08, 0.08), 1))
	make("fire_bowl", func(s: Bake.Soup) -> void:         # flame at 0.95
		for i in 3:
			var a := i * TAU / 3.0
			tube(s, [Vector3(sin(a) * 0.5, 0, cos(a) * 0.5), Vector3(sin(a) * 0.24, 0.5, cos(a) * 0.24), Vector3(sin(a) * 0.44, 0.85, cos(a) * 0.44)], [0.045, 0.035, 0.035], 5, Bake.METAL, IRON)
		lathe(s, [[0.6, 0.0], [0.62, 0.25], [0.78, 0.48], [0.9, 0.55], [0.92, 0.5], [0.8, 0.0]], 14, Bake.METAL, BRASS)
		s.glow = 2.6
		for i in 8: rock(s, Vector3(rng.randf_range(-0.25, 0.25), 0.86, rng.randf_range(-0.25, 0.25)), Vector3.ONE * 0.1, Bake.BONE, Color(1.0, 0.36, 0.08))
		s.glow = 0.0)
	make("orders", func(s: Bake.Soup) -> void:            # the keeper's work table: tongs, oil, a ledger
		plank(s, Vector3(2.0, 0.1, 0.9), Vector3(0, 0.95, 0))
		for x: float in [-0.88, 0.88]:
			for z: float in [-0.34, 0.34]: plank(s, Vector3(0.1, 0.92, 0.1), Vector3(x, 0.46, z))
		book(s, at(Vector3(-0.5, 1.06, 0.05), Vector3(0, 0.2, 0)), Vector3(0.46, 0.1, 0.6))
		_urn(s, BRASS, Bake.METAL, 0.42, 0.17, at(Vector3(0.62, 1.0, -0.1)))
		_lamp(s, at(Vector3(0.15, 1.0, -0.15), Vector3.ZERO, 0.8), false)
		for k: float in [-0.03, 0.03]: tube(s, [Vector3(0.1, 1.03, 0.3 + k), Vector3(0.85, 1.03, 0.25 - k)], [0.02, 0.016], 5, Bake.METAL, IRON, 1))

extends "res://tools/bake_looks.gd"
## What the bosses carry, wear and raise from the floor. scripts/data/bosses.gd says who uses what.
## Run through tools/bake_art.gd ("-- bosses" for only these).
## Weapons lie along +Y with the grip at the origin. What is worn is modelled in place on a standing figure: neck at 1.55, crown of the head at 2.15.

const BLUE_ICE := Color(0.42, 0.58, 0.74)
const COAL := Color(1.0, 0.42, 0.1)


func bake(baker: SceneTree) -> void:
	b = baker
	weapons()
	worn()
	raised()


## Row of points around the head: fn(place, outward, share of the circle).
func around(n: int, y: float, r: float, fn: Callable, from := 0.0, to := TAU) -> void:
	for i in n:
		var a := lerpf(from, to, float(i) / (n if is_equal_approx(to - from, TAU) else n - 1))
		fn.call(Vector3(sin(a) * r, y, cos(a) * r), Vector3(sin(a), 0, cos(a)), i)


func weapons() -> void:
	make("boss_ice_staff", func(s: Bake.Soup) -> void:
		tube(s, [Vector3(0, -0.9, 0), Vector3(0.02, 0.3, 0), Vector3(-0.02, 1.35, 0)], [0.04, 0.045, 0.05], 7, Bake.METAL, Color(0.6, 0.66, 0.74), 2)
		s.glow = 0.5
		gem(s, Vector3(0, 1.3, 0), Vector3(0, 1, 0), 0.13, 0.85, Bake.MARBLE, BLUE_ICE)
		for i in 5:
			var a := i * TAU / 5.0
			gem(s, Vector3(sin(a) * 0.08, 1.22, cos(a) * 0.08), Vector3(sin(a) * 0.9, 1, cos(a) * 0.9), 0.06, 0.4, Bake.MARBLE, BLUE_ICE, 5)
		s.glow = 0.0, 0.4, false)
	make("boss_anchor", func(s: Bake.Soup) -> void:
		var rust := Color(0.6, 0.47, 0.38)
		tube(s, [Vector3(0, -0.6, 0), Vector3(0, 1.75, 0)], [0.055, 0.075], 8, Bake.METAL, rust, 1)
		tube(s, [Vector3(-0.72, 1.12, 0), Vector3(-0.52, 1.6, 0), Vector3(0, 1.82, 0), Vector3(0.52, 1.6, 0), Vector3(0.72, 1.12, 0)], [0.035, 0.08, 0.11, 0.08, 0.035], 8, Bake.METAL, rust)
		for k: float in [-1.0, 1.0]:
			for z: float in [-1.0, 1.0]: tri(s, Vector3(k * 0.86, 1.28, 0), Vector3(k * 0.5, 1.22, 0.1 * z), Vector3(k * 0.72, 0.86, 0), Vector3(k * 0.7, 1.15, -0.15 * z), _c(rust * 1.1, Bake.METAL))
		tube(s, [Vector3(-0.42, -0.3, 0), Vector3(0.42, -0.3, 0)], [0.045, 0.045], 6, Bake.WOOD, DARKWOOD, 1)
		ring(s, at(Vector3(0, -0.72, 0)), 0.14, 0.03, Bake.METAL, rust, 0.0, TAU, 12), 0.4, false)
	make("boss_quill", func(s: Bake.Soup) -> void:
		tube(s, [Vector3(0, -0.45, 0), Vector3(0, 0.6, 0.02), Vector3(0.05, 1.6, 0.12)], [0.02, 0.035, 0.012], 6, Bake.BONE, IVORY * 1.2, 2)
		for i in 9:                                    # vanes, shorter toward the tip
			var y := 0.35 + i * 0.14
			var w := 0.24 * sin((i + 1.6) / 11.0 * PI)
			for k: float in [-1.0, 1.0]:
				for z: float in [-1.0, 1.0]: tri(s, Vector3(0, y, 0.02), Vector3(0, y + 0.19, 0.03), Vector3(k * w, y + 0.24, 0.03), Vector3(k * 0.1, y + 0.1, z), _c(Color(0.62, 0.6, 0.68), Bake.CLOTH))
		s.glow = 0.4
		gem(s, Vector3(0, -0.42, 0), Vector3(0, -1, 0), 0.04, 0.2, Bake.MARBLE, Color(0.12, 0.12, 0.3), 4)
		s.glow = 0.0, 0.3, false)
	make("boss_candle", func(s: Bake.Soup) -> void:        # its flame is separate: the copies carry it unlit
		tube(s, [Vector3(0, -0.35, 0), Vector3(0, 0.62, 0)], [0.05, 0.04], 7, Bake.METAL, GOLD, 1)
		lathe(s, [[-0.35, 0.0], [-0.34, 0.16], [-0.3, 0.05]], 10, Bake.METAL, GOLD)
		lathe(s, [[0.6, 0.04], [0.63, 0.24], [0.68, 0.26], [0.65, 0.05]], 12, Bake.METAL, GOLD)
		lathe(s, [[0.64, 0.13], [0.9, 0.115], [1.2, 0.1], [1.21, 0.0]], 9, Bake.BONE, WAX)
		for i in s.v.size(): s.v[i] *= 0.72, 0.3, false)
	make("boss_shade_scythe", func(s: Bake.Soup) -> void:
		tube(s, [Vector3(0, -0.9, 0), Vector3(0.04, 0.4, 0), Vector3(-0.03, 1.5, 0)], [0.035, 0.045, 0.04], 7, Bake.WOOD, DARKWOOD * 0.7, 2)
		s.glow = 0.35
		var last := []
		for i in 9:
			var t := i / 8.0
			var mid := Vector3(-0.05 - 1.15 * sin(t * 1.35), 1.48 - 0.75 * (1.0 - cos(t * 1.35)), 0)
			var out := Vector3(-sin(t * 1.35) * 0.45, 1.0, 0).normalized()
			var w := 0.16 * (1.0 - t * 0.92)
			var here := [mid + out * w, mid + Vector3(0, 0, 0.03 * (1.0 - t)), mid - out * w * 0.8, mid - Vector3(0, 0, 0.03 * (1.0 - t))]
			if not last.is_empty():
				for k in 4:
					var j := (k + 1) % 4
					var inside: Vector3 = (mid + (last[1] + last[3]) * 0.5) * 0.5
					tri(s, last[k], last[j], here[j], inside, _c(Color(0.62, 0.52, 0.85), Bake.METAL))
					tri(s, last[k], here[j], here[k], inside, _c(Color(0.62, 0.52, 0.85), Bake.METAL))
			last = here
		s.glow = 0.0, 0.3, false)
	make("boss_root_staff", func(s: Bake.Soup) -> void:
		for i in 3:
			var a := i * TAU / 3.0
			var pts := []
			for k in 7: pts.append(Vector3(sin(a + k * 0.9) * 0.05, -0.95 + k * 0.38, cos(a + k * 0.9) * 0.05))
			tube(s, pts, [0.03, 0.05, 0.05, 0.05, 0.055, 0.06, 0.03], 5, Bake.BARK, STONE, 2, 0.05)
		for i in 5:
			var a := i * TAU / 5.0
			tube(s, [Vector3(sin(a) * 0.05, 1.2, cos(a) * 0.05), Vector3(sin(a) * 0.3, 1.45, cos(a) * 0.3), Vector3(sin(a + 0.5) * 0.24, 1.75, cos(a + 0.5) * 0.24), Vector3(sin(a + 1.0) * 0.05, 1.95, cos(a + 1.0) * 0.05)], [0.045, 0.04, 0.03, 0.01], 5, Bake.BARK, STONE, 2)
		s.glow = 2.2
		ball(s, Vector3(0, 1.55, 0), Vector3.ONE * 0.15, 9, 7, Bake.BONE, Color(0.62, 0.85, 0.2))
		s.glow = 0.0, 0.3, false)
	make("boss_kingsword", func(s: Bake.Soup) -> void:
		var steel := Color(0.72, 0.7, 0.66)
		tube(s, [Vector3(0, -0.4, 0), Vector3(0, 0.12, 0)], [0.04, 0.045], 7, Bake.LEATHER, Color(0.4, 0.12, 0.1), 1)
		ball(s, Vector3(0, -0.44, 0), Vector3.ONE * 0.085, 8, 6, Bake.METAL, GOLD)
		tube(s, [Vector3(-0.42, 0.24, 0), Vector3(-0.2, 0.15, 0), Vector3(0, 0.13, 0), Vector3(0.2, 0.15, 0), Vector3(0.42, 0.24, 0)], [0.03, 0.05, 0.07, 0.05, 0.03], 6, Bake.METAL, GOLD, 2)
		for k: float in [-1.0, 1.0]:
			for z: float in [-1.0, 1.0]:
				var edge := [Vector3(k * 0.13, 0.18, 0), Vector3(k * 0.1, 1.55, 0), Vector3(0, 2.0, 0)]
				var mid := [Vector3(0, 0.18, 0.035 * z), Vector3(0, 1.55, 0.03 * z), Vector3(0, 2.0, 0)]
				tri(s, edge[0], edge[1], mid[1], Vector3(k * 0.04, 0.8, 0), _c(steel, Bake.METAL))
				tri(s, edge[0], mid[1], mid[0], Vector3(k * 0.04, 0.8, 0), _c(steel, Bake.METAL))
				tri(s, edge[1], edge[2], mid[1], Vector3(k * 0.03, 1.6, 0), _c(steel, Bake.METAL))
		s.glow = 1.2
		gem(s, Vector3(0, 0.1, 0.05), Vector3(0, 0, 1), 0.05, 0.07, Bake.MARBLE, Color(0.75, 0.12, 0.1), 5)
		s.glow = 0.0, 0.3, false)
	make("boss_hammer", func(s: Bake.Soup) -> void:
		tube(s, [Vector3(0, -0.7, 0), Vector3(0, 1.4, 0)], [0.05, 0.06], 7, Bake.METAL, IRON, 1)
		for k: float in [-1.0, 1.0]:
			for i in 5: gem(s, Vector3(k * 0.08, 1.45, 0) + Vector3(0, sin(i * 1.3), cos(i * 1.3)) * 0.16, Vector3(k, sin(i * 1.3) * 0.25, cos(i * 1.3) * 0.25), 0.17, rng.randf_range(0.5, 0.72), Bake.GLASS, STONE, 5)
		s.glow = 3.2
		ball(s, Vector3(0, 1.45, 0), Vector3(0.26, 0.24, 0.24), 9, 7, Bake.BONE, COAL)
		s.glow = 0.0, 0.3, false)


func worn() -> void:
	make("boss_ice_crown", func(s: Bake.Soup) -> void:
		s.glow = 0.45
		around(11, 2.0, 0.4, func(p: Vector3, o: Vector3, i: int) -> void:
			gem(s, p, o * 0.45 + Vector3.UP, 0.055, 0.32 + 0.3 * absf(cos(i * TAU / 22.0 + 0.0)) * (1.0 if o.z > -0.2 else 0.5), Bake.MARBLE, BLUE_ICE, 5))
		s.glow = 0.0, 0.3, false)
	make("boss_tricorn", func(s: Bake.Soup) -> void:
		var felt := Color(0.16, 0.2, 0.2)
		var brim := func(u: float, v: float) -> Vector3:
			var a := u * TAU
			var tri_r := 0.68 - 0.17 * absf(cos(a * 1.5))
			var r := lerpf(0.36, tri_r, v)
			return Vector3(sin(a) * r, 2.03 + smoothstep(0.35, 1.0, v) * (0.34 - 0.24 * absf(cos(a * 1.5)) * 0.0 - 0.3 * pow(absf(sin(a * 1.5)), 6.0)), cos(a) * r)
		hull(s, 30, 4, brim, Bake.LEATHER, felt)
		hull(s, 30, 4, func(u: float, v: float) -> Vector3: return brim.call(1.0 - u, v) - Vector3(0, 0.03, 0), Bake.LEATHER, felt * 0.8)
		lathe(s, [[2.0, 0.37], [2.2, 0.36], [2.34, 0.29], [2.38, 0.0]], 14, Bake.LEATHER, felt)
		ring(s, at(Vector3(0, 2.08, 0), Vector3(PI / 2, 0, 0)), 0.375, 0.03, Bake.METAL, GOLD, 0.0, TAU, 18)
		s.glow = 0.8
		for i in 4: ball(s, Vector3(0.2 + i * 0.07, 2.2 + 0.05 * (i % 2), 0.3 - i * 0.06), Vector3.ONE * (0.05 - i * 0.006), 6, 5, Bake.BONE, Color(0.2, 0.75, 0.6))
		s.glow = 0.0, 0.3, false)
	make("boss_barnacles", func(s: Bake.Soup) -> void:
		var coral := Color(0.55, 0.28, 0.24)
		for k: float in [-1.0, 1.0]:
			for i in 6:
				var a := i * 1.05
				ball(s, Vector3(k * (0.34 + 0.05 * sin(a)), 1.46 + 0.05 * cos(a * 2.0), 0.1 * cos(a)), Vector3.ONE * rng.randf_range(0.06, 0.11), 7, 5, Bake.BONE, IVORY * rng.randf_range(0.6, 0.9))
		for i in 4: tube(s, [Vector3(-0.36, 1.48, -0.02), Vector3(-0.42 - i * 0.05, 1.68 + 0.05 * i, 0.12 - i * 0.09), Vector3(-0.44 - i * 0.09, 1.92 + 0.04 * (i % 2), 0.2 - i * 0.14)], [0.045, 0.035, 0.012], 5, Bake.BONE, coral, 2)
		for i in 5: tube(s, [Vector3(-0.3 + i * 0.15, 1.38, 0.24), Vector3(-0.32 + i * 0.16, 1.1, 0.33), Vector3(-0.3 + i * 0.15, 0.78 - 0.08 * (i % 2), 0.3)], [0.03, 0.035, 0.01], 4, Bake.CLOTH, Color(0.13, 0.3, 0.2), 2), 0.3, false)
	make("boss_shade_horns", func(s: Bake.Soup) -> void:
		s.glow = 0.12
		for k: float in [-1.0, 1.0]:
			tube(s, [Vector3(k * 0.24, 2.08, 0.05), Vector3(k * 0.46, 2.3, 0.0), Vector3(k * 0.42, 2.62, -0.08), Vector3(k * 0.2, 2.86, -0.02)], [0.075, 0.06, 0.04, 0.008], 6, Bake.BONE, Color(0.22, 0.17, 0.32), 3)
		s.glow = 0.0, 0.3, false)
	make("boss_antlers", func(s: Bake.Soup) -> void:
		for i in 9:                                 # wreath of twigs
			var a := i * TAU / 9.0
			tube(s, [Vector3(sin(a) * 0.36, 1.98, cos(a) * 0.34), Vector3(sin(a + 0.4) * 0.42, 2.08, cos(a + 0.4) * 0.4), Vector3(sin(a + 0.9) * 0.37, 2.0, cos(a + 0.9) * 0.35)], [0.03, 0.045, 0.02], 5, Bake.BARK, STONE, 2)
		for k: float in [-1.0, 1.0]:
			var stem := [Vector3(k * 0.24, 2.06, -0.04), Vector3(k * 0.44, 2.4, -0.1), Vector3(k * 0.7, 2.66, -0.06), Vector3(k * 0.78, 3.0, 0.04)]
			tube(s, stem, [0.075, 0.06, 0.045, 0.01], 6, Bake.BARK, STONE, 3)
			for e: Array in [[1, Vector3(k * 0.2, 0.36, 0.16)], [2, Vector3(k * 0.32, 0.1, 0.1)], [1, Vector3(k * 0.36, 0.06, -0.1)], [2, Vector3(-k * 0.06, 0.34, -0.1)]]:
				tube(s, [stem[e[0]], stem[e[0]] + e[1] * 0.5 + Vector3(0, 0.03, 0), stem[e[0]] + e[1]], [0.045, 0.03, 0.008], 5, Bake.BARK, STONE, 2)
			s.glow = 1.8
			for e: Vector3 in [stem[1] + Vector3(k * 0.2, 0.36, 0.16), stem[2] + Vector3(k * 0.32, 0.1, 0.1), stem[3]]: ball(s, e, Vector3.ONE * 0.05, 6, 5, Bake.BONE, Color(0.7, 0.85, 0.2))
			s.glow = 0.0, 0.3, false)
	make("boss_briar", func(s: Bake.Soup) -> void:
		for k: float in [-1.0, 1.0]:
			for i in 4:
				var z := -0.16 + i * 0.1
				tube(s, [Vector3(k * 0.12, 1.5, z), Vector3(k * 0.4, 1.58, z), Vector3(k * (0.58 + 0.04 * i), 1.42, z * 1.4), Vector3(k * (0.6 + 0.05 * i), 1.12, z * 1.7)], [0.06, 0.07, 0.05, 0.01], 5, Bake.BARK, STONE, 2)
			for i in 3: gem(s, Vector3(k * (0.3 + i * 0.12), 1.58 - i * 0.03, -0.05 + i * 0.05), Vector3(k * 0.5 * i, 1, 0), 0.035, 0.24, Bake.BARK, STONE * 0.8, 4), 0.3, false)
	make("boss_crown", func(s: Bake.Soup) -> void:
		var gold := Color(0.8, 0.64, 0.3)
		lathe(s, [[2.02, 0.39], [2.02, 0.42], [2.16, 0.43], [2.18, 0.4], [2.04, 0.37]], 20, Bake.METAL, gold)
		around(8, 2.14, 0.41, func(p: Vector3, o: Vector3, i: int) -> void:
			gem(s, p, o * 0.25 + Vector3.UP, 0.06, 0.42 if i % 2 == 0 else 0.26, Bake.METAL, gold, 4)
			s.glow = 1.4
			ball(s, p + o * 0.03 - Vector3(0, 0.04, 0), Vector3.ONE * 0.035, 6, 4, Bake.MARBLE, Color(0.7, 0.1, 0.1) if i % 2 == 0 else Color(0.12, 0.3, 0.6))
			s.glow = 0.0), 0.3, false)
	make("boss_shard_crown", func(s: Bake.Soup) -> void:
		for i in 13:
			var a := lerpf(-2.6, 2.6, i / 12.0) + PI
			gem(s, Vector3(sin(a) * 0.36, 2.0 - 0.12 * absf(i - 6) / 6.0, cos(a) * 0.32), Vector3(sin(a) * 0.9, 1.1, cos(a) * 0.9 - 0.3), 0.09, rng.randf_range(0.55, 0.95), Bake.GLASS, STONE, 5)
		s.glow = 3.0
		for i in 6:
			var a := i * 1.05 + 0.3
			gem(s, Vector3(sin(a) * 0.3, 2.1, cos(a) * 0.28), Vector3(sin(a) * 0.4, 1, cos(a) * 0.4), 0.04, 0.3, Bake.BONE, COAL, 4)
		s.glow = 0.0, 0.3, false)
	make("boss_shards", func(s: Bake.Soup) -> void:
		for k: float in [-1.0, 1.0]:
			for i in 6: gem(s, Vector3(k * (0.3 + 0.05 * (i % 3)), 1.48, -0.18 + i * 0.07), Vector3(k * (0.5 + 0.2 * (i % 3)), 1, -0.4 + i * 0.16), 0.09, rng.randf_range(0.35, 0.7), Bake.GLASS, STONE, 5)
			s.glow = 2.6
			gem(s, Vector3(k * 0.34, 1.5, 0), Vector3(k * 0.7, 1, 0.1), 0.06, 0.36, Bake.BONE, COAL, 4)
			s.glow = 0.0
		s.glow = 3.0
		gem(s, Vector3(0, 1.02, 0.24), Vector3(0, 1, 0.25), 0.11, 0.4, Bake.BONE, COAL, 5)       # what is left of the Ember, in his chest
		s.glow = 0.0, 0.3, false)


## Things that come out of the floor. Spikes: a 2.2 m stretch of lane along +Z.
func raised() -> void:
	make("boss_root_spikes", func(s: Bake.Soup) -> void:
		for i in 7:
			var p := Vector3(rng.randf_range(-0.6, 0.6), -0.2, -1.0 + i * 0.32)
			var up := Vector3(rng.randf_range(-0.5, 0.5), rng.randf_range(1.2, 2.3), rng.randf_range(-0.4, 0.7))
			tube(s, [p, p + up * 0.5 + Vector3(up.z, 0, up.x) * 0.25, p + up], [0.2, 0.12, 0.01], 5, Bake.BARK, STONE, 2, 0.06))
	make("boss_ice_spikes", func(s: Bake.Soup) -> void:
		s.glow = 0.3
		for i in 7: gem(s, Vector3(rng.randf_range(-0.55, 0.55), -0.2, -1.0 + i * 0.33), Vector3(rng.randf_range(-0.35, 0.35), 1, rng.randf_range(-0.2, 0.5)), rng.randf_range(0.16, 0.28), rng.randf_range(1.1, 2.3), Bake.MARBLE, BLUE_ICE, 5)
		s.glow = 0.0)
	make("boss_glass_spikes", func(s: Bake.Soup) -> void:
		for i in 7: gem(s, Vector3(rng.randf_range(-0.55, 0.55), -0.2, -1.0 + i * 0.33), Vector3(rng.randf_range(-0.35, 0.35), 1, rng.randf_range(-0.2, 0.5)), rng.randf_range(0.16, 0.3), rng.randf_range(1.1, 2.4), Bake.GLASS, STONE, 5)
		s.glow = 3.0
		for i in 3: gem(s, Vector3(rng.randf_range(-0.3, 0.3), -0.1, -0.7 + i * 0.7), Vector3(rng.randf_range(-0.2, 0.2), 1, 0.1), 0.1, rng.randf_range(0.8, 1.3), Bake.BONE, COAL, 4)
		s.glow = 0.0)
	make("boss_blades", func(s: Bake.Soup) -> void:
		s.glow = 0.5
		for i in 4:
			var xf := at(Vector3(rng.randf_range(-0.4, 0.4), 0.8, -0.85 + i * 0.55), Vector3(rng.randf_range(-0.2, 0.3), rng.randf_range(-0.6, 0.6), rng.randf_range(-0.2, 0.2)))
			for z: float in [-1.0, 1.0]:
				for k: float in [-1.0, 1.0]:
					tri(s, xf * Vector3(k * 0.17, -1.0, 0), xf * Vector3(k * 0.12, 0.9, 0), xf * Vector3(0, 0.9, 0.04 * z), xf * Vector3.ZERO, _c(Color(0.5, 0.6, 0.85), Bake.METAL))
					tri(s, xf * Vector3(k * 0.17, -1.0, 0), xf * Vector3(0, 0.9, 0.04 * z), xf * Vector3(0, -1.0, 0.05 * z), xf * Vector3.ZERO, _c(Color(0.5, 0.6, 0.85), Bake.METAL))
					tri(s, xf * Vector3(k * 0.12, 0.9, 0), xf * Vector3(0, 1.35, 0), xf * Vector3(0, 0.9, 0.04 * z), xf * Vector3(0, 0.95, 0), _c(Color(0.5, 0.6, 0.85), Bake.METAL))
		s.glow = 0.0)
	make("boss_chain", func(s: Bake.Soup) -> void:          # 10 m along +Z, the anchor at its end
		var rust := Color(0.6, 0.47, 0.38)
		for i in 26: ring(s, at(Vector3(0, 0, i * 0.36), Vector3(0, PI / 2, i * PI / 2)), 0.17, 0.045, Bake.METAL, rust, 0.0, TAU, 7)
		tube(s, [Vector3(0, 0, 8.6), Vector3(0, 0, 10.0)], [0.09, 0.11], 7, Bake.METAL, rust, 1)
		tube(s, [Vector3(-0.85, 0, 9.0), Vector3(-0.6, 0, 9.65), Vector3(0, 0, 9.95), Vector3(0.6, 0, 9.65), Vector3(0.85, 0, 9.0)], [0.03, 0.1, 0.14, 0.1, 0.03], 7, Bake.METAL, rust), 0.3, false)
	make("boss_pillar", func(s: Bake.Soup) -> void:
		s.glow = 0.22
		gem(s, Vector3(0, -0.3, 0), Vector3(0.03, 1, 0.02), 0.95, 4.3, Bake.MARBLE, BLUE_ICE, 7)
		for i in 7:
			var a := i * 0.9
			gem(s, Vector3(sin(a) * 0.7, -0.2, cos(a) * 0.7), Vector3(sin(a) * 0.4, 1, cos(a) * 0.4), rng.randf_range(0.24, 0.4), rng.randf_range(1.0, 2.6), Bake.MARBLE, BLUE_ICE, 5)
		s.glow = 0.0)
	make("boss_pillar_glass", func(s: Bake.Soup) -> void:
		gem(s, Vector3(0, -0.3, 0), Vector3(0.03, 1, 0.02), 0.95, 4.3, Bake.GLASS, STONE, 7)
		for i in 7:
			var a := i * 0.9
			gem(s, Vector3(sin(a) * 0.7, -0.2, cos(a) * 0.7), Vector3(sin(a) * 0.4, 1, cos(a) * 0.4), rng.randf_range(0.24, 0.4), rng.randf_range(1.0, 2.6), Bake.GLASS, STONE, 5))
	make("boss_bloom", func(s: Bake.Soup) -> void:
		for i in 5:
			var a := i * TAU / 5.0
			root(s, Vector3(sin(a) * 0.1, 0.2, cos(a) * 0.1), Vector3(sin(a) * 1.0, -0.05, cos(a) * 1.0), 0.12, 0.12, 5)
		tube(s, [Vector3(0, 0, 0), Vector3(0.08, 0.55, 0), Vector3(0, 1.05, 0)], [0.16, 0.1, 0.13], 7, Bake.BARK, Color(0.45, 0.6, 0.3), 2)
		for r in 2:
			for i in 6:
				var a := (i + r * 0.5) * TAU / 6.0
				var o := Vector3(sin(a), 0, cos(a))
				var x := Vector3(cos(a), 0, -sin(a))
				var tip := Vector3(0, 1.3 + r * 0.32, 0) + o * (0.95 - r * 0.38)
				var mid := Vector3(0, 1.28 + r * 0.14, 0) + o * (0.5 - r * 0.14)
				s.glow = 0.35
				for z: float in [-1.0, 1.0]:
					for k: float in [-1.0, 1.0]:
						tri(s, Vector3(0, 1.05, 0), mid + x * 0.24 * k, mid + Vector3(0, 0.06, 0), mid + Vector3(0, z, 0), _c(Color(0.75, 0.2, 0.42), Bake.CLOTH))
						tri(s, mid + x * 0.24 * k, tip, mid + Vector3(0, 0.06, 0), mid + Vector3(0, z, 0), _c(Color(0.92, 0.4, 0.55), Bake.CLOTH))
		s.glow = 2.6
		ball(s, Vector3(0, 1.35, 0), Vector3(0.2, 0.24, 0.2), 9, 7, Bake.BONE, Color(0.85, 0.95, 0.3))
		s.glow = 0.0)

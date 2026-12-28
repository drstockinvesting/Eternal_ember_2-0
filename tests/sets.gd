extends "res://tests/hazards.gd"
## Scripted checks of the set bonuses that act in play, each against the same hero one piece short.
## godot --headless --fixed-fps 60 res://tests/sets.tscn -- [part 1..4]     (no part = all; parts can run side by side)


func run() -> void:
	Game.main.start_game()
	Controls.touch_move = Vector2.ZERO
	var a := OS.get_cmdline_user_args()
	var parts: Array[Callable] = [_vanguard_storm, _cinder_warlord, _grave_glass, _sky_dusk]
	for i in parts.size():
		if a.is_empty() or int(a[0]) == i + 1: await parts[i].call()
	print("SETS %s" % ("PASS" if fails == 0 else "%d FAILED" % fails))
	get_tree().quit(1 if fails else 0)


## Bare pieces, so nothing but the set speaks. No luck in the damage either.
func wear(id: String, n: int) -> void:
	for i in 5:
		var s := Loot.SET_SLOTS[i]
		Game.profile.equip.erase(s)
		if i >= n: continue
		var it := Loot.generate(Game.rng, 1, Loot.SET, s)
		it.merge({"set": id, "affixes": [], "base": {}}, true)
		Game.profile.equip[s] = it
	Game.recompute()
	Game.stats.crit = 0.0
	Game.player.restore()


## A quiet room with tough foes at these distances in front of the hero.
func arena(dists: Array[float]) -> Array[Foe]:
	Game.main._load_world(1)
	var d: Dungeon = Game.main.world
	d.set_physics_process(false)
	var p := Game.player
	var c := d.center(d.rooms[0])
	p.restore()
	p.teleport(c, 0.0)
	p._warlord = 0
	p._crit_t = 0.0
	p._charge_t = 0.0
	p._charged = false
	p.style = 0.0
	p.ember_t = 0.0
	var out: Array[Foe] = []
	for z in dists:
		var f := Foe.create("minion", 1)
		f.position = c + Vector3(0, 0, z)
		d.add_child(f)
		out.append(f)
	await frames(2)
	for f in out:
		f.max_hp = 1e7
		f.hp = 1e7
		f.state = Foe.S.CHASE
		f._cd = 999.0
	return out


## Health lost to one blow from the front, in shares of the full bar.
func blow(o := {}, dmg := 20.0) -> float:
	var p := Game.player
	p.hp = Game.stats.hp
	p._iframes = 0.0
	var r := p.take_hit(dmg, p.global_position + Vector3(sin(p.face), 0, cos(p.face)) * 2.0, o)
	if r in ["dodged", "parried"]: return -1.0
	return Game.stats.hp - p.hp


func guard_for(t: float) -> void:
	var p := Game.player
	p.stamina = Game.stats.stamina
	p._iframes = 0.0
	p._set_state(Player.S.GUARD)
	p.st = t


func _vanguard_storm() -> void:
	var p := Game.player
	await arena([])
	for n: int in [4, 5]:
		wear("vanguard", n)
		guard_for(0.25)
		ok((blow() < 0.0) == (n == 5), "Vanguard %d: a guard raised 0.25s early is %s" % [n, "perfect" if n == 5 else "only a block"])
		guard_for(0.35)
		var lost: float = blow()
		ok(lost == 0.0 if n == 5 else lost > 0.5, "Vanguard %d: a block costs %.1f health" % [n, lost])
	for n: int in [4, 5]:
		wear("storm", n)
		var fs := await arena([3.0, 3.5, 4.0])
		p._perfect_dodge()
		ok(p._crit_t == 5.0, "Stormdancer %d: a perfect dodge grants 5s" % n)
		fs[0]._hurt(1e9)
		ok(is_equal_approx(p._crit_t, 6.5 if n == 5 else 5.0), "Stormdancer %d: %.1fs after a kill" % [n, p._crit_t])
		p.stamina = 50.0
		p._dodge()
		ok(p.stamina == (50.0 if n == 5 else 30.0), "Stormdancer %d: a dodge leaves %d of 50 stamina" % [n, p.stamina])
		p._crit_t = 9.5
		fs[1]._hurt(1e9)
		ok(p._crit_t == (10.0 if n == 5 else 9.5), "Stormdancer %d: no more than 10s" % n)
		p._crit_t = 0.0
		fs[2]._hurt(1e9)
		p.stamina = 50.0
		p._dodge()
		ok(p._crit_t == 0.0 and p.stamina == 30.0, "Stormdancer %d: nothing once it has run out" % n)
	Game.foe_time = 1.0


func _cinder_warlord() -> void:
	var p := Game.player
	for n: int in [4, 5]:
		wear("cinder", n)
		var fs := await arena([7.9])
		p.gauge = 100.0
		p._ember_form()
		var lost: float = (fs[0].max_hp - fs[0].hp) / Game.stats.damage
		ok(p.ember_t == (15.0 if n == 5 else 10.0), "Cinderlord %d: Ember lasts %ds" % [n, p.ember_t])
		ok(lost > 3.0 and fs[0].burning() if n == 5 else lost == 0.0, "Cinderlord %d: unleashing it at 8m deals %d%%" % [n, lost * 100])
		await frames(60)
		ok(p.gauge > 90.0 - (0.5 if n == 4 else 0.0) and p.gauge < 95.0, "Cinderlord %d: the gauge runs down in step (%.1f)" % [n, p.gauge])
		p.ember_t = 0.0
	for n: int in [4, 5]:
		wear("warlord", n)
		var dists: Array[float] = []
		for i in 10: dists.append(5.0 + i * 0.3)
		var fs := await arena(dists)
		var plain := blow()
		await frames(40)
		for i in 9: fs[i]._hurt(1e9)
		ok(is_equal_approx(blow(), plain), "Pit Warlord %d: nothing yet at 9 stacks" % n)
		await frames(40)
		fs[9]._hurt(1e9)
		p._set_state(Player.S.MOVE)
		var hit := blow()
		ok(is_equal_approx(hit, plain * (0.75 if n == 5 else 1.0)), "Pit Warlord %d: a blow deals %.0f%% at 10 stacks" % [n, 100 * hit / plain])
		ok((p.state == Player.S.HURT) == (n == 4), "Pit Warlord %d: %s" % [n, "staggers" if n == 4 else "stands firm"])


func _grave_glass() -> void:
	var p := Game.player
	var share := {"red": true, "share": true}
	for n: int in [1, 2, 4, 5]:
		wear("grave", n)
		await trap(["water"], "switch")
		var z: RoomHazard = Game.main.world.hazards[-1].nodes[0]
		var part: float = p.sap(0.1) / Game.stats.hp
		ok(is_equal_approx(part, 0.075 if n >= 2 else 0.1), "Gravewalker %d: a hazard's tenth takes %.1f%%" % [n, part * 100])
		p._set_state(Player.S.MOVE)
		ok(is_equal_approx(blow(share), 20.0 * (0.75 if n >= 2 else 1.0)), "Gravewalker %d: and its blows shrink alike" % n)
		ok((p.state == Player.S.HURT) == (n < 4), "Gravewalker %d: %s by them" % [n, "staggered" if n < 4 else "not staggered"])
		p.root(1.0)
		ok((p.root_t > 0.0) == (n < 4), "Gravewalker %d: %s" % [n, "held" if n < 4 else "cannot be held"])
		p.root_t = 0.0
		p._set_state(Player.S.MOVE)
		z.meter = 1.0
		Controls.touch_move = Vector2(0, -1)
		await frames(25)
		var pace := Vector2(p.velocity.x, p.velocity.z).length()
		Controls.touch_move = Vector2.ZERO
		ok(pace > 6.5 if n >= 4 else pace < 5.0, "Gravewalker %d: wades at %.1f m/s" % [n, pace])
		p.hp = Game.stats.hp * 0.5
		await frames(60)
		var back: float = p.hp / Game.stats.hp - 0.5
		ok(absf(back - 0.01) < 0.002 if n == 5 else back < 0.001, "Gravewalker %d: %.1f%% health back in a second" % [n, back * 100])
		var there := blow()
		Game.main.world.end_hazard(Game.main.world.hazards[-1])
		await frames(60 * 19)
		p._set_state(Player.S.MOVE)
		ok(is_equal_approx(blow(), there), "Gravewalker %d: the same 19s after the hazard ends" % n)
		await frames(90)
		p._set_state(Player.S.MOVE)
		ok(is_equal_approx(there / blow(), 0.8 if n == 5 else 1.0), "Gravewalker %d: foes deal %.0f%% there" % [n, 100 * there / blow()])
	for n: int in [2, 4, 5]:
		wear("glass", n)
		await trap(["frost"], "switch")
		var d: Dungeon = Game.main.world
		var fs: Array[Foe] = []
		for i in 5:
			var f := Foe.create("minion", 60)
			f.position = p.global_position + Vector3(1.0 + i * 0.4, 0, 3.0)
			d.add_child(f)
			fs.append(f)
		await frames(2)
		for f in fs:
			f.max_hp = 1e7
			f.hp = 1e7
			f.state = Foe.S.CHASE
			f._cd = 999.0
		p.god = true
		await frames(60 * 5)
		p.god = false
		var worn := 1.0 - fs[0].hp / fs[0].max_hp
		ok(absf(worn - 0.1) < 0.021 if n >= 4 else worn == 0.0, "Stormglass %d: foes lose %.0f%% in 5s" % [n, worn * 100])
		d.end_hazard(d.hazards[-1])
		await frames(3)
		p._charged = false
		p._charge_t = 0.0
		p.sap(0.01)
		ok(p._charged == (n == 5), "Stormglass %d: a hazard's bite %s" % [n, "charges" if n == 5 else "does nothing more"])
		if n < 5: continue
		var plain := p._skill_mult("wave")
		for f in fs: f.hp = f.max_hp
		p.cds = [0.0, 0.0]
		p._set_state(Player.S.MOVE)
		p._use_skill(0)
		ok(is_equal_approx(p._skill_mult("wave"), plain * 2.0), "Stormglass 5: the next skill deals double")
		ok(fs.filter(func(f: Foe) -> bool: return f.hp < f.max_hp).size() == 4, "Stormglass 5: and lightning strikes four of five foes")
		p.sap(0.01)
		ok(not p._charged, "Stormglass 5: no new charge right away")
		await frames(60)
		p.cds = [0.0, 0.0]
		p._set_state(Player.S.MOVE)
		p._use_skill(0)
		ok(is_equal_approx(p._skill_mult("wave"), plain), "Stormglass 5: the skill after that is a plain one")
		await frames(60 * 6)
		p._perfect_dodge()
		ok(p._charged, "Stormglass 5: a perfect dodge charges too, 6s later")
	Game.foe_time = 1.0


func _sky_dusk() -> void:
	var p := Game.player
	var hit := func(f: Foe) -> float:       # average blow, in shares of weapon damage
		f.hp = f.max_hp
		for i in 200: p.deal(f, 1.0, {"id": "test"})
		return (f.max_hp - f.hp) / 200.0 / Game.stats.damage
	for n: int in [2, 4, 5]:
		wear("sky", n)
		var fs := await arena([2.0])
		var low: float = hit.call(fs[0])
		p._jump()
		await frames(3)
		var high: float = hit.call(fs[0])
		ok(absf(high / low - (1.4 if n >= 4 else 1.0)) < 0.03, "Skybreaker %d: hits in the air deal %.0f%%" % [n, 100 * high / low])
	for n: int in [4, 5]:
		for landed: int in [0, 4, 30]:
			wear("sky", n)
			var fs := await arena([5.6])
			p._jump()
			await frames(12)
			p._air_hits = landed
			await tap("heavy")
			await frames(60)
			var lost: float = (fs[0].max_hp - fs[0].hp) / Game.stats.damage
			var want := (2.5 + 0.25 * mini(landed, 10)) if n == 5 else 0.0
			ok(absf(lost - want) <= want * 0.07, "Skybreaker %d: a plunge after %d air hits sends out %d%%" % [n, landed, lost * 100])
			ok(p._air_hits == 0, "Skybreaker %d: and the count starts over" % n)
	for n: int in [2, 4, 5]:
		wear("dusk", n)
		var fs := await arena([2.0])
		p.style = 0.0
		var got := []
		for style: float in [0.0, 200.0, 760.0]:
			var sum := 0.0
			for i in 200:
				p.style = style
				fs[0].hp = fs[0].max_hp
				p.deal(fs[0], 1.0, {"id": "test", "proc": true})
				sum += fs[0].max_hp - fs[0].hp
			got.append(sum / 200.0 / Game.stats.damage)
		ok(absf(got[1] / got[0] - (1.15 if n >= 4 else 1.0)) < 0.03 and absf(got[2] / got[0] - (1.35 if n >= 4 else 1.0)) < 0.03, "Duskblade %d: rank B %.0f%%, SSS %.0f%%" % [n, 100 * got[1] / got[0], 100 * got[2] / got[0]])
		p.style = 500.0
		p._set_state(Player.S.MOVE)
		blow({}, 5.0)
		ok(p.style > 499.0 if n == 5 else p.style < 300.0, "Duskblade %d: style 500 is %d after a hit" % [n, p.style])
		for again in 2:
			p.style = 435.0
			p._recent.clear()
			p.cds = [5.0, 5.0]
			p.add_style("x", 20.0)
			ok(p.rank() == 5 and (p.cds == [0.0, 0.0]) == (n == 5 and again == 0), "Duskblade %d: reaching S %s" % [n, "readies both skills" if n == 5 and again == 0 else "leaves them be"])

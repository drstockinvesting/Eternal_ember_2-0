extends Node
## Fast logic tests: loot, stats, layouts, saves, moves, controls. Run: godot --headless res://tests/unit.tscn
var fails := 0
var checks := 0


func ok(c: bool, what: String) -> void:
	checks += 1
	if not c:
		fails += 1
		printerr("FAIL: ", what)


func _ready() -> void:
	Game.save_enabled = false
	Game.profile = Game.new_profile()
	Game.recompute()
	_loot()
	_set_drops()
	_forge()
	_skills()
	_sets()
	_layouts()
	_moves()
	_foes()
	_looks()
	_depths()
	_hazards()
	_save()
	_inventory()
	print("%d checks, %d failures" % [checks, fails])
	get_tree().quit(1 if fails else 0)


func _loot() -> void:
	var r := RandomNumberGenerator.new()
	r.seed = 1
	var counts := [0, 0, 0, 0, 0, 0]
	for c: Array in [[10, 0, [70.0, 15.0, 10.0, 4.0, 1.0]], [10, Loot.MAGIC, [0.0, 50.0, 33.3, 13.3, 3.3]], [9, 0, [70.7, 15.2, 10.1, 4.0, 0.0]], [3, Loot.MAGIC, [0.0, 51.7, 34.5, 13.8, 0.0]]]:       # bosses roll from Magic up
		var n := [0, 0, 0, 0, 0, 0]
		for i in 40000: n[Loot.roll_rarity(r, 0.0, c[1], c[0])] += 1
		for i in 5: ok(absf(n[i] / 400.0 - c[2][i]) < 0.8 and (c[2][i] > 0.0 or n[i] == 0), "floor %d from %s up: %s %.1f%%, not %.1f%%" % [c[0], Loot.RARITY[c[1]], Loot.RARITY[i], c[2][i], n[i] / 400.0])
		if c[0] == 10 and c[1] == 0: counts = n.map(func(x: int) -> int: return x / 2)
	for i in 20000:
		if Loot.generate(r, 1 + i % 9, -1, "", 3.0).rarity == Loot.LEGENDARY or Loot.roll_rarity(r, 3.0, i % 4, 1 + i % 9) == Loot.LEGENDARY:
			ok(false, "no legendary above floor 10")
			break
	# Rarer is better: on one floor the worst of a tier beats the best of the tier below
	var worst := {}
	var best := {}
	for i in 6000:
		var tier := i % 5
		var w := Loot.generate(r, 12, tier, "weapon")
		var d: float = w.base.damage / Loot.WEAPONS[w.cls].dmg
		worst[tier] = minf(worst.get(tier, 1e9), d)
		best[tier] = maxf(best.get(tier, 0.0), d)
	for tier in range(1, 5): ok(worst[tier] > best[tier - 1], "a %s weapon always hits harder than a %s one" % [Loot.RARITY[tier], Loot.RARITY[tier - 1]])
	# What the prince sets out with
	var kit: Dictionary = Game.new_profile().equip
	ok(kit.values().all(func(it: Dictionary) -> bool: return Loot.label(it) == "Hunting Gear" and it.affixes.is_empty() and it.power == "" and it.base.size() == 1), "hunting gear is nothing but damage or armour, and says so")
	ok(kit.weapon1.base.has("damage") and kit.weapon2.base.has("damage") and kit.chest.base.has("armor"), "damage on the weapons, armour on the leathers")
	for i in 600:
		var it := Loot.generate(r, 1, Loot.COMMON, ["weapon", "chest"][i % 2])
		var s: String = "chest" if i % 2 else ("weapon2" if it.cls == "twin" else "weapon1")
		if Loot.score(it) <= Loot.score(kit[s]): ok(false, "%s is no better than hunting gear" % it)
	var old := Game.new_profile()
	old.equip.weapon1.merge({"name": "Worn Longsword", "plus": 3}, true)
	old.equip.weapon1.erase("gear")
	old = Game.sanitize(JSON.parse_string(JSON.stringify(old)))
	ok(old.equip.weapon1.name == "Hunting Sword" and Loot.label(old.equip.weapon1) == "Hunting Gear" and old.equip.weapon1.plus == 3, "an older save's first sword is hunting gear too")
	var mf := [0, 0, 0, 0, 0, 0]
	for i in 20000: mf[Loot.roll_rarity(r, 1.0, 0, 10)] += 1
	ok(mf[4] > counts[4] * 1.3, "magic find raises legendaries")
	for i in 5000:
		ok(Loot.roll_rarity(r, 0.0, Loot.RARE) >= Loot.RARE, "rarity floor") if i < 200 else null
		var it := Loot.generate(r, 1 + i % 40)
		var seen := {}
		for a: Array in it.affixes:
			if seen.has(a[0]) or a[1] <= 0.0 or not a[0] in Loot.POOLS[it.slot]: ok(false, "bad affix %s" % it)
			seen[a[0]] = true
		if it.affixes.size() != Loot.AFFIX_COUNT[it.rarity]: ok(false, "affix count %s" % it)
		if it.name == "" or it.base.is_empty(): ok(false, "incomplete %s" % it)
		if it.slot == "weapon" and not ResourceLoader.exists("res://assets/weapons/%s.gltf" % it.model): ok(false, "model %s" % it.model)
		if it.rarity == Loot.LEGENDARY and not it.slot in Loot.POWERS[it.power].slots: ok(false, "power slot %s" % it)
		if it.rarity == Loot.SET and it.set == "": ok(false, "set id")
	var lo := 0.0
	var hi := 0.0
	for i in 200:
		lo += Loot.generate(r, 1, Loot.RARE, "weapon").base.damage
		hi += Loot.generate(r, 10, Loot.RARE, "weapon").base.damage
	ok(hi > lo * 2.2, "item level scales weapons")


func _set_drops() -> void:
	var r := RandomNumberGenerator.new()
	r.seed = 7
	var early := 0
	for i in 40000:
		if Loot.generate(r, 1 + i % 19, -1, "", 2.0).rarity == Loot.SET or Loot.roll_rarity(r, 2.0, i % 5, 1 + i % 19) == Loot.SET: early += 1
	ok(early == 0, "no set gear before floor 20")
	for c: Array in [[20, 0.0, 0], [20, 2.0, 0], [60, 1.0, Loot.RARE], [100, 2.5, Loot.EPIC]]:
		var n := 0
		for i in 20000: n += int(Loot.roll_rarity(r, c[1], c[2], c[0]) == Loot.SET)
		ok(absf(n / 20000.0 - 0.06) < 0.006, "6%% of drops are set gear on floor %d, luck %.1f, at least %s (%.1f%%)" % [c[0], c[1], Loot.RARITY[c[2]], n / 200.0])
	ok(Loot.RARITY_MULT[Loot.SET] <= Loot.RARITY_MULT[Loot.EPIC], "a lone set piece is no stronger than an Epic, or common sets would ease every floor")
	# Without a set piece on, every set and slot comes up alike
	var by_set := {}
	var by_slot := {}
	for i in 16000:
		var it := Loot.generate(r, 30, Loot.SET)
		by_set[it.set] = by_set.get(it.set, 0) + 1
		by_slot[it.slot] = by_slot.get(it.slot, 0) + 1
		if it.slot != "amulet" and it.cls != Loot.SETS[it.set]["class"]: ok(false, "set armour class %s" % it)
	ok(by_set.size() == 8 and by_set.values().min() > 1800 and by_set.values().max() < 2200, "eight sets, equally common %s" % by_set)
	ok(by_slot.size() == 5 and by_slot.values().min() > 2950 and by_slot.values().max() < 3450, "in five slots %s" % by_slot)
	# With one, they lean toward it: half, plus an eighth of the rest
	Game.profile = Game.new_profile()
	ok(Game.worn_set().is_empty(), "nothing to lean toward")
	_wear("dusk", 3)
	var w := Game.worn_set()
	ok(w.set == "dusk" and w.missing == ["boots", "amulet"], "the hero's set and what it lacks %s" % w)
	var mine := 0
	var fills := 0
	for i in 16000:
		var it := Loot.generate(r, 30, Loot.SET, "", 0.0, w)
		if it.set != "dusk": continue
		mine += 1
		fills += int(it.slot in w.missing)
	ok(absf(mine / 16000.0 - 0.5625) < 0.015, "drops lean toward the worn set (%.1f%%)" % (mine / 160.0))
	ok(absf(fills / float(mine) - 0.7) < 0.02, "and toward its empty slots (%.1f%%)" % (100.0 * fills / mine))
	Game.profile.equip.erase("chest")
	Game.profile.equip.erase("gloves")
	_wear("sky", 5, 1)
	ok(Game.worn_set().set == "sky" and Game.worn_set().missing == ["helm"], "the set worn most counts")
	# How long a set takes for someone who puts on what drops: 50 drops a floor
	var took := []
	for run in 200:
		Game.profile.equip = {}
		var f := 0
		while f < 60 and not Loot.SETS.keys().any(func(id: String) -> bool: return Game.set_active(id, 5)):
			f += 1
			for i in 50:
				if Loot.roll_rarity(r, 1.0, 0, 25) != Loot.SET: continue
				var it := Loot.generate(r, 25, Loot.SET, "", 0.0, Game.worn_set())
				var now: Dictionary = Game.profile.equip.get(it.slot, {})
				if now.is_empty() or Game.set_count(it.set) >= Game.set_count(now.set): Game.profile.equip[it.slot] = it
		took.append(f)
	took.sort()
	ok(took[100] >= 3 and took[100] <= 6, "a full set takes about 4 floors (median %d, one in ten over %d)" % [took[100], took[180]])


## Bare set pieces in the first `n` set slots, or those from `skip` on: nothing on them but the set.
func _wear(id: String, n: int, skip := 0) -> void:
	for s: String in Loot.SET_SLOTS.slice(skip, n):
		var it := Loot.generate(Game.rng, 1, Loot.SET, s)
		it.merge({"set": id, "affixes": [], "base": {}}, true)
		Game.profile.equip[s] = it
	Game.recompute()


func _skills() -> void:
	Game.profile = Game.new_profile()
	Game.profile.points = 2
	ok(Game.learn_skill("nova") and Game.profile.skills.nova == 1 and Game.profile.points == 1, "a point teaches a skill")
	ok(not Game.learn_skill("nova") and Game.profile.points == 1, "but never ranks one up")
	Game.train("nova", Skills.NEED[0] - 1.0)
	ok(Game.profile.skills.nova == 1, "not quite there")
	Game.train("nova", 3.0)
	ok(Game.profile.skills.nova == 2 and is_equal_approx(Game.profile.skill_xp.nova, 2.0), "use ranks it up, and what is left over counts")
	Game.train("meteor", 1e6)
	ok(not Game.profile.skills.has("meteor"), "a skill not learned gains nothing")
	Game.train("nova", 1e6)
	ok(Game.profile.skills.nova == Skills.MAX_RANK, "and there is a last rank")
	Game.learn_skill("edge")
	var before: float = Game.stats.damage
	Game.train("edge", Skills.NEED[0])
	ok(Game.stats.damage > before, "a passive's new rank is felt at once")
	Game.train("wave", 40.5)
	var back := Game.sanitize(JSON.parse_string(JSON.stringify(Game.profile)))
	ok(is_equal_approx(back.skill_xp.wave, 40.5) and back.skills.edge == 2, "experience is saved")
	Game.profile = Game.new_profile()
	Game.recompute()


func _forge() -> void:
	var r := RandomNumberGenerator.new()
	var it := Loot.generate(r, 3, Loot.RARE, "weapon")
	Game.profile.embers = 0
	ok(not Game.upgrade(it), "cannot upgrade broke")
	Game.profile.embers = 10000000
	Game.profile.shards = 10000
	var before: float = Loot.item_stats(it).damage
	for i in 15: Game.upgrade(it)
	ok(it.plus == Loot.MAX_PLUS, "upgrade cap")
	ok(Loot.item_stats(it).damage > before * 1.8, "upgrades matter")
	for i in 30: ok(Game.reroll(it, 1), "reroll")
	var ids: Array = it.affixes.map(func(a: Array) -> String: return a[0])
	ok(ids.size() == 3 and ids.count(ids[0]) == 1 and ids.count(ids[1]) == 1, "reroll keeps affixes unique")


func _sets() -> void:
	Game.profile = Game.new_profile()
	var r := RandomNumberGenerator.new()
	Game.recompute()
	ok(not Game.set_active("storm"), "no set")
	for i in 4:
		var s: String = Loot.SET_SLOTS[i]
		var it := Loot.generate(r, 1, Loot.SET, s)
		it.set = "storm"
		it.affixes = []
		Game.profile.equip[s] = it
		Game.recompute()
		if i == 1: ok(Game.stats.haste >= 0.12, "2 piece bonus")
		ok(Game.set_active("storm") == (i >= 3), "4 piece at %d" % (i + 1))
	for id: String in Loot.SETS:
		var d: Dictionary = Loot.SETS[id]
		ok(d.has(2) and d.has(4) and d.has(5) and Loot.ARMORS.has(d["class"]), "%s has all three bonuses" % id)
		for n in range(0, 6):
			Game.profile = Game.new_profile()
			for s in Loot.SET_SLOTS: Game.profile.equip.erase(s)
			Game.recompute()
			var bare := Game.stats.duplicate()
			_wear(id, n)
			ok(Game.set_count(id) == n and Game.set_active(id, 2) == (n >= 2) and Game.set_active(id) == (n >= 4) and Game.set_active(id, 5) == (n == 5), "%s with %d pieces" % [id, n])
			var grew := str(bare) != str(Game.stats)
			ok(grew == (n >= 2), "%s stats with %d pieces" % [id, n])
	Game.profile = Game.new_profile()
	Game.profile.equip.weapon2.power = "chain"
	ok(not Game.has_power("chain"), "holstered weapon powers are inactive")
	Game.profile.active = "weapon2"
	ok(Game.has_power("chain"), "active weapon power")


func _layouts() -> void:
	for s in 400:
		var lv := 1 + s % 15 if s < 300 else s - 299       # the last hundred cover every floor to 100
		var d := DungeonGen.generate(s * 7919, lv)
		var n: int = d.rooms.size()
		var reach := DungeonGen._bfs(n, d.links)
		ok(not -1 in reach, "rooms connected seed %d" % s)
		var types: Array = d.rooms.map(func(r: Dictionary) -> String: return r.type)
		ok(n == (6 + mini(4, int(lv / 2.0))) * (1 if lv < 5 else 2), "floor %d has %d rooms" % [lv, n])
		var twice := 1 if lv < 5 else 2
		ok((types.count("elite") == twice or (twice == 1 and types.count("elite") == 0)) and types.count("shrine") <= twice and types.count("treasure") <= 2 * twice, "special rooms seed %d" % s)
		ok(types.count("boss" if Bosses.at(lv) != "" else "guardian") == 1 and types.count("start") == 1, "one exit seed %d" % s)
		# flood fill the real tiles
		var seen := {d.rooms[0].center: true}
		var q: Array[Vector2i] = [d.rooms[0].center]
		while not q.is_empty():
			var c: Vector2i = q.pop_back()
			for o in DungeonGen.DIRS:
				if d.tiles.has(c + o) and not seen.has(c + o):
					seen[c + o] = true
					q.append(c + o)
		ok(seen.size() == d.tiles.size(), "tiles connected seed %d" % s)
		for a in d.rooms:
			for b in d.rooms:
				if a.id < b.id and a.rect.grow(1).intersects(b.rect): ok(false, "overlap seed %d" % s)
	ok(str(DungeonGen.generate(5, 4)) == str(DungeonGen.generate(5, 4)), "deterministic")


func _moves() -> void:
	var lib := ActorModel.library()
	for cls: String in ["sword", "great", "twin"]:
		var ids: Array = Moves.LIB[cls].keys() + Moves.LIB["any"].keys()
		for id: String in ids:
			var m := Moves.fetch(cls, id)
			ok(lib.has_animation(m.a), "anim %s" % m.a)
			var dir := signf(m.s)
			ok((m.hits[0] - m.f) * dir >= 0.0 and (m.e - m.c) * dir > 0.0 and (m.c - m.hits[0]) * dir >= 0.0, "timeline %s/%s" % [cls, id])
			ok(m.e <= lib.get_animation(m.a).length + 0.01, "clip length %s/%s" % [cls, id])
			for k in ["L", "H"]:
				if m[k] != "": ok(Moves.has(cls, m[k]), "chain %s/%s -> %s" % [cls, id, m[k]])


func _looks() -> void:
	for n: int in [12, 15, 20, 22, 26, 30, 82, 86, 90]:
		for sd in 12: ok(DungeonGen.generate(sd, n).hazards.any(func(h: Dictionary) -> bool: return Hazards.HOME[Looks.theme(n).id] in h.effects), "floor %d has the hazard its region is known for" % n)
	var order: Array[String] = ["crypt", "cinder", "ossuary", "vault", "library", "abyss", "roots", "court", "storm", "heart"]
	for n in range(1, 101):
		var want := order[(n - 1) / 10]
		var t := Looks.theme(n)
		ok(t.id == want and t.ruined == (n <= 90 and (n - 1) % 10 >= 5), "floor %d is %s%s" % [n, t.id, ", ruined" if t.ruined else ""])
	ok(range(101, 400).all(func(n: int) -> bool: return Looks.theme(n).ruined), "past floor 100 the ruined regions go round")
	ok(Looks.theme(101).id == "crypt" and Looks.theme(190).id == "storm" and Looks.theme(191).id == "crypt", "from the first to the last and over again")
	ok(Looks.first_floor("crypt") == 1 and Looks.first_floor("roots") == 62 and Looks.first_floor("roots", true) == 66 and Looks.first_floor("heart", true) == 92, "looks can be found by name")
	# places of rest
	var story := ""
	for n in range(1, 130):
		ok(Refuges.has(n) == (n in [11, 21, 31, 41, 51, 61, 71, 81, 91]), "floor %d is %sa refuge" % [n, "" if Refuges.has(n) else "not "])
		if not Refuges.has(n): continue
		var r: Dictionary = Refuges.ALL[n]
		ok(Bosses.at(n) == "" and Bosses.at(n - 1) != "", "a boss guards the stairs to floor %d, and none is on it" % n)
		ok(Refuge.PLANS.has(r.id) and ResourceLoader.exists("res://assets/audio/amb_%s.wav" % r.sound), "%s has a plan and a sound" % r.name)
		for l: Array in r.said:
			ok(l[0] == Story.PRINCE or r.after.has(l[0]), "%s: %s has something to say later too" % [r.name, l[0]])
			ok(l[1].length() <= 190, "%s: a line that fits: %s" % [r.name, l[1]])
			if n < 61: ok(not ("dead" in l[1].to_lower() and "queen" in l[1].to_lower()), "nobody tells of the queen before her garden")
			story += l[1] + "\n"
	ok(not "shatterer" in story.to_lower(), "nobody says who waits at the top")
	var landmarks := {}
	var sets := {}
	for i in Looks.ALL.size():
		for ruin: bool in ([false, true] if i < 9 else [false]):
			var t := Looks.make(Looks.ALL[i], ruin)
			if not ruin: landmarks[t.landmark] = true
			sets[t.breakables] = true
			var need: Array = [t.floor, t.path, t.sconce, t.hang, t.landmark, "stump", "pier_" + t.wall, "post_" + t.wall, "stairs_down_" + t.wall, "stairs_up_" + t.wall] + t.breakables + t.bits.map(func(b: Array) -> String: return b[0])
			for k: String in ["plain", "rib", "niche", "ruin"]: need.append("wall_%s_%s" % [t.wall, k])
			if t.carpet != "": need.append_array([t.carpet, "carpet_torn"])
			for id: String in need:
				if id == "stump":
					if not ruin: continue
					id = "pier_%s_broken" % t.wall
				if not ResourceLoader.exists(Art.DIR + id + ".res"): ok(false, "%s needs %s" % [t.id, id])
			# Marks of attacks and red flashes are orange-red: no floor may be lit or grown over in the same colour
			if t.id not in ["cinder", "heart"]: ok(t.torch.g > 0.36 and t.torch.g > t.torch.r * 0.42, "%s light leaves danger marks readable" % t.id)
	ok(landmarks.size() == 10 and not landmarks.has(""), "a landmark for every look")
	ok(sets.size() == 10, "breakables of its own for every look")


func _foes() -> void:
	var lib := ActorModel.library()
	for t: Dictionary in [Foes.MOBS, Bosses.ALL]:
		for k: String in t:
			ok(ResourceLoader.exists("res://assets/characters/%s.glb" % t[k].model), "model")
			for a: Dictionary in t[k].attacks:
				var f := Foes.attack(a)
				ok(lib.has_animation(f.anim), "foe anim %s" % f.anim)
				ok(f.wind >= 0.5, "%s/%s telegraph is long enough to react to" % [k, f.id])
				ok(f.hit[0] > f.from, "foe hit")


## The climb in difficulty has to stay smooth and fightable all the way down.
func _depths() -> void:
	for n in range(2, 101):
		var hp := Foes.hp_scale(n) / Foes.hp_scale(n - 1)
		var dmg := Foes.dmg_scale(n) / Foes.dmg_scale(n - 1)
		ok(hp > 1.0 and hp < 1.24 and dmg > 1.0 and dmg < 1.2, "floor %d is a fair step up" % n)
		ok(Foes.poise_scale(n) < 1.7 and Foes.attackers(n, false) <= 6 and Foes.attackers(n, true) <= 4, "crowds and stagger stay fair on floor %d" % n)
	ok(is_equal_approx(Foes.hp_scale(10), pow(1.23, 9)) and is_equal_approx(Foes.dmg_scale(10), pow(1.19, 9)), "the first ten floors keep their numbers")
	ok(range(1, 11).all(func(n: int) -> bool: return Foes.mercy(n) == 0.5) and Foes.mercy(11) == 1.0, "but down to floor 10 mobs deal half")
	for c: Array in [[0.0, "0"], [99999.0, "99999"], [123400.0, "123.4k"], [5.2e6, "5.2M"], [1.3e9, "1.3B"], [7e12, "7.0T"], [-2.5e6, "-2.5M"]]:
		ok(Loot.short(c[0]) == c[1], "%s reads %s" % [c[0], Loot.short(c[0])])
	Game.profile = Game.new_profile()
	Game.rng.seed = 4
	Arrive.at(100)
	ok(Game.profile.embers >= 0 and Game.level_cost() > 0 and Game.stats.damage < 1e9, "a hero at floor 100 has sane numbers")
	var back := Game.sanitize(JSON.parse_string(JSON.stringify(Game.profile)))
	ok(back.embers == Game.profile.embers and back.level == Game.profile.level, "floor 100 save round-trip")


## Hazards must be fair wherever they land: warned of, escapable, and ended from somewhere safe to reach.
func _hazards() -> void:
	var ends := {}
	var kinds := {}
	for s in 1200:
		var lv := 1 + s % 120
		var d := DungeonGen.generate(s * 104729 + 3, lv)
		var list: Array = d.hazards
		var bad := ""
		var used := {}
		var total := 0
		for h: Dictionary in list:
			total += h.rooms.size()
			ends[h.end] = ends.get(h.end, 0) + 1
			if h.rooms.size() > 1 and (lv < Hazards.LINKED_FROM or h.end == "braziers"): bad = "linked too early, or by braziers"
			if h.effects.size() > 1 and (lv < Hazards.PAIRS_FROM or Hazards.clash(h.effects[0], h.effects[1])): bad = "bad pair %s" % [h.effects]
			for k: String in h.effects:
				kinds[k] = kinds.get(k, 0) + 1
				if lv < Hazards.EFFECTS[k].from and Hazards.HOME.get(Looks.theme(lv).id, "") != k: bad = "%s too early" % k
			for id: int in h.rooms:
				if d.rooms[id].type != "combat" or used.has(id): bad = "hazard in a %s room" % d.rooms[id].type
				used[id] = true
		if total != Hazards.count(lv): bad = "%d hazard rooms, not %d" % [total, Hazards.count(lv)]
		# Walk it: without ever entering a dangerous room, every switch and Keeper can be reached in some order.
		var live := list.filter(func(h: Dictionary) -> bool: return h.end != "braziers")
		var progress := true
		while progress and not live.is_empty():
			progress = false
			var blocked := {d.exit: true}
			for h: Dictionary in list:
				if h.end == "braziers" or h in live:
					for id: int in h.rooms: blocked[id] = true
			var safe := Hazards.reach(d, blocked)
			for h: Dictionary in live.duplicate():
				if h.source in safe:
					if used.has(h.source): bad = "source shared or in a hazard room"
					used[h.source] = true
					if h.end == "keeper" and d.rooms[h.source].type != "combat": bad = "Keeper without a fight"
					live.erase(h)
					progress = true
		if not live.is_empty(): bad = "a source only reachable through danger"
		ok(bad == "", "hazards on floor %d seed %d: %s" % [lv, s, bad])
	ok(kinds.size() == 8 and ends.size() == 3 and ends.values().min() > 250, "every effect and every way out turns up %s %s" % [kinds, ends])
	ok(Hazards.count(10) == 0 and Hazards.count(11) == 2 and Hazards.count(80) == 6 and Hazards.count(100) == 6, "hazards grow from 2 rooms to 6")


func _save() -> void:
	Game.profile = Game.new_profile()
	Game.profile.bag.append(Loot.generate(Game.rng, 5, Loot.SET))
	Game.profile.lost = {"floor": 3, "room": 2, "amount": 55}
	Game.profile.clears = {"1": 2}
	Game.recompute()
	var a := Game.stats.duplicate()
	var seed_a := Game.floor_seed(2)
	var back := Game.sanitize(JSON.parse_string(JSON.stringify(Game.profile)))
	var ja := JSON.stringify(back, "", true)
	var jb := JSON.stringify(Game.profile, "", true)
	for i in ja.length():
		if ja[i] != jb[i]:
			print(ja.substr(maxi(0, i - 60), 90), "\n", jb.substr(maxi(0, i - 60), 90))
			break
	ok(JSON.stringify(back, "", true) == JSON.stringify(Game.profile, "", true), "save round-trip")
	ok(typeof(back.bag[0].rarity) == TYPE_INT and typeof(back.lost.amount) == TYPE_INT, "ints restored")
	Game.profile = back
	Game.recompute()
	ok(str(a) == str(Game.stats), "stats identical after load")
	ok(seed_a == Game.floor_seed(2), "floor seed survives save")
	var old: Dictionary = JSON.parse_string(JSON.stringify(Game.profile))
	old.erase("skills")
	old.settings.erase("sens")
	ok(Game.sanitize(old).settings.sens == 1.0 and Game.sanitize(old).skills.has("wave"), "older saves gain new keys")


func _inventory() -> void:
	Game.profile = Game.new_profile()
	Game.recompute()
	var n := 0
	while Game.give_item(Loot.generate(Game.rng, 1, Loot.MAGIC, "ring")): n += 1
	ok(n == Game.BAG_SIZE, "bag fills to limit")
	Game.equip_item(Game.profile.bag[5])
	Game.equip_item(Game.profile.bag[5])
	ok(Game.profile.bag.size() == Game.BAG_SIZE - 1 and Game.profile.equip.has("ring"), "equip swaps back into bag")
	Game.profile.bag[0].fav = true
	ok(Game.salvage(Game.profile.bag[0]) == 0, "locked items cannot be salvaged")
	var missing := {}
	var seen := {}
	for i in 4000:
		var id := Loot.art_id(Loot.generate(Game.rng, 1 + i % 12, i % 6))
		seen[id] = true
		if not ResourceLoader.exists(ItemCell.ART % id): missing[id] = true
	for it: Dictionary in Game.new_profile().equip.values():
		if not ResourceLoader.exists(ItemCell.ART % Loot.art_id(it)): missing[Loot.art_id(it)] = true
	ok(missing.is_empty() and seen.size() == 34, "every kind of gear has its picture %s" % [missing.keys()])
	Game.profile.settings.autosalvage = 1
	var sh: int = Game.profile.shards
	Game.give_item(Loot.generate(Game.rng, 1, Loot.COMMON))
	ok(Game.profile.shards == sh + 1, "auto-salvage")

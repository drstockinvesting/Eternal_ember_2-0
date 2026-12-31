class_name Arrive
extends RefCounted
## Dresses a new hero as if they had cleared every floor above `n` once, without playing them.
## Kills, Embers and drops per floor are averages from tests/sim.tscn. Works on Game.profile; keep saving off.
## `from` carries on with a hero who already arrived at that floor.

static func at(n: int, from := 1) -> void:
	var p := Game.profile
	var bot := TestBot.new()
	for f in range(from, n):
		if Refuges.has(f):            # nothing to fight there
			p.max_floor = f + 1
			p.best_floor = f
			continue
		var k := 2.0 if DungeonGen.is_big(f) else 1.0
		var kills := (45.0 + 11.0 * mini(f, 9)) * k
		p.max_floor = f + 1
		p.best_floor = f
		p.embers += int(kills * 14.0 * pow(1.17, f - 1))
		p.shards += int((20 + 4 * f) * k)
		for id: String in Skills.PASSIVE: Game.train(id, kills * Skills.KILL_XP)
		for id: String in p.slots: Game.train(id, kills * 0.8)          # skills are ready about half the time, and most casts go off
		var luck: float = Game.stats.magic_find + 0.2
		for i in int((7 + mini(f, 9)) * k):
			p.bag.append(Loot.generate(Game.rng, f, Loot.roll_rarity(Game.rng, luck, Loot.MAGIC if i < (5 if Bosses.at(f) != "" else 2 * k) else 0, f), "", 0.0, Game.worn_set()))
		bot.manage(true)
	bot.free()
	Game.recompute()


## Puts on `pieces` of one set, each of the hero's own floor and tempered as well as what it replaces. Any other set comes off.
static func dress(id: String, pieces: int, floor_n: int) -> void:
	var eq: Dictionary = Game.profile.equip
	for i in Loot.SET_SLOTS.size():
		var s := Loot.SET_SLOTS[i]
		var plus: int = eq[s].plus if eq.has(s) else 0
		if i < pieces:
			var it := {"set": ""}
			while it.set != id: it = Loot.generate(Game.rng, maxi(1, floor_n - 1), Loot.SET, s)
			eq[s] = it
		elif eq.has(s) and eq[s].set != "": eq[s] = Loot.generate(Game.rng, maxi(1, floor_n - 1), Loot.EPIC, s)
		if eq.has(s): eq[s].plus = plus
	Game.recompute()

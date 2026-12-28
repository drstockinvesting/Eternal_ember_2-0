class_name Arrive
extends RefCounted
## Dresses a new hero as if they had cleared every floor above `n` once, without playing them.
## Kills, Embers and drops per floor are averages from tests/sim.tscn. Works on Game.profile; keep saving off.
## `from` carries on with a hero who already arrived at that floor.

static func at(n: int, from := 1) -> void:
	var p := Game.profile
	var bot := TestBot.new()
	for f in range(from, n):
		var k := 2.0 if DungeonGen.is_big(f) else 1.0
		var kills := (45.0 + 11.0 * mini(f, 9)) * k
		p.max_floor = f + 1
		p.best_floor = f
		p.embers += int(kills * 14.0 * pow(1.17, f - 1))
		p.shards += int((20 + 4 * f) * k)
		var luck: float = Game.stats.magic_find + 0.2 + f * 0.02
		for i in int((14 + 2 * mini(f, 9)) * k):
			p.bag.append(Loot.generate(Game.rng, f, Loot.roll_rarity(Game.rng, luck, Loot.RARE if i < 2 * k else 0)))
		bot.manage(true)
	bot.free()
	Game.recompute()

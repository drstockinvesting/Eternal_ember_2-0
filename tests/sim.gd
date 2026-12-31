extends Node
## Balance / soak test: a bot plays whole floors headless.
## godot --headless --fixed-fps 60 res://tests/sim.tscn -- <seed> <last floor> <skill 0..1> [first floor] [tries]
## A first floor above 1 starts with a hero geared as if they had played there (see arrive.gd).
var floors := 3
var first := 1
var max_tries := 12
var bot: TestBot
var hits := 0
var used := {}


func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	var sd := int(a[0]) if a.size() > 0 else 1
	floors = int(a[1]) if a.size() > 1 else 3
	if a.size() > 3: first = int(a[3])
	if a.size() > 4: max_tries = int(a[4])
	seed(sd)
	Game.rng.seed = sd
	Game.save_enabled = false
	Game.profile = Game.new_profile()
	Game.profile.seed = sd
	Game.profile.settings.quality = 0
	Game.profile.ended = true          # nobody here to tap the ending away
	Arrive.at(first)
	add_child(load("res://scenes/main.tscn").instantiate())
	bot = TestBot.new()
	bot.skill = float(a[2]) if a.size() > 2 else 0.7
	run.call_deferred(sd)


func run(sd: int) -> void:
	var m: Node = Game.main
	m.start_game()
	add_child(bot)
	var n := first
	var tries := 0
	while n <= floors and tries < max_tries:
		if Refuges.has(n):
			n += 1
			continue
		tries += 1
		m._load_world(n)
		Game.player.restore()
		var t0 := bot.t
		var last := bot.t
		var k0: int = Game.profile.kills
		var d: Dungeon = m.world
		var dead := [false]
		var cb := func() -> void: dead[0] = true
		Game.player.died.connect(cb, CONNECT_ONE_SHOT)
		var mark := ""              # what counts as getting somewhere
		var moved := bot.t
		while not d.cleared_exit and not dead[0]:
			await get_tree().physics_frame
			var now := "%d %d %d %d" % [Game.profile.kills, d.visited.size(), d.rooms.filter(func(r: Dictionary) -> bool: return r.cleared).size(), d.interactables.size()]
			if now != mark:
				mark = now
				moved = bot.t
			if bot.t - last > 30.0:
				last = bot.t
				bot.manage()
			if bot.t - moved > 90.0:
				var left := Game.foes.map(func(f: Foe) -> String: return "%s@%s s%d" % [f.kind, f.global_position, f.state])
				var h := d.hazard_in(d.current)
				printerr("STUCK seed %d floor %d after %ds room %d active %d pos %s foes %s hazard %s ends by %s at %s | hero state %s control %s held %.1f next %s" % [sd, n, bot.t - t0, d.current, d.active_room, Game.player.global_position, left, h.get("effects"), h.get("end"), h.get("source"),
					Game.player.state, Game.player.control, Game.player.root_t, bot._explore(d)])
				get_tree().quit(1)
				return
		var boss_info := " BOSS" if Bosses.at(n) != "" else ""
		print("seed %d floor %d%s %s in %ds | lvl %d hp %d/%d dmg %d arm %d crit %.0f%% | kills %d flasks %d embers %d shards %d" % [sd, n, boss_info, "DIED" if dead[0] else "clear", bot.t - t0, Game.profile.level,
			Game.player.hp, Game.stats.hp, Game.stats.damage, Game.stats.armor, Game.stats.crit * 100, Game.profile.kills - k0, Game.player.flasks, Game.profile.embers, Game.profile.shards])
		if dead[0]:
			for i in 260: await get_tree().physics_frame      # let the real death flow run
			if m.level != Refuges.below(n): printerr("death flow did not lead to the last refuge")
		else:
			Game.player.died.disconnect(cb)
			for i in 240: await get_tree().physics_frame      # collect rewards
			n += 1
		var mm := {}
		for k: String in Game.metrics: mm[k] = int(Game.metrics[k])
		print("seed %d   %s" % [sd, mm])
		Game.metrics.clear()
		bot.manage(true)
	var eq := []
	for s: String in Game.profile.equip: eq.append("%s:%s+%d" % [s, Loot.RARITY[Game.profile.equip[s].rarity], Game.profile.equip[s].plus])
	print("seed %d done: floor %d, tries %d, best combo %d, best gear %s, inputs %s" % [sd, n - 1, tries, Game.profile.best_combo, eq, bot.used])
	get_tree().quit(0 if n > floors else 2)

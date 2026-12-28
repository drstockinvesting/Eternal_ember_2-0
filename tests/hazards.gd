extends Node
## Scripted checks of every room hazard and every way to end one, in the live game.
## godot --headless --fixed-fps 60 res://tests/hazards.tscn -- [part 1..5]     (no part = all; parts can run side by side)
var fails := 0


func ok(c: bool, what: String) -> void:
	print("ok    " if c else "FAIL  ", what)
	if not c: fails += 1


func frames(n: int) -> void:
	for i in n: await get_tree().physics_frame


func tap(a: String, n := 3) -> void:
	Input.action_press(a)
	await frames(n)
	Input.action_release(a)


func _ready() -> void:
	Game.save_enabled = false
	Game.profile = Game.new_profile()
	Game.recompute()
	seed(11)
	add_child(load("res://scenes/main.tscn").instantiate())
	run.call_deferred()


func run() -> void:
	Game.main.start_game()
	Controls.touch_move = Vector2.ZERO
	var a := OS.get_cmdline_user_args()
	var parts: Array[Callable] = [_fire_and_gas, _storm_and_dark, _frost_blood_hands, _water, _ends]
	for i in parts.size():
		if a.is_empty() or int(a[0]) == i + 1: await parts[i].call()
	print("HAZARDS %s" % ("PASS" if fails == 0 else "%d FAILED" % fails))
	get_tree().quit(1 if fails else 0)


## A floor whose first hazard is of this kind and ends this way, with the hero in its room and nobody else there.
func trap(kinds: Array[String], end: String, lvl := 60) -> Dictionary:
	Game.main._load_world(lvl)
	var d: Dungeon = Game.main.world
	for h: Dictionary in d.hazards.duplicate(): d.end_hazard(h)
	d.interactables = d.interactables.filter(func(i: Dictionary) -> bool: return i.label != "Throw the switch")
	var plain := d.rooms.filter(func(r: Dictionary) -> bool: return r.type == "combat")
	var h := {"effects": kinds, "rooms": [plain[0].id], "end": end, "source": plain[1].id if end != "braziers" else -1}
	if end == "switch": h["wall"] = d._switch_wall(plain[1])
	d.hazards.append(h)
	d._build_hazard(d.hazards.size() - 1)
	plain[0].cleared = true
	Game.player.restore()
	Game.player.teleport(d.center(plain[0]), 0.0)
	await frames(2)
	return h


func _fire_and_gas() -> void:
	var p := Game.player
	var lost := func() -> float: return (Game.stats.hp - p.hp) / Game.stats.hp
	var h := {}
	var d: Dungeon
	h = await trap(["fire"], "switch")
	ok(h.seen, "the hazard announces itself")
	await frames(60 * 8)
	ok(lost.call() > 0.1 and lost.call() < 0.5, "vents burn whoever stands still (%.0f%%)" % (lost.call() * 100))
	h = await trap(["poison"], "switch")
	d = Game.main.world
	await frames(60 * 5)
	ok(lost.call() == 0.0, "gas gives time to breathe")
	await frames(60 * 4)
	ok(lost.call() > 0.05, "then it bites (%.0f%%)" % (lost.call() * 100))
	p.teleport(h.nodes[0].spots[0], 0.0)
	await frames(90)
	ok(h.nodes[0].meter == 0.0, "clean air clears the lungs")


func _storm_and_dark() -> void:
	var p := Game.player
	var lost := func() -> float: return (Game.stats.hp - p.hp) / Game.stats.hp
	var h := {}
	var d: Dungeon
	var f: Foe
	h = await trap(["lightning"], "switch")
	d = Game.main.world
	f = Foe.create("warrior", 60)
	f.position = p.global_position + Vector3(0, 0, 1.2)
	d.add_child(f)
	await frames(2)
	f.state = Foe.S.CHASE
	f._cd = 99.0
	for i in 60 * 4:
		if f.alive: f.global_position = p.global_position + Vector3(0, 0, 1.2)
		await frames(1)
	ok(lost.call() > 0.05, "lightning strikes the hero (%.0f%%)" % (lost.call() * 100))
	ok(f.hp < f.max_hp, "and foes who stand too close")
	h = await trap(["shadow"], "switch")
	d = Game.main.world
	await frames(60 * 4)
	ok(h.nodes[0].spots.size() >= 2, "a dark room keeps its torches")
	var dark: bool = not h.nodes[0].in_safe_spot(p.global_position)
	ok(not dark or lost.call() > 0.04, "the dark drains (%.0f%%)" % (lost.call() * 100))
	p.restore()
	p.teleport(h.nodes[0].spots[0] * Vector3(1, 0, 1), 0.0)
	await frames(120)
	ok(lost.call() == 0.0, "torchlight is safe")


func _frost_blood_hands() -> void:
	var p := Game.player
	var lost := func() -> float: return (Game.stats.hp - p.hp) / Game.stats.hp
	var h := {}
	var f: Foe
	h = await trap(["frost"], "switch")
	await frames(60 * 3)
	ok(lost.call() > 0.05 and lost.call() < 0.2, "standing still freezes (%.0f%%)" % (lost.call() * 100))
	h = await trap(["blood"], "switch")
	await frames(60 * 5)
	var before: float = lost.call()
	ok(before > 0.04 and before < 0.08, "blood drains (%.1f%%)" % (before * 100))
	f = (Game.main.world as Dungeon)._spawn({"kind": "minion"})
	f._hurt(1e12)
	ok(lost.call() < before - 0.02, "a kill gives some back")
	h = await trap(["hands"], "switch")
	var held := false
	for i in 60 * 6:
		await frames(1)
		if p.root_t > 0.0:
			held = true
			break
	ok(held, "hands grab the hero's feet")
	Controls.touch_move = Vector2(0, -1)
	var at := p.global_position
	await frames(10)
	ok(p.global_position.distance_to(at) < 0.1, "held feet do not walk")
	await tap("dodge")
	await frames(8)
	ok(p.global_position.distance_to(at) > 0.8 and p.root_t == 0.0, "a dodge tears free")
	Controls.touch_move = Vector2.ZERO


func _water() -> void:
	var p := Game.player
	var h := {}
	h = await trap(["water"], "switch")
	h.nodes[0].meter = 1.0
	await frames(3)
	ok(p.drag < 0.65, "deep water slows the hero")
	Game.main.world.end_hazard(h)
	await frames(3)
	ok(p.drag == 1.0, "and lets go when it ends")


func _ends() -> void:
	var p := Game.player
	var h := {}
	var d: Dungeon
	# Ways to end one
	h = await trap(["fire"], "switch")
	d = Game.main.world
	p.teleport(h.lever - Vector3(h.wall[1].x, 0, h.wall[1].y) * 1.6, 0.0)
	await frames(3)
	var use := d.nearest_interactable(p.global_position)
	ok(use.get("label", "") == "Throw the switch", "the switch can be reached")
	use.fn.call()
	ok(not h.on and d.hazard_in(h.rooms[0]).is_empty(), "the switch ends the hazard")
	h = await trap(["poison", "fire"], "braziers", 70)
	d = Game.main.world
	for n in 3:
		ok(h.on, "still on with %d lit" % n)
		(d.interactables.filter(func(i: Dictionary) -> bool: return i.has("brazier"))[0]).fn.call()
	ok(not h.on, "three braziers end it")
	h = await trap(["frost"], "keeper")
	d = Game.main.world
	var lair: Dictionary = d.rooms[h.source]
	p.teleport(d.center(lair), 0.0)
	p.god = true
	var keeper: Foe = null
	for i in 60 * 30:
		await frames(1)
		for o: Foe in Game.foes.duplicate():
			if o.epithet != "": keeper = o
		if keeper: break
		for o: Foe in Game.foes.duplicate(): o._hurt(1e12)
	ok(keeper != null and keeper.title() == "Keeper of the Frost", "the Keeper fights in its own room")
	ok(h.on, "the hazard holds while it lives")
	if keeper: keeper._hurt(1e12)
	await frames(2)
	ok(not h.on, "and ends when it falls")
	p.god = false

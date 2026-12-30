extends Node
## The story opening, played from the title to the Hearth by a bot with the controls a player has, and checked on the way.
## godot --headless --fixed-fps 60 res://tests/opening.tscn                      everything
## godot --headless --fixed-fps 60 res://tests/opening.tscn -- cave              from one chapter on: village mountain cave hunt prince
## godot --fixed-fps 60 res://tests/opening.tscn -- shots /tmp/shots [chapter]   the same, with a picture every few seconds and at every line (TOUCH=1: as on a phone, Q=0: lowest quality)
## REPLAY=1: the whole of it as a replay from Settings, by a hero with a played save, which must come through byte for byte
## EMPTY=1: nobody on the prince's road, so that nothing but the markers leads the way
## IDLE=1: somebody who hardly ever swings, to see that no fight can be lost or go on for ever

var fails := 0
var checks := 0
var shots := ""
var clock := 0.0                    ## seconds of play
var watched := 0.0                  ## of those, seconds the player could do nothing but watch
var longest := 0.0                  ## the longest of those stretches
var _stretch := 0.0
var seen := {}                      ## lines heard, chapters reached, and what the cave showed
var _n := 0
var _shot_t := 0.0
var _press_t := 0.0
var _stuck_t := 0.0
var _side := 0.0
var _last := Vector3.ZERO
var _attack_t := 0.0
var _stood := 0.0                   ## seconds spent next to the wolves without a blow
var _hp := 0.0
var _chapter_t := {}
var _heavy := {}                    ## chapter -> the most [draw calls, thousands of triangles] in one frame


func ok(c: bool, what: String) -> void:
	checks += 1
	if not c:
		fails += 1
		printerr("FAIL: ", what)


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = -10
	Game.save_path = "user://opening_test_%d.json" % OS.get_process_id()      # several may run at once
	Game.profile = Game.new_profile()
	if OS.has_environment("Q"): Game.profile.settings.quality = int(OS.get_environment("Q"))
	Game.recompute()
	add_child(load("res://scenes/main.tscn").instantiate())
	run.call_deferred()


func run() -> void:
	var a := OS.get_cmdline_user_args()
	if "shots" in a:
		shots = a[a.find("shots") + 1]
		DirAccess.make_dir_recursive_absolute(shots)
	var from := ""
	for c in Story.CHAPTERS:
		if c in a: from = c
	if from == "":
		_facts()
		await _leaving()
		await _replays()
		Game.profile = Game.new_profile()
		Game.recompute()
	else: Game.profile.story = from
	Controls.touch = OS.get_environment("TOUCH") == "1"
	var before := ""
	if OS.get_environment("REPLAY") == "1":
		before = _veteran()
		_again("title")
	else:
		Game.main.menus.refresh()
		Game.main.menus._start()
	await get_tree().create_timer(1.5).timeout
	ok(Game.main.story != null, "a new hero begins with the story")
	var limit := 420.0 if OS.get_environment("IDLE") != "1" else 900.0
	while Game.main.story and clock < limit: await get_tree().process_frame
	if Game.main.story: print("stuck: player %s state %s, foes %s" % [Game.player.global_position, Game.player.state, Game.foes.map(func(f: Foe) -> String: return "%s %s hp %.0f" % [f.name, f.global_position, f.hp])])
	ok(clock < limit, "the opening comes to its end (stopped in %s, led to %s)" % [Game.main.story.chapter if Game.main.story else "-", Game.hud.goal_at])
	set_process(false)
	Controls.touch_move = Vector2.ZERO
	await get_tree().create_timer(1.5).timeout
	if clock < limit: _after(from)
	if before != "": _same(before, "after the whole replay")
	print("chapters began at %s; %.0f s of play, %.1f s of it only watched, %.1f s at a stretch" % [_chapter_t, clock, watched, longest])
	if DisplayServer.get_name() != "headless": print("most draw calls and thousands of triangles in a frame: %s" % _heavy)
	print("%d checks, %d failures" % [checks, fails])
	DirAccess.remove_absolute(Game.save_path)
	get_tree().quit(1 if fails else 0)


## What can be told without playing.
func _facts() -> void:
	var old := Game.new_profile()
	old.erase("story")
	old.kills = 40
	ok(not Story.pending(Game.sanitize(old)), "a hero from before the story is not sent back to it")
	old.kills = 0
	ok(Story.pending(Game.sanitize(old)), "a save nobody has played yet starts with it")
	var mid := Game.new_profile()
	mid.story = "cave"
	ok(Game.sanitize(JSON.parse_string(JSON.stringify(mid))).story == "cave", "the chapter reached is kept in the save")
	for k: String in Story.BEASTS:
		var d: Dictionary = Story.BEASTS[k]
		ok(ResourceLoader.exists("res://assets/baked/%s.scn" % d.model) and d.model in ActorModel.BEASTS, "%s has a body" % k)
		for raw: Dictionary in d.attacks:
			var at := Foes.attack(raw)
			ok(ActorModel.beast_library().has_animation(at.anim), "%s: %s is a move it has" % [k, at.id])
	for c: String in ["Idle", "Idle_Combat", "Walking_A", "Walking_Backwards", "Running_A", "Hit_A", "Hit_B", "Death_A", "Howl", "Cower"]: ok(ActorModel.beast_library().has_animation(c), "animals can %s" % c)
	# The prince wears hunting clothes until he finds something better
	var chest: Dictionary = Game.new_profile().equip.chest
	ok(chest.look == "prince" and chest.model == "Rogue_Hooded" and chest.base == {"armor": Game.HUNTING_ARMOR}, "a new hero is dressed for the hunt")
	var past := Game.new_profile()
	past.equip.chest.merge({"cls": "plate", "model": "Knight", "name": "Dented Cuirass", "plus": 2}, true)
	past.equip.chest.erase("look")
	past = Game.sanitize(JSON.parse_string(JSON.stringify(past)))
	ok(past.equip.chest.look == "prince" and past.equip.chest.plus == 2, "so is one from an older save, still in the first cuirass")
	var worn: Dictionary = Game.profile.equip.chest
	var found := Loot.generate(Game.rng, 1, Loot.COMMON, "chest")
	Game.profile.equip.chest = found
	Game.player.refresh_gear()
	ok(Game.player.model.dye.a == 0.0, "armour from the tower replaces them")
	Game.profile.equip.chest = worn
	Game.player.refresh_gear()
	ok(Game.player.model.dye == Folk.LOOKS.prince.dye, "and until then they stay on")
	# The castle dwarfs the town, and its tower the castle
	var tower := Art.mesh("great_tower").get_aabb().size
	tower.y = Art.mesh("tower_lantern").get_aabb().end.y        # with the room at its top
	var keep := Art.mesh("keep").get_aabb().size
	var house := Art.mesh("house_a").get_aabb().size
	ok(keep.y > house.y * 10.0 and keep.x > house.x * 12.0, "the castle is %.0f m high and %.0f wide" % [keep.y, keep.x])
	ok(tower.y > keep.y * 2.0 and tower.x > house.x * 8.0, "its tower is %.0f m high and %.0f across" % [tower.y, tower.x])
	# The ember is in the room, which holds nothing but air where it hangs, and the last battle is fought in the same room
	var room := Art.mesh("tower_lantern").get_aabb()
	ok(Homeland.CROWN.y > room.position.y + 25.0 and Homeland.CROWN.y + 0.42 * 34.0 < room.position.y + 52.4, "the ember hangs inside the room at the top")
	ok(absf(room.size.x - TowerTop.HALF * 2.0) < 10.0 and Art.mesh("tower_broken").get_aabb().size.y > 45.0, "the room is as wide as the last battle's")
	for s: String in ["howl_far", "howl_pack", "alpha_howl", "squeak"] + ["growl", "snarl", "bite", "yelp", "alpha_growl", "alpha_snarl", "alpha_bite"].reduce(func(a: Array, w: String) -> Array: return a + [w + "1", w + "2", w + "3"], []) \
			+ ["dirt", "grass", "stone", "wood"].reduce(func(a: Array, w: String) -> Array: return a + range(1, 5).map(func(n: int) -> String: return "step_%s%d" % [w, n]), []):
		ok(ResourceLoader.exists("res://assets/audio/%s.wav" % s), "there is a sound %s" % s)
	# What the player must be told, and what must stay hidden for now
	var all := " ".join(Story.VILLAGE.map(func(l: Array) -> String: return l[1]) + Story.RESISTANCE.map(func(l: Array) -> String: return l[1]) + Story.RESCUE.map(func(l: Array) -> String: return l[1])
		+ Story.AFTER.map(func(l: Array) -> String: return l[1]) + Story.RISE + Story.HOMEWARD + [Story.HEADING, Story.HUNT, Story.BLAST, Story.DIGGING]).to_lower()
	for w: String in ["mushrooms", "are you okay", "just started showing up", "explosion", "royal quarters", "we're trying to clear the path there now", "up the tower", "mother and father", "prince"]: ok(w in all, "somebody says '%s'" % w)
	for w: String in ["shatter", "floor", "dead", "died", "her body", "killed", "haven't been seen"]: ok(not w in all, "nobody says '%s'" % w)
	# Who is who: the names are heard before the ember comes home, the titles only once Rowan is back
	var young := " ".join(Story.OVERHEARD + Story.VILLAGE.map(func(l: Array) -> String: return l[1]) + Story.GOSSIP.values().map(func(l: Array) -> String: return l[1]) + [Story.BASKET] + Story.CORNERED + Story.DOWN
		+ Story.RESCUE.map(func(l: Array) -> String: return l[1]) + Story.AFTER.map(func(l: Array) -> String: return l[1]) + Story.RISE)
	var home := " ".join(Story.RESISTANCE.map(func(l: Array) -> String: return l[1]))
	for n: String in [Story.BOY, Story.GIRL]: ok(young.count(n) >= 5, "%s is named again and again (%d times)" % [n, young.count(n)])
	for t: String in [" king ", " king,", " king.", " king'", "queen", "prince", "their son"]: ok(not t in (" " + young + " " + Story.HUNT + " " + Story.BLAST + " " + " ".join(Story.HOMEWARD)).to_lower(), "nobody says '%s' before Rowan is home" % t)
	ok("King " + Story.BOY in home and "Queen " + Story.GIRL in home, "then the two of them are named with their titles")


## Walking out in the middle, and skipping: the hero's own profile must come through untouched.
func _leaving() -> void:
	set_process(false)
	Game.profile.embers = 123
	var mine := Game.profile
	for c: String in Story.CHAPTERS:
		Game.main.tell(c)
		await get_tree().create_timer(0.4).timeout
		ok(Game.main.story.chapter == c, "%s begins" % c)
		ok((Game.profile == mine) == (c in ["hunt", "prince"]), "%s is played as the right person" % c)
		Game.save_game()
		var saved: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(Game.save_path))
		ok(saved.embers == 123 and saved.story == c and saved.equip.size() == 3, "%s: the save holds the hero, and the chapter" % c)
		Game.main.open_menu("pause")
		await get_tree().process_frame
		ok(get_tree().paused and Game.main.menus.current == "pause", "%s can be paused" % c)
		Game.main.close_menu()
		Game.main.title()
		await get_tree().create_timer(0.2).timeout
		ok(Game.main.story == null and Game.main.world is Hub and is_same(Game.profile, mine), "%s can be left for the title" % c)
		_whole("after leaving %s" % c)
	Game.main.tell("cave")
	await get_tree().create_timer(0.3).timeout
	await Game.main.end_story()
	await get_tree().create_timer(0.3).timeout
	ok(Game.profile.story == Story.DONE and Game.main.world is Hub and not Game.main.in_title, "skipping leads to the Hearth")
	_whole("after skipping")
	Game.main.title()
	await get_tree().create_timer(0.3).timeout
	set_process(true)


## A hero well into the game, saved. Returns the save as it lies on the disk.
func _veteran() -> String:
	var p := Game.new_profile()
	p.merge({"kills": 321, "level": 14, "max_floor": 23, "embers": 4567, "shards": 89, "points": 3, "tutorial": 4, "deaths": 0, "best_floor": 22, "story": Story.DONE,
		"clears": {"5": 2, "10": 1}, "lost": {"floor": 7, "room": 3, "amount": 210}}, true)
	p.attrs.str = 9
	p.equip.weapon1.name = "Kept Blade"
	p.equip.weapon1.model = "sword_2handed"
	p.equip.chest.model = "Barbarian"
	p.bag.append(p.equip.weapon2.duplicate(true))
	Game.profile = p
	Game.recompute()
	Game.player._gear_key = ""
	Game.player.refresh_gear()
	Game.save_game()
	return FileAccess.get_file_as_string(Game.save_path)


## Presses the button in Settings, opened from the title or from the pause menu.
func _again(from: String) -> void:
	if from == "title": Game.main.title()
	else: Game.main.open_menu("pause")
	Game.main.menus.open("settings")
	for b: Button in Game.main.menus._host.find_children("*", "Button", true, false):
		if b.text == "Replay the intro" and not b.disabled:
			b.pressed.emit()
			return
	ok(false, "Settings offers the replay at the %s" % from)


func _same(before: String, when: String) -> void:
	ok(FileAccess.get_file_as_string(Game.save_path) == before, "the save is the same, byte for byte, %s" % when)
	Game.save_game()
	ok(not Game.replaying() and FileAccess.get_file_as_string(Game.save_path) == before, "and so is the hero in play %s" % when)
	var eq: Dictionary = Game.profile.equip
	ok(eq.weapon1.name == "Kept Blade" and Game.player._gear_key == str([eq.chest.uid, null, eq.weapon1.uid, eq.weapon1.plus, eq.chest.plus]), "wearing their own gear %s" % when)


## The opening again, from Settings, on a played save.
func _replays() -> void:
	set_process(false)
	var before := _veteran()
	for from: String in ["title", "Hearth"]:
		if from == "Hearth":
			Game.main.title()
			Game.main.start_game()
		_again(from)
		await get_tree().create_timer(1.2).timeout
		ok(Game.main.story != null and Game.main.story.chapter == "village" and not get_tree().paused and not Game.main.in_title, "the replay begins from the %s" % from)
		for c: String in Story.CHAPTERS:
			if c != "village": Game.main.story._enter(c)
			await get_tree().create_timer(0.3).timeout
			Game.profile.embers += 50
			if c in ["hunt", "prince"]: ok(Game.profile.level == 1 and Game.profile.equip.weapon1.name != "Kept Blade", "%s is replayed by a prince in ordinary gear" % c)
			Game.main.open_menu("pause")
			Game.main.close_menu()
			ok(FileAccess.get_file_as_string(Game.save_path) == before, "%s: closing the game here would lose nothing" % c)
		if from == "title": Game.main.title()
		else: await Game.main.end_story()
		await get_tree().create_timer(0.3).timeout
		ok(Game.main.story == null and Game.main.world is Hub, "the replay ends at the %s" % from)
		_whole("after a replay")
		_same(before, "after leaving a replay from the %s" % from)
	# What is set meanwhile stays set; and there is nothing to replay before the end has been seen
	_again("Hearth")
	await get_tree().create_timer(1.2).timeout
	Game.profile.settings.music = 0.35
	Game.main.title()
	ok(is_equal_approx(Game.setting("music"), 0.35), "settings changed during a replay are kept")
	Game.profile.settings.music = Game.SETTINGS.music
	Game.profile.story = "cave"
	Game.main.menus.open("settings")
	ok(not Game.main.menus._host.find_children("*", "Button", true, false).any(func(b: Button) -> bool: return "Replay" in b.text), "no replay is offered in the middle of the opening")
	Game.main.title()
	await get_tree().create_timer(0.3).timeout
	set_process(true)


func _whole(when: String) -> void:
	var p := Game.player
	ok(not p.deathless and not p.calm and p.visible and p.model.scale == Vector3.ONE and p.model.dye == Folk.LOOKS.get(Game.profile.equip.chest.get("look", ""), {}).get("dye", Color(1, 1, 1, 0)), "the hero is himself again %s" % when)
	ok(not Game.hud.bare and Game.hud.goal_at == null and Game.camera.cam.far == 90.0, "the screen and the camera are too %s" % when)


func _after(from: String) -> void:
	ok(Game.profile.story == Story.DONE, "the save knows the opening is over")
	ok(Game.main.world is Hub and Game.player.control and Game.hud.visible, "the hero stands at the Hearth, ready")
	ok(Game.stats.damage < 20.0 or OS.get_environment("REPLAY") == "1", "with nothing of the boy's strength left")
	_whole("at the end")
	var chapters := Story.CHAPTERS.slice(maxi(Story.CHAPTERS.find(from), 0))
	for c in chapters: ok(seen.has(c), "%s was played" % c)
	for l: Array in (Story.VILLAGE if "village" in chapters else []) + (Story.RESCUE + Story.AFTER if "cave" in chapters else []) + Story.RESISTANCE: ok(seen.has(l[1]), "heard: %s" % l[1])
	if "cave" in chapters:
		ok(seen.get("weak", 99.0) == Opening.BOY_HIT.x and seen.get("strong", 0.0) == Opening.BOY_HIT.y, "the boy's blows grow from %.0f to %.0f" % [seen.get("weak", 0.0), seen.get("strong", 0.0)])
		ok(seen.has("down"), "the great wolf puts him on the ground")
		ok(seen.has("ember"), "the ember breaks free")
		ok(not seen.has("unprovoked"), "no wolf turns on him that he has not struck")
		ok(seen.get("slain", 0) == Opening.PACK and not seen.has("offbeat"), "the glow keeps step with the wolves, then with the great wolf")
		ok(seen.get("alpha_hp", 1.0) < 0.15 and not seen.has("helped"), "he brings the great wolf down himself (last seen at %.2f)" % seen.get("alpha_hp", 1.0))
		print("the great wolf took %.0f s; the pack left him %.0f%% of his health at worst" % [seen.get("alpha_s", 0.0), seen.get("pack_low", 1.0) * 100.0])
	ok(not seen.has("tip"), "no helper text comes up")
	ok(longest <= 10.0, "nothing is only watched for more than 10 s (%.1f)" % longest)
	ok(Game.profile.deaths == 0, "nobody dies of it")


# --- the bot -----------------------------------------------------------------------------------
func _process(dt: float) -> void:
	var st: Opening = Game.main.story
	if st == null:
		Controls.touch_move = Vector2.ZERO
		return
	clock += dt
	if st.chapter == "prince" and OS.get_environment("EMPTY") == "1": st._groups.clear()
	var p := Game.player
	if not seen.has(st.chapter):
		seen[st.chapter] = true
		_chapter_t[st.chapter] = roundf(clock)
	var h: Array = _heavy.get_or_add(st.chapter, [0, 0])
	h[0] = maxi(h[0], int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)))
	h[1] = maxi(h[1], int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME) / 1000.0))
	if not Game.hud._tip.is_empty(): seen.tip = true
	if st.chapter == "cave":
		seen.weak = minf(seen.get("weak", 99.0), Game.stats.damage) if Game.hud.bare else seen.get("weak", 99.0)
		seen.strong = maxf(seen.get("strong", 0.0), Game.stats.damage)
		if p.state == Player.S.SCRIPTED: seen.down = true
		if is_instance_valid(st.ember): seen.ember = true
		_watch_cave(st)
	var talk: Talk = st._talk if is_instance_valid(st._talk) else null
	if st.busy and talk == null:
		watched += dt
		_stretch += dt
		longest = maxf(longest, _stretch)
	else: _stretch = 0.0
	if shots != "":
		_shot_t -= dt
		if _shot_t <= 0.0:
			_shot_t = 0.8 if st.busy or st._hovers else 3.0
			_picture(st.chapter)
	_press_t -= dt
	if talk:
		Controls.touch_move = Vector2.ZERO
		if talk.at >= 0 and talk.at < talk.lines.size(): seen[talk.lines[talk.at][1]] = true
		if _press_t <= 0.0:
			_press_t = 0.9 if shots != "" else 0.3
			_press(Vector2(400, 300))
		return
	if st.busy or not p.control:
		Controls.touch_move = Vector2.ZERO
		return
	if st.chapter == "cave" and st._wolves.size() == Opening.PACK and p.global_position.distance_to(Cave.GIRL) < 7.5 and _stood < 5.0:       # right behind them, doing nothing
		if _stood == 0.0: _hp = p.hp
		_stood += dt
		_walk(Vector3.ZERO)
		if _stood >= 5.0:
			ok(p.hp == _hp and st._wolves.all(func(b: Beast) -> bool: return b.quarry == Cave.GIRL), "the wolves leave him alone until he strikes")
			ok(st._wolves.all(func(b: Beast) -> bool:
				var to := (Cave.GIRL - b.global_position) * Vector3(1, 0, 1)
				return to.length() < 6.0 and b._fwd().dot(to.normalized()) > 0.95), "they stand round the girl and face her")
		return
	if Game.hud.prompt != "" and _press_t <= 0.0:
		_press_t = 0.5
		_press(Game.hud._prompt_rect().get_center())
		return
	var foe: Foe = null
	for f in Game.foes:
		if f.global_position.distance_to(p.global_position) < 11.0 and (foe == null or f.global_position.distance_to(p.global_position) < foe.global_position.distance_to(p.global_position)): foe = f
	if foe and not p.calm and (st.chapter != "cave" or _stood >= 5.0):
		var to := foe.global_position - p.global_position
		_walk(to if to.length() > 2.0 else Vector3.ZERO)
		_attack_t -= dt
		if to.length() < 3.4 and _attack_t <= 0.0:
			_attack_t = 0.24 if OS.get_environment("IDLE") != "1" else 2.5
			p.buffer("light")
		return
	if Game.hud.goal_at != null: _go_to(Game.hud.goal_at, dt)
	elif st.chapter == "cave": _go_to(Cave.MIDDLE, dt)
	else: _walk(Vector3.ZERO)


## Notes whatever in the cave does not go as it should.
func _watch_cave(st: Opening) -> void:
	var g := st.growth
	for b: Variant in st._wolves:
		if is_instance_valid(b) and b.alive and b.quarry == Vector3.INF and b.hp >= b.max_hp: seen.unprovoked = true
	if st._slain < Opening.PACK and not is_equal_approx(g, 0.5 * st._slain / Opening.PACK): seen.offbeat = true
	if st._slain != int(seen.get("slain", 0)):
		seen.slain = st._slain
		if (Game.main.world as Cave).flare < 0.5: seen.offbeat = true
	if is_instance_valid(st._alpha) and st._alpha.alive:
		if not seen.has("alpha"): seen.alpha = clock
		seen.alpha_s = clock - seen.alpha
		seen.alpha_hp = st._alpha.hp / st._alpha.max_hp
		if absf(g - (1.0 - 0.5 * seen.alpha_hp)) > 0.06: seen.offbeat = true
		if is_instance_valid(st.ember): seen.helped = true
	elif not seen.has("alpha") and st._slain > 0 and st._slain < Opening.PACK: seen.pack_low = minf(seen.get("pack_low", 1.0), Game.player.hp / Game.stats.hp)


func _go_to(to: Vector3, dt: float) -> void:
	var p := Game.player.global_position
	var d := to - p
	d.y = 0.0
	if d.length() < 1.0:
		_walk(Vector3.ZERO)
		return
	_stuck_t += dt
	if _stuck_t > 0.5:
		_side = (1.2 if _side <= 0.0 else -1.2) if p.distance_to(_last) < 0.8 else move_toward(_side, 0.0, 0.6)
		_last = p
		_stuck_t = 0.0
	_walk(d.normalized().rotated(Vector3.UP, _side))


## Pushes the stick toward a direction in the world.
func _walk(d: Vector3) -> void:
	d.y = 0.0
	var v := Game.camera.basis_flat().inverse() * d.limit_length(1.0)
	Controls.touch_move = Vector2(v.x, v.z)


## E, or on a touchscreen a tap at this place on the screen.
func _press(at: Vector2) -> void:
	for down: bool in [true, false]:
		var e: InputEvent
		if Controls.touch:
			e = InputEventScreenTouch.new()
			e.index = 3
			e.position = get_viewport().get_final_transform() * Game.hud.get_global_transform_with_canvas() * at
		else:
			e = InputEventKey.new()
			e.physical_keycode = KEY_E
			e.keycode = KEY_E
		e.pressed = down
		if down: Input.parse_input_event(e)
		else: get_tree().create_timer(0.08).timeout.connect(func() -> void: Input.parse_input_event(e))


func _picture(what: String) -> void:
	_n += 1
	get_viewport().get_texture().get_image().save_jpg("%s/%03d_%s.jpg" % [shots, _n, what], 0.88)

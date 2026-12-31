class_name Opening
extends Node
## Plays the story before the first floor: the boy who went up the mountain, and the son who came home (words and animals: scripts/data/story.gd).
## Each chapter has a _build_ that puts up its place at once and a _play_ that runs until it hands over to the next.
## The boy is played on a borrowed profile, so nothing he does touches the save but the chapter he has reached.

const BOY_HIT := Vector2(2.0, 23.0)          ## what his blows are worth before the ember wakes, and after
const PACK := 7                              ## wolves round the girl. Between them they are worth half the ember's glow, the great wolf the other half
const BITES := 5                             ## his half is heard in this many steps
const HOVER := Vector3(0, 3.3, 0)

var chapter := ""
var busy := false                ## the story is speaking or showing something: the player waits
var main: Node = Game.main
var growth := 0.0                ## 0 to 1: how brightly the ember glows, and how much of its strength the boy has
var ember: Node3D                ## once it has broken free
var _hovers := false
var _light := OmniLight3D.new()
var _talk: Talk
var _caption: Label
var _tapped := false
var _showing := false
var _girl: ActorModel
var _wolves: Array[Beast] = []
var _slain := 0
var _alpha: Beast
var _bites := 0                  # steps of his half already heard
var _nests: Array = []           # where small animals are still to come
var _groups: Array = []          # foes still to come: [z the hero must pass, [places]]
var _march: Array[Dictionary] = []
var _downs := 0
var _basket_seen := false
var _diggers: Array[ActorModel] = []


func begin(ch: String) -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	_light.light_color = Color(1.0, 0.5, 0.18)
	_light.light_energy = 0.0
	_light.omni_range = 8.0
	add_child(_light)
	Game.player.deathless = true
	Game.player.floored.connect(_on_floored)
	_enter(ch if ch in Story.CHAPTERS else Story.CHAPTERS[0])
	call("_play_" + chapter)


## Everything as it was before the story, whatever moment it is left at.
func close() -> void:
	var p := Game.player
	p.floored.disconnect(_on_floored)
	p.deathless = false
	p.calm = false
	p.visible = true
	p.walk = Vector3.ZERO
	p.model.anim.speed_scale = 1.0
	_be_the_hero()
	_quiet()
	Game.hud.bare = false
	Game.hud.visible = true
	Game.camera.follow(0.0)
	if is_instance_valid(_talk): _talk.queue_free()
	if is_instance_valid(_caption): _caption.queue_free()


# --- between chapters ------------------------------------------------------------------
func _enter(ch: String) -> void:
	chapter = ch
	Game.own().story = ch
	Game.save_game()
	_nests.clear()
	_groups.clear()
	_march.clear()
	_wolves.clear()
	_diggers.clear()
	_slain = 0
	_alpha = null
	_bites = 0
	_basket_seen = false
	_quiet()
	if ch in ["hunt", "prince"]: _be_the_hero()
	else: _be_the_boy()
	call("_build_" + ch)
	Game.player.restore()


func _go(ch: String) -> void:
	_hold()
	await main._fade_to(1.0, 0.6)
	_enter(ch)
	await _frames(3)
	main._fade_to(0.0, 0.9)
	_release()
	call("_play_" + ch)


func _place(p: Vector3, toward: Vector3) -> void:
	var d := toward - p
	Game.player.teleport(p + Vector3.UP * 0.05, atan2(d.x, d.z))
	Game.camera.snap(p, atan2(-d.x, -d.z))


func _quiet() -> void:
	Game.hud.goal_at = null
	Game.hud.prompt = ""
	Game.hud.hush()


## Where the story leads next. A small light shows it; nothing is spelled out.
func _goal(where: Vector3) -> void: Game.hud.goal_at = where


# --- who is being played ------------------------------------------------------------------
func _be_the_boy() -> void:
	var p := Game.player
	var b := Game.new_profile()
	b.skills = {}
	b.slots = ["", ""]
	b.equip.erase("weapon2")
	b.equip.weapon1.model = "stick"
	b.equip.weapon1.base = {"damage": BOY_HIT.x}
	b.equip.chest.merge({"model": Folk.LOOKS.boy.model, "look": "boy"}, true)
	b.story = chapter
	Game.lend(b)
	Folk.dress(p.model, "boy")
	Game.hud.bare = true
	growth = 0.0
	_strengthen(0.0)


func _be_the_hero() -> void:
	var p := Game.player
	p.model.scale = Vector3.ONE
	_light.light_energy = 0.0
	Game.hud.bare = false
	Game.give_back()
	p._gear_key = ""
	p.refresh_gear()
	p.gauge = 0.0
	p.style = 0.0


## The ember's strength in him: harder blows, and a little taller.
func _strengthen(k: float) -> void:
	growth = clampf(k, growth, 1.0)
	Game.stats.damage = lerpf(BOY_HIT.x, BOY_HIT.y, pow(growth, 1.3))
	Game.player.model.scale = Vector3.ONE * Folk.LOOKS.boy.size * lerpf(1.0, 1.16, growth)


## The ember is brighter by a step: it swells and is heard, and some of its light goes into him.
func _kindle(k: float) -> void:
	_strengthen(k)
	var p := Game.player
	if main.world is Cave: main.world.flare = 1.0
	Sfx.play("kindle", -1.0, 0.0, lerpf(0.8, 1.6, growth))
	Game.fx.ring(Vector3(Cave.EMBER.x, 0.1, Cave.EMBER.z + 1.0), lerpf(4.0, 12.0, growth), Color(1.0, 0.55, 0.2), 0.8)
	p.model.rim = Color(0.5, 0.36, 0.22).lerp(Color(1.6, 0.6, 0.15), growth)
	p.model.set_tint(Color.WHITE)
	for part: String in Folk.LOOKS.boy.off: p.model.strip(part)
	p.model.equip("stick", false, Color.WHITE, Color(1.0, 0.42, 0.1) * growth * 3.0)
	p.heal(Game.stats.hp * 0.12, false)
	Game.fx.burst(p.global_position + Vector3.UP, Color(1.0, 0.5, 0.15), 10, 4.0, 1.2, 0.6, Vector3.UP, 70.0, -3.0)
	Game.vibrate(30)


# --- telling --------------------------------------------------------------------------------
## Takes the hero out of the player's hands.
func _hold() -> void:
	busy = true
	Game.player.control = false
	Game.player.walk = Vector3.ZERO
	Game.hud.release_touches()
	Game.hud.prompt = ""
	Game.camera.lock = null


func _release() -> void:
	await get_tree().physics_frame         # the press that ended it must not swing the sword as well
	await get_tree().physics_frame
	Game.hud.visible = true
	Game.player.control = true
	Game.player._buf = ""
	busy = false


func _wait(t: float) -> void:
	while t > 0.0:
		await get_tree().process_frame
		if not get_tree().paused: t -= get_process_delta_time()


func _frames(n: int) -> void:
	for i in n: await get_tree().process_frame


func _until(fn: Callable) -> void:
	while not fn.call(): await get_tree().process_frame


func _near(p: Vector3, r: float) -> void:
	await _until(func() -> bool: return _flat(p) < r)


func _flat(p: Vector3) -> float:
	var h := Game.player.global_position
	return Vector2(h.x - p.x, h.z - p.z).length()


## A conversation. cast: name -> the figure who answers to it. on_line(i) may stage something.
func _converse(lines: Array, cast: Dictionary, from: Vector3, to: Vector3, on_line := Callable(), ease_in := 0.9) -> void:
	_hold()
	Game.hud.hush()
	Game.hud.visible = false
	Game.camera.show_from(from, to, ease_in)
	var p := Game.player
	var mid := Vector3.ZERO
	for m: Node3D in cast.values(): mid += m.global_position / cast.size()
	p.face = atan2(mid.x - p.global_position.x, mid.z - p.global_position.z)
	_talk = Talk.open(Game.hud.get_parent(), lines)
	_talk.process_mode = Node.PROCESS_MODE_PAUSABLE
	var line := func(i: int) -> void:
		var who: Node3D = cast.get(lines[i][0], p.model)
		var other: Vector3 = p.global_position if who != p.model else mid
		if who != p.model:
			var d := other - who.global_position
			create_tween().tween_property(who, "rotation:y", who.rotation.y + angle_difference(who.rotation.y, atan2(d.x, d.z)), 0.3)
		if on_line.is_valid(): on_line.call(i)
	_talk.spoke.connect(line)
	line.call(0)
	await _talk.finished


## The end of a conversation, with the camera going back behind the hero.
func _resume() -> void:
	Game.camera.follow(0.8)
	await _release()


## A few words from somebody one stops to talk to.
func _gossip(m: ActorModel, key: String) -> void:
	var d := Game.player.global_position - m.global_position
	m.rotation.y = atan2(d.x, d.z)
	Game.hud.say(m, Story.GOSSIP[key][1], 5.5)
	Sfx.play("ui", -8.0)


func _person(who: String, p: Vector3, toward: Vector3, clip := "Idle") -> ActorModel:
	var m := Folk.make(who, clip)
	main.world.add_child(m)
	m.position = p
	m.rotation.y = atan2(toward.x - p.x, toward.z - p.z)
	main.world.box(Vector3(0.8, 2, 0.8), Transform3D(Basis.IDENTITY, p + Vector3.UP))
	return m


# --- 1. the village ---------------------------------------------------------------------------
const WELL := Vector3(0.2, 0, 4.2)

func _build_village() -> void:
	var w := Homeland.new()
	main.stage(w)
	w.build(0, "morning")
	_place(w.spawn, Vector3.ZERO)
	Game.player.calm = true
	Game.player.model.equip("")
	Game.player.model.trail.active = false


func _play_village() -> void:
	var w: Homeland = main.world
	var mother := _person("mother", Vector3(-1.4, 0, 3.6), Vector3(1.4, 0, 3.9))
	var cutter := _person("woodcutter", Vector3(1.7, 0, 3.9), Vector3(-1.4, 0, 3.6))
	var farmer := _person("farmer", Vector3(7.5, 0, 25.5), Vector3(3, 0, 34))
	var child := _person("child", Vector3(-9.5, 0, 9.0), Vector3(0, 0, 20))
	var told := [false]
	w.add_interactable(farmer.position, "Talk", func() -> void: _gossip(farmer, "after" if told[0] else "smith"))
	w.add_interactable(child.position, "Talk", func() -> void: _gossip(child, "child"))
	_goal(WELL)
	await _near(WELL, 14.0)
	Game.hud.say(mother, Story.OVERHEARD[0])
	var joined := [false]
	var join := w.add_interactable(WELL + Vector3(0, 0, 1.0), "Join the talk", func() -> void: joined[0] = true, 3.6)
	await _wait(1.8)
	if not joined[0]: Game.hud.say(cutter, Story.OVERHEARD[1])
	await _until(func() -> bool: return joined[0])
	w.interactables.erase(join)
	await _converse(Story.VILLAGE, {Story.MOTHER: mother, "The woodcutter": cutter}, Vector3(4.6, 2.5, 9.6), Vector3(-0.2, 1.2, 3.9), func(i: int) -> void:
		if i < Story.VILLAGE.size() - 1: return
		cutter.play("Interact", 1.0)
		cutter.anim.queue("Idle")
		Game.player.model.equip("stick")
		Sfx.play("loot0", -6.0))
	told[0] = true
	Game.player.calm = false
	await _resume()
	_goal(Homeland.PATH_WEST)
	await _near(Homeland.PATH_WEST, 9.0)
	_go("mountain")


# --- 2. the mountain -----------------------------------------------------------------------------
func _build_mountain() -> void:
	var w := Mountain.new()
	main.stage(w)
	w.build()
	_place(w.spawn, w.along(0.12))
	for share in Mountain.NESTS: _nests.append(w.along(share))
	_spill(w)


## The girl's basket, tipped over just short of the cave, in a shaft of sun. What was in it lies before it, toward whoever comes up the path.
func _spill(w: Mountain) -> void:
	var b := w.along(Mountain.BASKET)
	var on := (Mountain.MOUTH - b).normalized()
	on.y = 0.0
	var side := on.cross(Vector3.UP)
	b += side * 0.7
	var basket := Art.node("basket", "prop", Color(1.1, 0.85, 0.55))
	w.add_child(basket)
	basket.position = w.at(b.x, b.z, 0.66)
	basket.rotation = Vector3(1.2, atan2(-on.x, -on.z) + 0.35, 0)
	basket.scale = Vector3.ONE * 2.9
	for i in 11:
		var p := b - on * (0.9 + i * 0.26) + side * sin(i * 2.4) * (0.35 + i * 0.1)
		w.add_child(_spilled(w, p))
	var beam := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(3.4, 9.0)
	q.center_offset = Vector3(0, 4.5, 0)
	beam.mesh = q
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/sunbeam.gdshader")
	beam.material_override = m
	beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	beam.position = w.at(b.x, b.z)
	w.add_child(beam)
	var sun := OmniLight3D.new()
	sun.light_color = Color(1.0, 0.8, 0.48)
	sun.light_energy = 1.6
	sun.omni_range = 7.0
	sun.position = w.at(b.x, b.z, 2.4)
	w.add_child(sun)


func _spilled(w: Mountain, p: Vector3) -> Node3D:
	var m := Art.node("mushrooms")
	m.position = w.at(p.x, p.z)
	m.rotation = Vector3(0.5, p.x * 9.0, 0.3)
	m.scale = Vector3.ONE * 1.15
	return m


func _play_mountain() -> void:
	var w: Mountain = main.world
	_goal(w.along(0.2))
	await _near(w.along(Mountain.BASKET), 7.0)
	_basket_seen = true
	Game.hud.say(Game.player, Story.BASKET, 4.0)
	Sfx.play("howl_far", -10.0, 0.0)
	_goal(Mountain.MOUTH)
	await _near(Mountain.MOUTH, 5.6)
	Sfx.play("growl1", -10.0)
	_go("cave")


## Small animals along the path: they come up as the boy does, and are forgotten once he has passed.
func _tick_mountain() -> void:
	var w: Mountain = main.world
	if Game.hud.goal_at != null and not _basket_seen:
		var best := 0
		var bd := 1e9
		for i in range(0, w._pts.size(), 4):
			var d := _flat(w._pts[i])
			if d < bd:
				bd = d
				best = i
		Game.hud.goal_at = w._pts[mini(best + 26, w._pts.size() - 24)]
	for i in range(_nests.size() - 1, -1, -1):
		if _flat(_nests[i]) > 21.0: continue
		var n: Vector3 = _nests.pop_at(i)
		for k in 3:
			var b := Beast.make("rat")
			w.add_child(b)
			var p := n + Vector3(sin(k * 2.1), 0, cos(k * 2.1)) * 2.0
			b.global_position = w.at(p.x, p.z, 0.1)
			b._home = b.global_position
	for f in Game.foes.duplicate():
		if _flat(f.global_position) > 34.0: f.queue_free()


# --- 3. the cave ------------------------------------------------------------------------------------
func _build_cave() -> void:
	var w := Cave.new()
	main.stage(w)
	w.build()
	_place(w.spawn, Cave.MIDDLE)
	_girl = _person("girl", Cave.GIRL, Cave.MIDDLE, "Blocking")
	for i in PACK:
		var a := (i + 0.5) * TAU / PACK
		_wolf(Cave.GIRL + Vector3(sin(a), 0, cos(a)) * (3.9 if i % 2 else 4.5)).corner(Cave.GIRL)


func _wolf(p: Vector3, k := "wolf") -> Beast:
	var b := Beast.make(k)
	main.world.add_child(b)
	b.global_position = p + Vector3.UP * 0.05
	b.reset_physics_interpolation()
	if k == "wolf":
		_wolves.append(b)
		b.died.connect(func(_f: Foe) -> void:
			_slain += 1
			_kindle(0.5 * _slain / PACK))
	return b


func _play_cave() -> void:
	var w: Cave = main.world
	_goal(Cave.GIRL)
	await _until(func() -> bool: return Game.player.global_position.z < Cave.THRESHOLD + 3.0)
	# Only watched: two and a half seconds of it
	_hold()
	Game.camera.show_from(Vector3(21.6, 2.5, 21.0), Cave.GIRL + Vector3(-0.5, 0.7, -1.0), 0.9)
	Sfx.play("growl2", -8.0)
	Sfx.play("snarl1", -14.0)
	await _wait(0.9)
	Game.hud.say(_girl, Story.CORNERED[0], 2.4)
	await _wait(1.7)
	Game.camera.follow(0.7)
	await _release()
	# They have her cornered and pay him no heed. Each turns on him only when he strikes it.
	await _until(func() -> bool: return _wolves.any(func(b: Variant) -> bool: return not is_instance_valid(b) or b.quarry == Vector3.INF))
	Sfx.play("howl_pack", -9.0, 0.0)
	for b: Variant in _wolves.filter(func(b: Variant) -> bool: return is_instance_valid(b) and b.quarry != Vector3.INF).slice(0, 3): b.howl(randf_range(0.6, 0.75))
	Sfx.music("music_battle")
	await _until(func() -> bool: return _left() <= PACK - 3)
	Game.hud.say(_girl, Story.CORNERED[1], 4.0)
	await _until(func() -> bool: return _left() == 0)
	Sfx.music("")
	await _wait(1.2)
	_girl.loop("Idle")
	await _near(Cave.GIRL, 3.6)
	await _until(func() -> bool: return Game.player.is_on_floor() and Game.player.state == Player.S.MOVE)
	await _converse(Story.RESCUE, {Story.GIRL: _girl}, Cave.GIRL + Vector3(5.2, 2.3, 3.6), Cave.GIRL + Vector3(-0.2, 1.1, 1.4), func(i: int) -> void:
		if i < Story.RESCUE.size() - 1: return
		_girl.loop("Blocking")
		Sfx.play("alpha_growl1", -6.0, 0.0)
		Game.camera.shake(0.5))
	_quiet()
	await _great_wolf()
	await _ember_wakes(w)
	_girl.loop("Idle")
	await _converse(Story.AFTER, {Story.GIRL: _girl}, _side_of(_girl.global_position, Game.player.global_position), (_girl.global_position + Game.player.global_position) * 0.5 + Vector3.UP * 1.6, Callable(), 0.0)
	_rise()


func _left() -> int:
	return _wolves.filter(func(b: Variant) -> bool: return is_instance_valid(b) and b.alive).size()


## A place to look at two people from, on the side that has more room in the chamber.
func _side_of(a: Vector3, b: Vector3) -> Vector3:
	var mid := (a + b) * 0.5
	var d := b - a
	d.y = 0.0
	var out := d.normalized().cross(Vector3.UP) if d.length() > 0.5 else Vector3.RIGHT
	if (mid + out * 6.0).distance_to(Cave.MIDDLE) > (mid - out * 6.0).distance_to(Cave.MIDDLE): out = -out
	return mid + out * clampf(d.length() * 0.75, 5.0, 11.0) + Vector3.UP * 2.6


## It comes out of the dark, and he goes down. He gets up again, and kills it: the closer it is to death, the brighter the ember.
func _great_wolf() -> void:
	var p := Game.player
	var from := p.global_position + Vector3(-3.5, 0, 15.0)
	var a := _wolf(from, "alpha")
	a.held = true
	a._face = a._yaw_to(p.global_position)
	a.model.rotation.y = a._face
	a.model.play("Pounce", 1.35, 0.0, 0.2)
	Game.camera.show_from(Cave.GIRL + Vector3(4.6, 2.6, -1.0), from.lerp(p.global_position, 0.55) + Vector3.UP * 1.3, 0.3)
	await _wait(0.3)
	var to := p.global_position + Vector3(-0.3, 0, 1.8)
	var tw := create_tween()
	tw.tween_method(func(k: float) -> void: a.global_position = from.lerp(to, k) + Vector3.UP * sin(k * PI) * 2.4, 0.0, 1.0, 0.42)
	await tw.finished
	Game.fx.ring(to, 5.0, Color(0.8, 0.7, 0.6))
	Game.fx.burst(to, Color(0.5, 0.45, 0.4), 24, 9.0, 2.0, 0.6, Vector3.UP, 80.0, 14.0)
	Sfx.play("explode", -2.0)
	Sfx.play("alpha_bite1", -4.0, 0.0)
	Sfx.play("hurt")
	Game.camera.shake(1.0)
	Game.hitstop(0.1)
	Game.hud.visible = true
	Game.hud.hurt_flash()
	p.hp = Game.stats.hp * 0.06
	p.face = a._yaw_to(p.global_position)
	p.knock_down(Vector3(5.0, 0, -7.0), 1.3, 0.6)
	await _wait(0.5)
	a.howl(0.75)
	Sfx.play("alpha_howl", -6.0, 0.0)
	Game.camera.follow(1.0)
	await _wait(3.3)               # it howls to the end before it comes for him
	await _until(func() -> bool: return p.state != Player.S.SCRIPTED)
	Game.fx.ring(p.global_position, 4.0, Color(1.0, 0.55, 0.2), 0.6)
	Sfx.play("ignite", -6.0)
	Sfx.music("music_battle")
	a.held = false
	a._cd = 0.6
	_alpha = a
	Game.hud.bosses.assign([a])
	_quiet()
	await _release()
	_downs = 0
	await a.died
	Game.hitstop(0.3)
	Game.camera.kick(8.0)
	Game.camera.shake(1.0)
	Game.vibrate(80)
	_alpha = null
	_kindle(1.0)
	Sfx.music("")
	await _wait(1.3)
	Game.hud.bosses.clear()


## With the great wolf dead the ember is wide awake. It tears loose from its rock and comes to him.
func _ember_wakes(w: Cave) -> void:
	var p := Game.player
	await _until(func() -> bool: return p.is_on_floor() and p.state == Player.S.MOVE)
	_hold()
	p.face = atan2(Cave.EMBER.x - p.global_position.x, Cave.EMBER.z - p.global_position.z)
	Game.camera.show_from(_side_of(Cave.EMBER, p.global_position), (Cave.EMBER + p.global_position) * 0.5 + Vector3.UP * 1.4, 0.7)
	await _wait(0.8)
	ember = w.ember
	Sfx.play("ignite")
	Sfx.play("break")
	Game.camera.shake(1.0)
	Game.fx.explosion(Cave.EMBER, 5.0)
	Game.fx.burst(Cave.EMBER, Color(0.6, 0.5, 0.45), 26, 12.0, 1.6, 0.9, Vector3(0, 0.6, 1), 60.0, 14.0)
	ember.scale = Vector3.ONE * 1.5
	var from := ember.global_position
	var fly := create_tween()
	fly.tween_method(func(k: float) -> void:
		ember.global_position = from.lerp(p.global_position + HOVER, k) + Vector3.UP * sin(k * PI) * 3.0
		_sparks(ember.global_position), 0.0, 1.0, 1.4).set_trans(Tween.TRANS_SINE)
	await fly.finished
	_hovers = true
	p.heal(Game.stats.hp, false)
	Game.fx.ring(p.global_position, 6.0, Color(1.0, 0.6, 0.25), 0.8)
	Sfx.play("kindle", 0.0, 0.0, 1.0)
	await _wait(1.0)


func _sparks(p: Vector3) -> void:
	Game.fx.burst(p, Color(1.0, 0.5, 0.15), 3, 1.6, 1.3, 0.5, Vector3.UP, 180.0, -1.0)


func _on_floored() -> void:
	_downs += 1
	if chapter == "cave" and is_instance_valid(_girl):
		Game.hud.say(_girl, Story.DOWN[mini(_downs - 1, 1)], 3.0)


# --- the ember comes home ---------------------------------------------------------------------------------
## Three pictures of the same place, about nine seconds in all. A tap moves on.
func _rise() -> void:
	_hold()
	Game.hud.visible = false
	await main._fade_to(1.0, 0.5)
	_hovers = false
	ember = null
	_quiet()
	var w := Homeland.new()
	main.stage(w)
	w.build(0, "dusk", false, true)
	Game.player.visible = false
	Game.player.teleport(Vector3(0, 0.1, 60), PI)
	_caption = Ui.label("", 27, Color(1.0, 0.92, 0.8), Ui.face)
	_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_caption.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_caption.add_theme_constant_override("outline_size", 10)
	_caption.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.7))
	_caption.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	_caption.offset_left = 60.0
	_caption.offset_right = -60.0
	_caption.offset_top = -130.0
	_caption.offset_bottom = -50.0
	Game.hud.get_parent().add_child(_caption)
	Game.hud.get_parent().move_child(_caption, 1)       # over the world, under the fade
	var stone := _loose_ember(1.0)
	w.add_child(stone)
	_showing = true
	# The village: the two of them on the path, the ember above
	w.show_age(0)
	var pair: Array[ActorModel] = [Folk.make("boy", "Walking_A"), Folk.make("girl", "Walking_A")]
	for i in 2:
		w.add_child(pair[i])
		pair[i].rotation.y = PI / 2
	pair[0].equip("stick")
	var walk := create_tween()
	walk.tween_method(func(x: float) -> void:
		pair[0].position = Vector3(x, 0, 1.2)
		pair[1].position = Vector3(x + 0.5, 0, 2.6)
		stone.position = Vector3(x + 0.2, 3.0 + 0.12 * sin(x * 2.0), 1.9), -19.0, -12.0, 4.6)
	Game.camera.show_from(Vector3(-7.5, 2.2, 7.5), Vector3(-15.5, 1.9, 1.0), 0.0)
	await _picture(0, 2.5)
	walk.kill()
	for m in pair: m.queue_free()
	# The small kingdom
	w.show_age(1)
	stone.position = Vector3(0, 2.0, 0)
	stone.scale = Vector3.ONE * 1.8
	Game.camera.show_from(Vector3(11.0, 6.4, 20.5), Vector3(-2, 2.5, -4), 0.0)
	Game.camera.show_from(Vector3(8.5, 4.8, 16.5), Vector3(-1.5, 2.6, -4), 3.0)
	await _picture(1, 2.4)
	# The fortress, and up its tower
	w.show_age(2)
	stone.position = Homeland.CROWN
	stone.scale = Vector3.ONE * 34.0
	(stone.get_child(1) as OmniLight3D).omni_range = 90.0
	Game.camera.show_from(Vector3(0, 2.4, 60), Vector3(0, 24, -58), 0.0)
	Game.camera.show_from(Vector3(0, 3.0, 58), Vector3(0, 240, -142), 2.8)     # from the street up the whole height of it
	await _picture(2, 3.0)
	_showing = false
	_caption.queue_free()
	Game.player.visible = true
	_enter("hunt")
	await _frames(3)
	main._fade_to(0.0, 1.0)
	_release()
	_play_hunt()


## Shows a picture that has been set up behind the fade, then closes it again.
func _picture(i: int, t: float) -> void:
	_caption.text = Story.RISE[i]
	_tapped = false
	await _frames(2)
	main._fade_to(0.0, 0.3)
	if i > 0: Sfx.play("ignite", -10.0, 0.0, 0.8 + i * 0.1)
	while t > 0.0 and not _tapped:
		await get_tree().process_frame
		if not get_tree().paused: t -= get_process_delta_time()
	await main._fade_to(1.0, 0.25)


func _loose_ember(size: float) -> Node3D:
	var n := Node3D.new()
	var m := MeshInstance3D.new()
	m.mesh = Art.mesh("the_ember")
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/ember.gdshader")
	mat.set_shader_parameter("life", 1.0)
	m.material_override = mat
	n.add_child(m)
	var l := OmniLight3D.new()
	l.light_color = Color(1.0, 0.5, 0.18)
	l.light_energy = 5.0
	l.omni_range = 12.0
	n.add_child(l)
	var halo := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2.ONE * 1.9
	halo.mesh = q
	halo.material_override = Game.fx.glow_mat(Color(1.0, 0.45, 0.13, 0.55))
	n.add_child(halo)
	n.scale = Vector3.ONE * size
	return n


func _input(e: InputEvent) -> void:
	if _showing and e.is_pressed() and not e.is_echo() and not e.is_action("pause") and (e is InputEventKey or e is InputEventMouseButton or e is InputEventScreenTouch or e is InputEventJoypadButton): _tapped = true


# --- 4. the hunt ----------------------------------------------------------------------------------------
func _build_hunt() -> void:
	var w := Camp.new()
	main.stage(w)
	w.build()
	_place(w.spawn, Camp.FIRE)


func _play_hunt() -> void:
	var w: Camp = main.world
	Game.hud.banner(Story.PRINCE.to_upper(), Color(1.0, 0.82, 0.55), "Three weeks into a hunt", 4.0)
	_goal(Camp.FIRE)
	await _wait(4.1)
	if _flat(Camp.FIRE) > 8.0: Game.hud.say(Game.player, Story.HUNT, 4.0)
	await _near(Camp.FIRE, 6.0)
	await _until(func() -> bool: return Game.player.is_on_floor() and Game.player.state == Player.S.MOVE)
	# Only watched: five seconds of it. The light comes first, the sound long after.
	_hold()
	_quiet()
	Game.hud.visible = false
	var p := Game.player
	p.face = atan2(Camp.CROWN.x - p.global_position.x, Camp.CROWN.z - p.global_position.z)
	var to := (Camp.CROWN - p.global_position).normalized()
	var side := to.cross(Vector3.UP).normalized()
	Game.camera.show_from(p.global_position - Vector3(to.x, 0, to.z).normalized() * 4.6 + side * 1.5 + Vector3.UP * 2.1, Camp.CROWN + Vector3.DOWN * 52.0, 0.9)
	await _wait(1.3)
	w.blast()
	Sfx.music("")
	await _wait(1.5)
	Sfx.play("explode", 2.0, 0.0, 0.5)
	Sfx.play("roar", -14.0, 0.0, 0.4)
	Game.camera.shake(0.8)
	Game.vibrate(120)
	await _wait(1.7)
	Game.camera.follow(0.8)
	await _release()
	Game.hud.say(p, Story.BLAST, 3.5)
	_goal(w.at(Camp.ROAD.x, Camp.ROAD.z))
	await _near(Camp.ROAD, 7.0)
	_go("prince")


# --- 5. the prince ---------------------------------------------------------------------------------------
const STAND := Vector3(0, 0, 9.5)             ## where the resistance holds the street

func _build_prince() -> void:
	var w := Homeland.new()
	main.stage(w)
	w.build(2, "fallen", true)
	_place(w.spawn, Vector3(0, 0, 100))
	_groups = [[119.0, [Vector3(-1.5, 0, 101), Vector3(2.5, 0, 98)]], [84.0, [Vector3(-2, 0, 60), Vector3(2, 0, 58), Vector3(0, 0, 54)]],
		[42.0, [Vector3(-3, 0, 21), Vector3(3, 0, 20), Vector3(0, 0, 17)]], [-19.0, [Vector3(-4, 0, -38), Vector3(4, 0, -40), Vector3(0, 0, -43)]]]
	# The others pay the living no heed: they come down the side streets and go in at the castle door
	for k: float in [-1.0, 1.0]:
		for i in 7 if Game.setting("quality") > 0 else 4:
			var m := ActorModel.new()
			m.setup("Skeleton_Minion")
			m.equip("Skeleton_Blade")
			m.scale = Vector3.ONE * 0.92
			m.loop("Walking_D_Skeletons", 1.1)
			m.anim.advance(i * 0.37)
			w.add_child(m)
			for g: GeometryInstance3D in m.find_children("*", "GeometryInstance3D", true, false):
				g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				g.visibility_range_end = 75.0
			_march.append({"m": m, "k": k, "s": i * 21.0 + (9.0 if k > 0.0 else 0.0)})
	_step_march(0.0)


## The way the creatures take through the town (for the east side; the west is its mirror image).
const LANE: Array[Vector2] = [Vector2(36, 63), Vector2(36, 34), Vector2(35.5, 10), Vector2(31, -14), Vector2(22, -36), Vector2(8, -50), Vector2(0.9, -56), Vector2(0.9, -61)]

func _step_march(dt: float) -> void:
	for i in range(_march.size() - 1, -1, -1):
		var e: Dictionary = _march[i]
		e.s += dt * 1.9
		var s: float = e.s
		var k := 0
		while k < LANE.size() - 1 and s > LANE[k].distance_to(LANE[k + 1]):
			s -= LANE[k].distance_to(LANE[k + 1])
			k += 1
		if k >= LANE.size() - 1:
			e.s = 0.0
			continue
		var p := LANE[k].lerp(LANE[k + 1], s / LANE[k].distance_to(LANE[k + 1]))
		var d := LANE[k + 1] - LANE[k]
		var m: ActorModel = e.m
		m.position = Vector3(p.x * e.k, 0, p.y)
		m.rotation.y = lerp_angle(m.rotation.y, atan2(d.x * e.k, d.y), minf(1.0, dt * 4.0) if dt > 0.0 else 1.0)
		if _flat(m.position) < 6.0 and not busy:         # one that is stood in front of does take notice
			_mob(m.position)
			m.queue_free()
			_march.remove_at(i)


func _mob(p: Vector3) -> Foe:
	var f := Foe.create("minion", 1)
	main.world.add_child(f)
	f.global_position = p + Vector3.UP * 0.05
	f.reset_physics_interpolation()
	f.max_hp *= 0.55
	f.hp = f.max_hp
	return f


func _play_prince() -> void:
	var w: Homeland = main.world
	# Only watched, four seconds: home comes into view, and the camera climbs the tower to the smoke at its top
	for i in 3: await get_tree().physics_frame
	_hold()
	Game.hud.visible = false
	var eye := Game.player.global_position + Vector3(-1.9, 1.5, 6.4)
	Game.camera.show_from(eye, Vector3(0, 22, -58), 0.0)
	await _wait(1.3)
	Game.camera.show_from(eye + Vector3(0, 0.2, -0.4), Vector3(0, 232, -142), 2.2)
	await _wait(2.6)
	Game.camera.follow(1.1)
	await _release()
	Game.hud.banner("THE ROAD HOME", Color(1.0, 0.82, 0.55), "A day's journey, without rest", 4.0)
	_goal(Homeland.GATE)
	for x: float in [-2.6, 1.9]: _diggers.append(_person("townsman" if x < 0.0 else "farmer", Homeland.RUBBLE + Vector3(x, 0, 5.0), Homeland.RUBBLE + Vector3(x * 0.6, 0, 0)))
	_diggers[0].equip("")
	var captain := _person("captain", STAND + Vector3(-1.2, 0, 0.4), STAND + Vector3(0, 0, 20), "Idle_Combat")
	var hunter := _person("hunter", STAND + Vector3(1.7, 0, -0.5), STAND + Vector3(0, 0, 20), "Idle_Combat")
	_person("townsman", STAND + Vector3(3.6, 0, -1.6), STAND + Vector3(0, 0, 20), "2H_Melee_Idle")
	await _wait(4.1)
	Game.hud.say(Game.player, Story.HOMEWARD[0], 4.0)
	await _until(func() -> bool: return Game.player.global_position.z < 96.0)
	Game.hud.say(Game.player, Story.HOMEWARD[1], 4.0)
	await _until(func() -> bool: return Game.player.global_position.z < Homeland.GATE.z + 2.0)      # at the marker, not past it
	_goal(STAND)
	await _until(func() -> bool: return Game.player.global_position.z < 46.0)
	Game.hud.say(Game.player, Story.HEADING, 4.5)
	var spoken := [false]
	await _until(func() -> bool: return _groups.size() < 2 and Game.foes.is_empty())
	w.add_interactable(STAND + Vector3(0, 0, 1.6), "Talk", func() -> void: spoken[0] = true, 4.2)
	Game.hud.say(captain, "Over here!", 3.0)
	_goal(STAND)
	await _until(func() -> bool: return spoken[0])
	w.interactables.clear()
	captain.loop("Idle")
	hunter.loop("Idle")
	await _converse(Story.RESISTANCE, {Story.CAPTAIN: captain, "A hunter": hunter}, STAND + Vector3(4.6, 2.5, 6.6), STAND + Vector3(-0.3, 1.2, 0.8))
	await _resume()
	captain.loop("Idle_Combat")
	hunter.loop("Idle_Combat")
	var door := Homeland.DOOR + Vector3(0, 0, 4.4)
	_goal(door)
	var called := [false]
	var inside := [false]
	w.add_interactable(door, "Enter the castle", func() -> void: inside[0] = true, 4.0)
	await _until(func() -> bool:
		if not called[0] and _flat(Homeland.RUBBLE) < 36.0 and Game.foes.is_empty():
			called[0] = true
			Game.hud.say(_diggers[1], Story.DIGGING, 5.0)
		return inside[0])
	_hold()
	_quiet()
	main._stroll(Homeland.DOOR + Vector3(0, 0, -1.5), 3.0)
	await _wait(1.0)
	main.end_story()


func _tick_prince(dt: float) -> void:
	for i in range(_groups.size() - 1, -1, -1):
		if Game.player.global_position.z < _groups[i][0] and (i == 0 or _groups[i][0] > -19.0 or not busy):
			for p: Vector3 in _groups[i][1]: _mob(p)
			_groups.remove_at(i)
	for i in _diggers.size():              # they pull at the stones, each in their own time
		if not _diggers[i].anim.current_animation in ["Interact", "PickUp"]: _diggers[i].play(["Interact", "PickUp"][(i + randi()) % 2], 0.9)
	_step_march(dt)
	Sfx.music("music_battle" if Game.foes.any(func(f: Foe) -> bool: return _flat(f.global_position) < 26.0) else "")


# --- all the time --------------------------------------------------------------------------------------------
func _process(dt: float) -> void:
	if main.story != self: return      # put away, and gone by the next frame
	var p := Game.player
	if Game.hud.bare:                  # he has no skills, no flasks and no ember form yet
		p.gauge = 0.0
		p.flasks = 0
		p.style = 0.0
	match chapter:
		"mountain": _tick_mountain()
		"prince": if main.world is Homeland and main.world.fallen: _tick_prince(dt)
		"cave":
			if is_instance_valid(_alpha) and _alpha.alive:
				var hurt := 1.0 - _alpha.hp / _alpha.max_hp
				_strengthen(0.5 + 0.5 * hurt)
				if int(hurt * BITES) > _bites:
					_bites = int(hurt * BITES)
					_kindle(growth)
			if main.world is Cave:
				main.world.glow = move_toward(main.world.glow, growth, dt * 0.5)
				_light.light_energy = growth * 2.4
				_light.global_position = p.get_global_transform_interpolated().origin + Vector3(0, 1.3, 0)
	if _hovers and is_instance_valid(ember):
		var t := Time.get_ticks_msec() * 0.001
		ember.global_position = ember.global_position.lerp(p.get_global_transform_interpolated().origin + HOVER + Vector3(sin(t * 1.3) * 0.2, sin(t * 2.1) * 0.14, 0), 1.0 - exp(-7.0 * dt))
		if randf() < dt * 12.0: _sparks(ember.global_position)

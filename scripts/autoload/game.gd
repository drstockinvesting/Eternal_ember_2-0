extends Node
## Global state: profile (saved), derived stats, currency, time effects, and handles to the live world.

signal profile_changed
signal toast(text: String, color: Color)
signal loot_toast(item: Dictionary)

const SAVE_VERSION := 1
const BAG_SIZE := 48
const ATTRS := {
	"str": ["Strength", "+2.2% damage"],
	"dex": ["Dexterity", "+0.4% crit, +0.35% attack speed"],
	"vit": ["Vitality", "+8 health"],
	"end": ["Endurance", "+4 stamina, +2 armor"],
	"flm": ["Flame", "+2.2% skill and fire damage"],
}
const SETTINGS := {"sens": 1.0, "music": 0.6, "fx": 0.9, "quality": 1, "shake": 1.0, "invert": false, "autocam": true, "vibrate": true, "autosalvage": -1, "fps": false, "ui": 0.0}

var profile := {}
var stats := {}
var player: Player
var camera: CameraRig
var fx: Fx
var hud: Hud
var main: Node
var foes: Array[Foe] = []           ## live enemies (kept flat for cheap queries)
var rng := RandomNumberGenerator.new()
var foe_time := 1.0                 ## enemy-only time scale ("Ember Time" after a perfect dodge)
var _slow_t := 0.0
var _stop_t := 0.0
var save_path := "user://ember_save.json"   ## tests point this at a file of their own
var save_enabled := true
var _own := {}                      ## the hero's profile, while the story has lent the player somebody else's
var _kept := {}                     ## the hero's profile, while the opening is played over again by a fresh one
var metrics := {}                   ## counters for the balance sim



func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	rng.randomize()
	profile = new_profile()
	load_game()
	recompute()
	apply_settings.call_deferred()      # Controls autoload is ready by then


## What the prince has on until he finds armour in the tower.
const HUNTING_CLOTHES := {"cls": "leather", "model": "Rogue_Hooded", "name": "Hunting Leathers", "look": "prince", "gear": "hunting"}
## All he sets out with: some armour, some damage and nothing else, a little less of either than the plainest thing in the tower.
const HUNTING_ARMOR := 8.0
const HUNTING_WEAPONS := {"weapon1": {"cls": "sword", "model": "sword_1handed", "name": "Hunting Sword", "damage": 10.0}, "weapon2": {"cls": "twin", "model": "dagger", "name": "Hunting Knives", "damage": 7.0}}
const OLD_NAMES := {"Worn Longsword": "Hunting Sword", "Chipped Daggers": "Hunting Knives", "Hunting Leathers": "Hunting Leathers"}       # in saves from before it was called hunting gear


# --- profile ---------------------------------------------------------------
func new_profile() -> Dictionary:
	var p := {"v": SAVE_VERSION, "seed": randi(), "level": 1, "embers": 0, "shards": 5, "points": 1, "attrs": {"str": 0, "dex": 0, "vit": 0, "end": 0, "flm": 0},
		"skills": {"wave": 1, "hook": 1}, "skill_xp": {}, "slots": ["wave", "hook"], "equip": {}, "bag": [], "active": "weapon1", "max_floor": 1, "clears": {},
		"lost": {}, "kills": 0, "deaths": 0, "best_combo": 0, "best_floor": 0, "ended": false, "refuges": {}, "tutorial": 0, "story": "", "settings": SETTINGS.duplicate()}
	var r := RandomNumberGenerator.new()
	r.seed = p.seed
	for s: String in HUNTING_WEAPONS:
		var h: Dictionary = HUNTING_WEAPONS[s]
		var w := Loot.generate(r, 1, Loot.COMMON, "weapon")
		w.merge({"cls": h.cls, "model": h.model, "name": h.name, "base": {"damage": h.damage}, "gear": "hunting"}, true)
		p.equip[s] = w
	var ch := Loot.generate(r, 1, Loot.COMMON, "chest")
	ch.merge(HUNTING_CLOTHES, true)
	ch.base = {"armor": HUNTING_ARMOR}
	p.equip["chest"] = ch
	return p


## The profile that is saved, whoever is being played.
func own() -> Dictionary: return profile if _own.is_empty() else _own


## Lets the player be somebody else for a while. Settings stay the player's own.
func lend(p: Dictionary) -> void:
	if _own.is_empty(): _own = profile
	p.settings = _own.settings
	profile = p
	recompute()


func give_back() -> void:
	if _own.is_empty(): return
	profile = _own
	_own = {}
	recompute()


## Puts the hero away and takes a fresh one, for playing the opening again. Until `take_up`, a save still holds the hero.
func set_aside() -> void:
	if replaying(): return
	give_back()
	_kept = profile
	profile = new_profile()
	profile.settings = _kept.settings        # what is changed here stays changed
	recompute()


func take_up() -> void:
	if not replaying(): return
	profile = _kept
	_kept = {}
	recompute()


func replaying() -> bool: return not _kept.is_empty()


func has_save() -> bool:
	return FileAccess.file_exists(save_path)


func save_game() -> void:
	if not save_enabled:
		return
	# Write-then-rename so a crash or a killed mobile app can't truncate the save.
	var f := FileAccess.open(save_path + ".tmp", FileAccess.WRITE)
	if f == null:
		push_warning("Save failed: %s" % error_string(FileAccess.get_open_error()))
		return
	f.store_string(JSON.stringify(_kept if replaying() else own()))
	f.close()
	DirAccess.rename_absolute(save_path + ".tmp", save_path)


func load_game() -> void:
	if not has_save():
		return
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(save_path))
	if not d is Dictionary or int(d.get("v", 0)) != SAVE_VERSION:
		DirAccess.copy_absolute(save_path, save_path + ".bad")
		push_warning("Save unreadable; backed up and started fresh")
		return
	profile = sanitize(d)


## JSON turns every number into a float; restore ints and fill keys added by newer builds.
func sanitize(d: Dictionary) -> Dictionary:
	var out := new_profile()
	out.merge(d, true)
	if not d.has("story"): out.story = Story.DONE if int(out.kills) > 0 or int(out.max_floor) > 1 or int(out.tutorial) > 0 else ""       # saves from before there was one
	for k in ["v", "seed", "level", "embers", "shards", "points", "max_floor", "kills", "deaths", "best_combo", "best_floor", "tutorial"]:
		out[k] = int(out[k])
	for k: String in out.attrs: out.attrs[k] = int(out.attrs[k])
	for k: String in out.skills: out.skills[k] = int(out.skills[k])
	for k: String in out.clears: out.clears[k] = int(out.clears[k])
	var items: Array = out.bag + out.equip.values()
	for it: Dictionary in items:
		for k in ["rarity", "ilvl", "plus"]: it[k] = int(it[k])
		if it.name == "Dented Cuirass": it.merge(HUNTING_CLOTHES, true)       # what a new hero wore before the story had him out hunting
		if OLD_NAMES.has(it.name) and it.affixes.is_empty():
			it.name = OLD_NAMES[it.name]
			it.gear = "hunting"
			it.base.erase("hp")
	var s := SETTINGS.duplicate()
	s.merge(out.settings, true)
	for k in ["quality", "autosalvage"]: s[k] = int(s[k])
	out.settings = s
	if not out.lost.is_empty():
		for k in ["floor", "room", "amount"]: out.lost[k] = int(out.lost[k])
	return out


func reset_profile() -> void:
	var s: Dictionary = profile.settings
	profile = new_profile()
	profile.settings = s
	recompute()
	save_game()


func setting(k: String) -> Variant:
	return profile.settings.get(k, SETTINGS.get(k))


func apply_settings() -> void:
	Sfx.set_volumes(setting("music"), setting("fx"))
	var q: int = setting("quality")
	var vp := get_viewport()
	vp.msaa_3d = [Viewport.MSAA_DISABLED, Viewport.MSAA_2X, Viewport.MSAA_4X][q]
	var phone := OS.has_feature("mobile") or OS.has_feature("web_android") or OS.has_feature("web_ios")
	var web := phone and OS.has_feature("web")       # browsers render at the full pixel density of the screen
	vp.scaling_3d_scale = [0.45 if web else 0.7, 0.6 if web else 0.85 if phone else 1.0, 0.85 if web else 1.0][q]
	var ui: float = setting("ui")
	get_window().content_scale_factor = ui if ui > 0.0 else (1.25 if Controls.touch else 1.0)
	Engine.max_fps = 60 if OS.has_feature("mobile") else 0


# --- stats -----------------------------------------------------------------
func active_weapon() -> Dictionary:
	return profile.equip.get(profile.active, {})


func weapon_class() -> String:
	var w := active_weapon()
	return w.cls if not w.is_empty() else "sword"


func set_count(id: String) -> int:
	var n := 0
	for s: String in profile.equip:
		if s in Loot.SET_SLOTS and profile.equip[s].set == id:
			n += 1
	return n


## Does the hero wear enough of this set for its bonus of `pieces`?
func set_active(id: String, pieces := 4) -> bool:
	return set_count(id) >= pieces


## The set the hero wears most of and the slots it still lacks, or {}. Drops lean toward it (Loot.generate).
func worn_set() -> Dictionary:
	var top := 1
	var ids := []
	for id: String in Loot.SETS:
		var n := set_count(id)
		if n > top: ids.clear()
		if n >= top:
			ids.append(id)
			top = n
	if ids.is_empty(): return {}
	var best: String = ids[rng.randi() % ids.size()]
	return {"set": best, "missing": Loot.SET_SLOTS.filter(func(s: String) -> bool: return not profile.equip.has(s) or profile.equip[s].set != best)}


func has_power(id: String) -> bool:
	for s: String in profile.equip:
		if s.begins_with("weapon") and s != profile.active:
			continue
		if profile.equip[s].power == id:
			return true
	return false


func recompute() -> void:
	stats = compute(profile)
	profile_changed.emit()


func compute(p: Dictionary) -> Dictionary:
	var sum := {}
	for k: String in Loot.STATS: sum[k] = 0.0
	for s: String in p.equip:
		if s.begins_with("weapon") and s != p.active:
			continue
		var st := Loot.item_stats(p.equip[s])
		for k: String in st: sum[k] += st[k]
	for id: String in Loot.SETS:
		var n := 0
		for s in Loot.SET_SLOTS:
			if p.equip.has(s) and p.equip[s].set == id: n += 1
		if n >= 2:
			for k: String in Loot.SETS[id].two: sum[k] += Loot.SETS[id].two[k]
	for id: String in Skills.PASSIVE:
		var rank: int = p.skills.get(id, 0)
		for k: String in Skills.PASSIVE[id].stat: sum[k] += Skills.PASSIVE[id].stat[k] * rank
	var a: Dictionary = p.attrs
	var out := {}
	out.hp = (100.0 + 4.0 * (p.level - 1) + 8.0 * a.vit + sum.hp) * (1.0 + sum.hp_pct)
	out.stamina = 100.0 + 4.0 * a.end + sum.stamina
	out.armor = (6.0 + 2.0 * a.end + sum.armor) * (1.0 + sum.armor_pct)
	out.damage = maxf(sum.damage, 5.0) * (1.0 + 0.022 * a.str + sum.dmg_pct)
	out.crit = minf(0.05 + 0.004 * a.dex + sum.crit, 0.75)
	out.crit_dmg = 0.6 + sum.crit_dmg
	out.haste = minf(sum.haste + 0.0035 * a.dex, 0.6)
	out.fire = sum.fire + 0.022 * a.flm
	out.skill_dmg = sum.skill_dmg + 0.022 * a.flm
	out.cdr = minf(sum.cdr, 0.5)
	out.lifesteal = minf(sum.lifesteal, 0.12)
	out.move = minf(sum.move, 0.35)
	out.gauge = sum.gauge
	out.magic_find = sum.magic_find
	return out


## Damage taken multiplier from armour, relative to enemy level so armour must keep pace.
func armor_mult(level: int) -> float:
	return 1.0 - clampf(stats.armor / (stats.armor + 80.0 * Foes.armor_scale(level)), 0.0, 0.8)


# --- progression -----------------------------------------------------------
func level_cost() -> int:
	return int(70 * pow(1.18, profile.level - 1))


func level_up(attr: String) -> bool:
	if profile.embers < level_cost():
		return false
	profile.embers -= level_cost()
	profile.level += 1
	profile.points += 1
	profile.attrs[attr] += 1
	recompute()
	save_game()
	return true


## Learning takes a point; every rank after that has to be earned with train().
func learn_skill(id: String) -> bool:
	if profile.points < 1 or profile.skills.get(id, 0) > 0:
		return false
	profile.points -= 1
	profile.skills[id] = 1
	recompute()
	save_game()
	return true


## Experience for a skill that was put to use. Those not learned yet, or mastered, gain none.
func train(id: String, xp: float) -> void:
	var rank: int = profile.skills.get(id, 0)
	if rank < 1 or rank >= Skills.MAX_RANK: return
	xp += profile.skill_xp.get(id, 0.0)
	var was := rank
	while rank < Skills.MAX_RANK and xp >= Skills.need(rank):
		xp -= Skills.need(rank)
		rank += 1
	profile.skill_xp[id] = xp if rank < Skills.MAX_RANK else 0.0
	if rank == was: return
	profile.skills[id] = rank
	recompute()
	toast.emit("%s reaches rank %d" % [Skills.ACTIVE.get(id, Skills.PASSIVE.get(id)).name, rank], Color(1.0, 0.75, 0.35))
	Sfx.play("levelup", -8.0, 0.0, 1.2)


func gain_embers(n: int) -> void:
	profile.embers += n
	profile_changed.emit()


## Adds to the bag; returns false when full. Applies auto-salvage if enabled.
func give_item(it: Dictionary) -> bool:
	if it.rarity <= setting("autosalvage") and it.rarity <= Loot.RARE:
		profile.shards += Loot.salvage_value(it)
		toast.emit("Salvaged %s" % it.name, Loot.COLORS[it.rarity])
		return true
	if profile.bag.size() >= BAG_SIZE:
		return false
	profile.bag.append(it)
	loot_toast.emit(it)
	profile_changed.emit()
	return true


func equip_item(it: Dictionary, slot := "") -> void:
	if slot == "":
		slot = it.slot if it.slot != "weapon" else _best_weapon_slot(it)
	var i := bag_index(it)
	if i < 0:
		return
	profile.bag.remove_at(i)
	if profile.equip.has(slot):
		profile.bag.insert(mini(i, profile.bag.size()), profile.equip[slot])
	profile.equip[slot] = it
	recompute()
	save_game()


func _best_weapon_slot(it: Dictionary) -> String:
	for s in ["weapon1", "weapon2"]:
		if profile.equip.has(s) and profile.equip[s].cls == it.cls:
			return s
	return "weapon2" if profile.active == "weapon1" else "weapon1"


func bag_index(it: Dictionary) -> int:
	for i in profile.bag.size():
		if profile.bag[i].uid == it.uid:
			return i
	return -1


func salvage(it: Dictionary) -> int:
	var i := bag_index(it)
	if i < 0 or it.fav:
		return 0
	profile.bag.remove_at(i)
	var v := Loot.salvage_value(it)
	profile.shards += v
	profile_changed.emit()
	return v


func can_pay(c: Dictionary) -> bool:
	return profile.embers >= c.embers and profile.shards >= c.shards


func upgrade(it: Dictionary) -> bool:
	var c := Loot.upgrade_cost(it)
	if it.plus >= Loot.MAX_PLUS or not can_pay(c):
		return false
	profile.embers -= c.embers
	profile.shards -= c.shards
	it.plus += 1
	recompute()
	save_game()
	return true


## Rerolls the weakest-rolled affix into another stat from the slot's pool.
func reroll(it: Dictionary, index: int) -> bool:
	var c := Loot.reroll_cost(it)
	if index >= it.affixes.size() or not can_pay(c):
		return false
	profile.embers -= c.embers
	profile.shards -= c.shards
	var used: Array = it.affixes.map(func(a: Array) -> String: return a[0])
	var pool: Array = Loot.POOLS[it.slot].filter(func(s: String) -> bool: return not s in used or s == used[index])
	var s: String = pool[rng.randi() % pool.size()]
	it.affixes[index] = [s, Loot._roll(s, it.ilvl, rng, Loot.RARITY_MULT[it.rarity])]
	recompute()
	save_game()
	return true


func floor_seed(level: int) -> int:
	return hash([profile.seed, level, profile.clears.get(str(level), 0)])


func count(k: String, v := 1.0) -> void:
	metrics[k] = metrics.get(k, 0.0) + v


# --- time ------------------------------------------------------------------
func hitstop(seconds: float) -> void:
	_stop_t = maxf(_stop_t, seconds)
	Engine.time_scale = 0.04


func slow_foes(seconds: float) -> void:
	_slow_t = seconds
	foe_time = 0.22


func _process(dt: float) -> void:
	var real := dt / Engine.time_scale
	if _stop_t > 0.0:
		_stop_t -= real
		if _stop_t <= 0.0: Engine.time_scale = 1.0
	if foe_time < 1.0:
		_slow_t -= real
		if _slow_t <= 0.0: foe_time = minf(1.0, foe_time + 5.0 * real)


func vibrate(ms: int) -> void:
	if setting("vibrate") and OS.has_feature("mobile"):
		Input.vibrate_handheld(ms)


func _notification(what: int) -> void:
	if what in [NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_WM_CLOSE_REQUEST] and not profile.is_empty():
		save_game()

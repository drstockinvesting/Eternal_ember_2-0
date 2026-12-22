extends Node
## Persistent run/player state plus global time effects (hitstop, slow-mo).

const SAVE_PATH := "user://eternal_ember_save.json"
const SAVE_VERSION := 1

var progression := Progression.new()
var inventory := Inventory.new()
var generator := ItemGenerator.new()
var style := StyleMeter.new()
var best_wave := 0
var current_wave := 0
## Ember shards dropped on death (souls-like remnant). Reclaim or lose them.
var remnant_shards := 0
var remnant_position := Vector3.ZERO
var save_enabled := true

var _time_effects: Array[Dictionary] = []


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if OS.get_cmdline_user_args().has("--test"):
		save_enabled = false
	if not (save_enabled and load_game()):
		new_game()
	_bind_progression()


func _bind_progression() -> void:
	if not progression.leveled_up.is_connected(_on_level_up):
		progression.leveled_up.connect(_on_level_up)


func _on_level_up(lvl: int) -> void:
	Events.level_up.emit(lvl)


func new_game() -> void:
	progression = Progression.new()
	inventory = Inventory.new()
	style = StyleMeter.new()
	best_wave = 0
	remnant_shards = 0
	var starter := generator.generate(1, 0.0, Rarity.Tier.COMMON, Item.Slot.WEAPON)
	starter.name = "Rusted Longsword"
	inventory.add(starter)
	inventory.equip(starter)
	_bind_progression()


## Full derived stat block for the player right now.
func player_stats() -> Dictionary:
	return Stats.compute(progression.attributes, inventory.gear_totals(), inventory.set_bonuses(), progression.level)


# ---------------------------------------------------------------- time

func hitstop(duration: float = 0.06) -> void:
	_add_time_effect(0.05, duration)


func slowmo(scale: float, duration: float) -> void:
	_add_time_effect(scale, duration)


func _add_time_effect(scale: float, duration: float) -> void:
	_time_effects.append({"scale": scale, "until": Time.get_ticks_msec() + int(duration * 1000.0)})


func _process(_delta: float) -> void:
	var now := Time.get_ticks_msec()
	var scale := 1.0
	var keep: Array[Dictionary] = []
	for e in _time_effects:
		if e.until > now:
			keep.append(e)
			scale = minf(scale, e.scale)
	_time_effects = keep
	if get_tree().paused:
		scale = 1.0
	Engine.time_scale = scale


# ---------------------------------------------------------------- save

func save_game() -> void:
	if not save_enabled:
		return
	var data := {
		"version": SAVE_VERSION,
		"progression": progression.to_dict(),
		"inventory": inventory.to_dict(),
		"best_wave": best_wave,
	}
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(data))


func load_game() -> bool:
	if not FileAccess.file_exists(SAVE_PATH):
		return false
	var f := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if f == null:
		return false
	var data = JSON.parse_string(f.get_as_text())
	if typeof(data) != TYPE_DICTIONARY or int(data.get("version", 0)) != SAVE_VERSION:
		return false
	progression = Progression.from_dict(data.get("progression", {}))
	inventory = Inventory.from_dict(data.get("inventory", {}))
	best_wave = int(data.get("best_wave", 0))
	style = StyleMeter.new()
	_bind_progression()
	return true


func delete_save() -> void:
	if FileAccess.file_exists(SAVE_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE_PATH))

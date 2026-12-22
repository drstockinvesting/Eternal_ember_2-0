class_name LootPickup
extends Node3D
## Dropped item or Ember Shards. Walk over it to pick it up (Diablo style).
## A remnant is the shard pile you drop on death (souls-like): reclaim it or lose it.

const PICKUP_RADIUS := 1.5
const MAGNET_RADIUS := 3.5
const PICKUP_DELAY := 0.5

var item: Item = null
var shards := 0
var remnant := false
var _age := 0.0
var _mesh: Node3D
var _full_warned := 0.0


func _ready() -> void:
	add_to_group("loot")
	var color := Color(1.0, 0.55, 0.1)
	if item:
		color = item.color()
		_mesh = Visuals.box(Vector3(0.35, 0.35, 0.35), Visuals.mat(color, color, 1.2 + 0.4 * item.rarity))
		if item.rarity >= Rarity.Tier.RARE:
			var beam := Visuals.cylinder(0.06 + 0.02 * item.rarity, 6.0, Visuals.unshaded(color, 0.35))
			beam.position = Vector3(0, 3.0, 0)
			add_child(beam)
		var l := Visuals.label(item.display_name(), color, 36)
		l.position = Vector3(0, 0.9, 0)
		add_child(l)
	else:
		_mesh = Visuals.sphere(0.18 if not remnant else 0.4, Visuals.mat(color, color, 2.5 if not remnant else 4.0), 6)
		if remnant:
			var l := Visuals.label("Remnant: %d shards" % shards, color, 40)
			l.position = Vector3(0, 1.2, 0)
			add_child(l)
			var light := OmniLight3D.new()
			light.light_color = color
			light.omni_range = 4.0
			add_child(light)
	_mesh.position = Vector3(0, 0.4, 0)
	add_child(_mesh)


func _physics_process(delta: float) -> void:
	_age += delta
	_full_warned -= delta
	_mesh.rotation.y += delta * 2.5
	_mesh.position.y = 0.4 + sin(_age * 3.0) * 0.08
	if _age < PICKUP_DELAY:
		return
	var p := get_tree().get_first_node_in_group("player") as Node3D
	if p == null or not p.is_alive():
		return
	var d := p.global_position.distance_to(global_position)
	if d < MAGNET_RADIUS and not remnant and (item == null or not GameState.inventory.is_full()):
		global_position = global_position.move_toward(Vector3(p.global_position.x, global_position.y, p.global_position.z), delta * 8.0)
	if d < PICKUP_RADIUS:
		collect()


func collect() -> void:
	if item:
		if GameState.inventory.add(item):
			Events.loot_picked.emit(item)
			queue_free()
		elif _full_warned <= 0.0:
			_full_warned = 3.0
			Events.toast("Bag full. Salvage items in the inventory.", Color(1, 0.5, 0.4))
		return
	GameState.inventory.add_shards(shards)
	if remnant:
		GameState.remnant_shards = 0
		Events.toast("Remnant reclaimed: %d shards" % shards, Color(1, 0.7, 0.2))
	Events.shards_picked.emit(shards)
	queue_free()

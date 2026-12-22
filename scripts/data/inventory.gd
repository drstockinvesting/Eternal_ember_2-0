class_name Inventory
extends RefCounted
## Bag + equipped slots + upgrade currency (Ember Shards).

signal changed

const CAPACITY := 40

var items: Array[Item] = []
var equipped: Dictionary = {}  # Item.Slot -> Item
var ember_shards := 0


func is_full() -> bool:
	return items.size() >= CAPACITY


func add(item: Item) -> bool:
	if item == null or is_full():
		return false
	items.append(item)
	changed.emit()
	return true


func remove(item: Item) -> void:
	items.erase(item)
	changed.emit()


func is_equipped(item: Item) -> bool:
	return equipped.get(item.slot) == item


## Equips an item from the bag. The previous item in that slot goes back to the bag.
## Returns the item that was replaced (or null).
func equip(item: Item) -> Item:
	if item == null or not items.has(item):
		return null
	var previous: Item = equipped.get(item.slot)
	items.erase(item)
	equipped[item.slot] = item
	if previous != null:
		items.append(previous)
	changed.emit()
	return previous


func unequip(slot: int) -> bool:
	var it: Item = equipped.get(slot)
	if it == null or is_full():
		return false
	equipped.erase(slot)
	items.append(it)
	changed.emit()
	return true


func salvage(item: Item) -> int:
	if not items.has(item):
		return 0
	var value := item.salvage_value()
	items.erase(item)
	ember_shards += value
	changed.emit()
	return value


## Salvages every bag item at or below the given rarity (never set items).
func salvage_up_to(max_rarity: int) -> int:
	var total := 0
	for it in items.duplicate():
		if it.rarity <= max_rarity and it.rarity != Rarity.Tier.SET:
			total += it.salvage_value()
			items.erase(it)
	ember_shards += total
	if total > 0:
		changed.emit()
	return total


func upgrade(item: Item) -> bool:
	if item == null or not item.can_upgrade():
		return false
	var cost := item.upgrade_cost()
	if ember_shards < cost:
		return false
	ember_shards -= cost
	item.upgrade_level += 1
	changed.emit()
	return true


func add_shards(n: int) -> void:
	ember_shards += maxi(0, n)
	changed.emit()


func gear_totals() -> Dictionary:
	var out := {}
	for s in equipped:
		var it: Item = equipped[s]
		if it != null:
			out = Stats.merge(out, it.total_stats())
	return out


func set_bonuses() -> Dictionary:
	return ItemSets.active_bonuses(equipped)


func to_dict() -> Dictionary:
	var bag: Array = []
	for it in items:
		bag.append(it.to_dict())
	var eq := {}
	for s in equipped:
		eq[str(s)] = equipped[s].to_dict()
	return {"items": bag, "equipped": eq, "ember_shards": ember_shards}


static func from_dict(d: Dictionary) -> Inventory:
	var inv := Inventory.new()
	for x in d.get("items", []):
		inv.items.append(Item.from_dict(x))
	var eq: Dictionary = d.get("equipped", {})
	for k in eq:
		var it := Item.from_dict(eq[k])
		inv.equipped[it.slot] = it
	inv.ember_shards = int(d.get("ember_shards", 0))
	return inv

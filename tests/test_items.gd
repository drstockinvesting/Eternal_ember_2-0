extends TestCase


func test_rarity_roll_distribution() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 42
	var counts := [0, 0, 0, 0, 0, 0]
	for i in 10000:
		counts[Rarity.roll(rng)] += 1
	check(counts[0] > counts[1] and counts[1] > counts[2] and counts[2] > counts[3] and counts[3] > counts[4], "rarer tiers drop less often: %s" % str(counts))
	check(counts[4] > 0 and counts[5] > 0, "legendary and set can drop: %s" % str(counts))


func test_magic_find_shifts_rarity() -> void:
	var a := RandomNumberGenerator.new()
	a.seed = 7
	var b := RandomNumberGenerator.new()
	b.seed = 7
	var high_plain := 0
	var high_mf := 0
	for i in 5000:
		if Rarity.roll(a, 0.0) >= Rarity.Tier.RARE:
			high_plain += 1
		if Rarity.roll(b, 1.0) >= Rarity.Tier.RARE:
			high_mf += 1
	check(high_mf > high_plain * 1.5, "magic find raises rare+ rate (%d vs %d)" % [high_mf, high_plain])


func test_min_rarity_floor() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	for i in 500:
		check(Rarity.roll(rng, 0.0, Rarity.Tier.EPIC) >= Rarity.Tier.EPIC, "min tier respected")


func test_generated_items_scale_with_rarity_and_level() -> void:
	var g := ItemGenerator.new(1)
	var common := g.generate(10, 0.0, Rarity.Tier.COMMON, Item.Slot.WEAPON)
	var legendary := g.generate(10, 0.0, Rarity.Tier.LEGENDARY, Item.Slot.WEAPON)
	var low := g.generate(1, 0.0, Rarity.Tier.COMMON, Item.Slot.WEAPON)
	check(legendary.total_stats()["damage"] > common.total_stats()["damage"], "legendary weapon hits harder")
	check(common.total_stats()["damage"] > low.total_stats()["damage"], "higher item level hits harder")
	eq(common.affixes.size(), 0, "common has no affixes")
	eq(legendary.affixes.size(), 4, "legendary has 4 affixes")


func test_set_item_generation() -> void:
	var g := ItemGenerator.new(9)
	for i in 50:
		var it := g.generate_set_item(5)
		eq(it.rarity, Rarity.Tier.SET, "set rarity")
		check(ItemSets.SETS.has(it.set_id), "valid set id")
		check((ItemSets.SETS[it.set_id]["pieces"] as Array).has(it.slot), "slot belongs to set")


func test_set_bonuses_stack_by_threshold() -> void:
	var g := ItemGenerator.new(5)
	var eq_map := {}
	eq_map[Item.Slot.HELM] = g.generate_set_item(5, "ashen_vanguard", Item.Slot.HELM)
	var one := ItemSets.active_bonuses(eq_map)
	check(one.is_empty(), "1 piece gives nothing")
	eq_map[Item.Slot.CHEST] = g.generate_set_item(5, "ashen_vanguard", Item.Slot.CHEST)
	var two := ItemSets.active_bonuses(eq_map)
	near(float(two.get("max_hp", 0.0)), 80.0, 0.01, "2pc hp bonus")
	check(not two.has("damage_pct"), "4pc not active at 2")
	eq_map[Item.Slot.GLOVES] = g.generate_set_item(5, "ashen_vanguard", Item.Slot.GLOVES)
	eq_map[Item.Slot.BOOTS] = g.generate_set_item(5, "ashen_vanguard", Item.Slot.BOOTS)
	var four := ItemSets.active_bonuses(eq_map)
	near(float(four.get("damage_pct", 0.0)), 0.3, 0.001, "4pc damage bonus")
	near(float(four.get("max_hp", 0.0)), 80.0, 0.01, "2pc still active at 4")


func test_inventory_equip_swap_salvage_upgrade() -> void:
	var g := ItemGenerator.new(11)
	var inv := Inventory.new()
	var a := g.generate(5, 0.0, Rarity.Tier.RARE, Item.Slot.WEAPON)
	var b := g.generate(5, 0.0, Rarity.Tier.EPIC, Item.Slot.WEAPON)
	inv.add(a)
	inv.add(b)
	inv.equip(a)
	check(inv.is_equipped(a) and not inv.items.has(a), "a equipped and out of bag")
	var prev := inv.equip(b)
	check(prev == a and inv.items.has(a) and inv.is_equipped(b), "swap returns old to bag")
	var value := inv.salvage(a)
	check(value > 0 and inv.ember_shards == value and not inv.items.has(a), "salvage gives shards")
	inv.ember_shards = 1000
	var before := float(b.total_stats()["damage"])
	check(inv.upgrade(b), "upgrade succeeds")
	check(float(b.total_stats()["damage"]) > before, "upgrade raises stats")
	b.upgrade_level = b.max_upgrade()
	check(not inv.upgrade(b), "cannot pass max upgrade")


func test_inventory_capacity() -> void:
	var g := ItemGenerator.new(2)
	var inv := Inventory.new()
	for i in Inventory.CAPACITY:
		inv.add(g.generate(1))
	check(inv.is_full(), "full at capacity")
	check(not inv.add(g.generate(1)), "add fails when full")


func test_save_roundtrip() -> void:
	var g := ItemGenerator.new(4)
	var inv := Inventory.new()
	var it := g.generate_set_item(7, "stormdancer", Item.Slot.RING)
	it.upgrade_level = 3
	inv.add(it)
	inv.equip(it)
	inv.add(g.generate(3))
	inv.ember_shards = 55
	var json := JSON.stringify(inv.to_dict())
	var back := Inventory.from_dict(JSON.parse_string(json))
	eq(back.items.size(), 1, "bag size restored")
	eq(back.ember_shards, 55, "shards restored")
	var r: Item = back.equipped.get(Item.Slot.RING)
	check(r != null and r.set_id == "stormdancer" and r.upgrade_level == 3, "equipped set item restored")
	near(r.power_score(), it.power_score(), 0.01, "stats survive JSON")

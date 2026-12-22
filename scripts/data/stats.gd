class_name Stats
extends RefCounted
## Turns attributes + gear + set bonuses into the stat block combat uses.

const BASE_HP := 100.0
const BASE_STAMINA := 100.0
const BASE_DAMAGE := 6.0
const BASE_MOVE_SPEED := 6.5


static func merge(a: Dictionary, b: Dictionary) -> Dictionary:
	var out := a.duplicate()
	for k in b:
		out[k] = float(out.get(k, 0.0)) + float(b[k])
	return out


static func compute(attributes: Dictionary, gear: Dictionary, set_bonus: Dictionary, level: int) -> Dictionary:
	var g := merge(gear, set_bonus)
	var strength := float(attributes.get("strength", 0)) + float(g.get("strength", 0.0))
	var dexterity := float(attributes.get("dexterity", 0)) + float(g.get("dexterity", 0.0))
	var vitality := float(attributes.get("vitality", 0)) + float(g.get("vitality", 0.0))
	var armor := float(g.get("armor", 0.0))
	var s := {}
	s["strength"] = strength
	s["dexterity"] = dexterity
	s["vitality"] = vitality
	s["max_hp"] = BASE_HP + vitality * 10.0 + float(level) * 5.0 + float(g.get("max_hp", 0.0))
	s["max_stamina"] = BASE_STAMINA + dexterity * 2.0 + float(g.get("max_stamina", 0.0))
	s["stamina_regen"] = 35.0 + dexterity * 0.5
	s["damage"] = BASE_DAMAGE + float(g.get("damage", 0.0))
	s["damage_mult"] = 1.0 + strength * 0.02 + float(g.get("damage_pct", 0.0))
	s["armor"] = armor
	s["damage_reduction"] = minf(0.75, armor / (armor + 50.0 + float(level) * 10.0))
	s["crit_chance"] = minf(0.75, 0.05 + dexterity * 0.003 + float(g.get("crit_chance", 0.0)))
	s["crit_mult"] = 1.5 + float(g.get("crit_mult", 0.0))
	s["attack_speed"] = clampf(1.0 + float(g.get("attack_speed", 0.0)), 0.5, 1.6)
	s["move_speed"] = BASE_MOVE_SPEED * (1.0 + minf(0.5, float(g.get("move_speed", 0.0))))
	s["life_on_hit"] = float(g.get("life_on_hit", 0.0))
	s["magic_find"] = float(g.get("magic_find", 0.0))
	return s

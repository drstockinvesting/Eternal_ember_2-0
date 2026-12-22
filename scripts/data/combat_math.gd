class_name CombatMath
extends RefCounted
## Stateless combat helpers, unit tested in tests/test_combat.gd.


## Returns {"amount": float, "crit": bool}.
static func roll_hit(stats: Dictionary, attack_mult: float, rng: RandomNumberGenerator, force_crit: bool = false) -> Dictionary:
	var base := float(stats.get("damage", 1.0)) * float(stats.get("damage_mult", 1.0)) * attack_mult
	var crit := force_crit or rng.randf() < float(stats.get("crit_chance", 0.0))
	if crit:
		base *= float(stats.get("crit_mult", 1.5))
	# Small spread so numbers feel alive.
	base *= rng.randf_range(0.92, 1.08)
	return {"amount": maxf(1.0, base), "crit": crit}


static func mitigate(amount: float, damage_reduction: float) -> float:
	return maxf(1.0, amount * (1.0 - clampf(damage_reduction, 0.0, 0.9)))


## Flat (XZ plane) check: is target within range and inside the arc in front of origin?
static func in_arc(origin: Vector3, forward: Vector3, target: Vector3, reach: float, arc_degrees: float) -> bool:
	var to := target - origin
	to.y = 0.0
	if to.length() > reach:
		return false
	if arc_degrees >= 360.0 or to.length() < 0.3:
		return true
	var f := Vector3(forward.x, 0.0, forward.z).normalized()
	if f == Vector3.ZERO:
		return true
	var angle := rad_to_deg(f.angle_to(to.normalized()))
	return angle <= arc_degrees * 0.5


## Enemy stat scaling by wave number (1-based).
static func wave_hp_mult(wave: int) -> float:
	return 1.0 + 0.15 * float(maxi(0, wave - 1))


static func wave_damage_mult(wave: int) -> float:
	return 1.0 + 0.08 * float(maxi(0, wave - 1))

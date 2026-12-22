class_name StyleMeter
extends RefCounted
## Devil May Cry style ranking. Variety raises it, repetition and getting hit
## drop it. Higher rank multiplies XP from kills.

const RANKS := ["D", "C", "B", "A", "S", "SS", "SSS"]
const RANK_TITLES := ["Dull", "Cruel", "Brutal", "Ardent", "Savage", "Sublime", "Smokin' Ember"]
const THRESHOLDS := [0.0, 60.0, 150.0, 280.0, 450.0, 650.0, 900.0]
const MAX_POINTS := 1100.0
const REPEAT_PENALTY := 0.35
const MEMORY := 3

var points := 0.0
var recent_moves: Array[String] = []


func register_hit(move_id: String, base_points: float) -> float:
	var gain := base_points
	if recent_moves.has(move_id):
		gain *= REPEAT_PENALTY
	recent_moves.append(move_id)
	while recent_moves.size() > MEMORY:
		recent_moves.pop_front()
	points = minf(MAX_POINTS, points + gain)
	return gain


func register_event(bonus: float) -> void:
	points = minf(MAX_POINTS, points + bonus)


func take_damage() -> void:
	points *= 0.4
	recent_moves.clear()


func tick(delta: float) -> void:
	var decay := 8.0 + 6.0 * float(rank())
	points = maxf(0.0, points - decay * delta)


func rank() -> int:
	var r := 0
	for i in THRESHOLDS.size():
		if points >= THRESHOLDS[i]:
			r = i
	return r


func rank_name() -> String:
	return RANKS[rank()]


func rank_title() -> String:
	return RANK_TITLES[rank()]


## 0..1 progress toward the next rank.
func rank_progress() -> float:
	var r := rank()
	if r >= THRESHOLDS.size() - 1:
		return 1.0
	return (points - THRESHOLDS[r]) / (THRESHOLDS[r + 1] - THRESHOLDS[r])


func xp_multiplier() -> float:
	return 1.0 + 0.15 * float(rank())

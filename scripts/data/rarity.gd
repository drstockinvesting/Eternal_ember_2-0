class_name Rarity
extends RefCounted
## Item rarity tiers. SET is its own tier: fixed set membership, rolled rarely.

enum Tier { COMMON, UNCOMMON, RARE, EPIC, LEGENDARY, SET }

const NAMES := ["Common", "Uncommon", "Rare", "Epic", "Legendary", "Set"]
const COLORS := [
	Color(0.82, 0.82, 0.82),
	Color(0.35, 0.9, 0.35),
	Color(0.3, 0.55, 1.0),
	Color(0.72, 0.35, 1.0),
	Color(1.0, 0.6, 0.1),
	Color(0.2, 1.0, 0.75),
]
## Multiplier on an item's base stats.
const STAT_MULT := [1.0, 1.15, 1.35, 1.6, 2.0, 1.8]
## Number of random affixes rolled.
const AFFIX_COUNT := [0, 1, 2, 3, 4, 2]
## Base drop weights before magic find.
const BASE_WEIGHTS := [600.0, 250.0, 100.0, 35.0, 10.0, 5.0]
## Highest upgrade level (+N) per tier.
const MAX_UPGRADE := [3, 4, 6, 8, 10, 10]


static func name_of(tier: int) -> String:
	return NAMES[clampi(tier, 0, NAMES.size() - 1)]


static func color_of(tier: int) -> Color:
	return COLORS[clampi(tier, 0, COLORS.size() - 1)]


## Weighted roll. magic_find (0.0 = none, 1.0 = +100%) boosts higher tiers,
## min_tier floors the result (used for elites and bosses).
static func roll(rng: RandomNumberGenerator, magic_find: float = 0.0, min_tier: int = Tier.COMMON) -> int:
	var weights: Array[float] = []
	var total := 0.0
	for t in BASE_WEIGHTS.size():
		var w: float = BASE_WEIGHTS[t] * (1.0 + magic_find * float(t))
		if t < min_tier:
			w = 0.0
		weights.append(w)
		total += w
	var r := rng.randf() * total
	for t in weights.size():
		r -= weights[t]
		if r <= 0.0:
			return t
	return weights.size() - 1

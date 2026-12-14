class_name PerkDeck
extends RefCounted
## Draws perk offers (GDD §12): distinct perks, none already active,
## weighted by rarity. Uses only the run's PERKS random stream.

const RARITY_WEIGHTS := {
	GameEnums.Rarity.COMMON: 60.0,
	GameEnums.Rarity.UNCOMMON: 25.0,
	GameEnums.Rarity.RARE: 12.0,
	GameEnums.Rarity.LEGENDARY: 3.0,
}


static func draw(perks: Array[PerkDefinition], active: Array[StringName], count: int, rng: RandomNumberGenerator) -> Array[PerkDefinition]:
	var pool: Array[PerkDefinition] = []
	for p in perks:
		if p != null and not active.has(p.id):
			pool.append(p)
	pool.sort_custom(func(a: PerkDefinition, b: PerkDefinition) -> bool: return a.id < b.id)
	var out: Array[PerkDefinition] = []
	while out.size() < count and not pool.is_empty():
		var total := 0.0
		for p in pool:
			total += float(RARITY_WEIGHTS[p.rarity])
		var roll := rng.randf() * total
		var pick := pool.size() - 1
		for i in pool.size():
			roll -= float(RARITY_WEIGHTS[pool[i].rarity])
			if roll < 0.0:
				pick = i
				break
		out.append(pool[pick])
		pool.remove_at(pick)
	return out

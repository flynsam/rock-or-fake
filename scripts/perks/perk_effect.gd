class_name PerkEffect
extends Resource
## One numeric effect of a perk (GDD §12). Stored as ints in .tres files:
## only append new kinds at the end.

enum Kind {
	REAL_SALE_MULTIPLIER, ## x sale price of a real specimen certified ROCK
	LUCKY_DOUBLE_CHANCE, ## chance a real sale pays double
	SCRAP_MULTIPLIER, ## x scrap value of a fake rejected as FAKE
	PENALTY_MULTIPLIER, ## x refund + fine for certifying a fake
	DAMAGE_CHANCE_MULTIPLIER, ## x damage chance of destructive tools
	DESTRUCTIVE_WEAR_MULTIPLIER, ## x durability a destructive use costs (0 = no wear; D16)
	FREE_CLUE_EVERY, ## every Nth specimen comes with one free clue
	KNOWN_LOOK_NOISE_CUT, ## readings steadier on looks already classified this run
	AUCTION_PRICE_MULTIPLIER, ## x auction lot prices
	ALLOWANCE_BONUS, ## extra allowance at the start of each market
	ALLOWANCE_PRICE_MULTIPLIER, ## x price of buying extra allowance (D17)
	DAMAGE_SEVERITY_MULTIPLIER, ## x how much condition a destructive hit removes (Phase 12)
}

@export var kind: Kind = Kind.REAL_SALE_MULTIPLIER
@export var amount: float = 1.0


static func kind_name(k: Kind) -> String:
	return Kind.keys()[k]


func validate(label: String) -> PackedStringArray:
	var errors := PackedStringArray()
	var l := "%s effect %s" % [label, kind_name(kind)]
	match kind:
		Kind.LUCKY_DOUBLE_CHANCE, Kind.KNOWN_LOOK_NOISE_CUT:
			if amount <= 0.0 or amount > 1.0:
				errors.append("%s: amount must be in (0, 1]" % l)
		Kind.FREE_CLUE_EVERY, Kind.ALLOWANCE_BONUS:
			if amount < 1.0 or not is_equal_approx(amount, roundf(amount)):
				errors.append("%s: amount must be a whole number >= 1" % l)
		_:
			if amount < 0.0:
				errors.append("%s: multiplier must be >= 0" % l)
	return errors

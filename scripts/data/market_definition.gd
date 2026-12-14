class_name MarketDefinition
extends Resource
## One market (stage) of a run. Used from Phase 2 (generation) and Phase 7 (loop).

@export var id: StringName
@export var display_name: String
@export_multiline var intro_text: String
@export var unlocked_by_default: bool = false
@export_group("Resources")
## Cash granted when a RUN starts in this market (D3: cash carries over between markets).
@export var starting_cash: int = 100
@export var allowance: int = 20
@export var profit_target: int = 300
@export var free_sample_limit: int = 10
@export var free_sample_allowance_cost: int = 1
@export var auction_allowance_cost: int = 2
## Buying 1 extra allowance with cash ("paying for more time at the stall").
## The n-th purchase in one market costs base + step x (n - 1).
@export var allowance_price_base: int = 5
@export var allowance_price_step: int = 3
@export_group("Specimen pools")
@export var free_pool: Array[WeightedEntry] = []
@export var auction_pool: Array[WeightedEntry] = []
@export var auction_lot_count: int = 3
@export var auction_price_min_factor: float = 0.6
@export var auction_price_max_factor: float = 1.1
@export_group("Outcomes")
## Penalty for certifying a fake = rate * its rolled claimed value (U4: 100%, refund + fine).
@export var false_certify_penalty_rate: float = 1.0
@export var reputation_correct: int = 1
@export var reputation_false_certify: int = -3
@export var reputation_false_reject: int = -1


func validate() -> PackedStringArray:
	var errors := PackedStringArray()
	var label := "market '%s'" % id
	if id == &"":
		errors.append("%s: id is empty" % label)
	if allowance <= 0 or profit_target <= 0:
		errors.append("%s: allowance and profit_target must be > 0" % label)
	if allowance_price_base <= 0 or allowance_price_step < 0:
		errors.append("%s: allowance price must be > 0 and its step >= 0" % label)
	if starting_cash < 0 or free_sample_limit < 0:
		errors.append("%s: starting_cash and free_sample_limit must be >= 0" % label)
	if free_pool.is_empty():
		errors.append("%s: free_pool is empty" % label)
	if auction_pool.is_empty():
		errors.append("%s: auction_pool is empty" % label)
	if auction_price_min_factor <= 0.0 or auction_price_max_factor < auction_price_min_factor:
		errors.append("%s: invalid auction price factors" % label)
	if false_certify_penalty_rate < 0.0:
		errors.append("%s: penalty rate < 0" % label)
	for pool: Array[WeightedEntry] in [free_pool, auction_pool]:
		for entry in pool:
			if entry == null or entry.specimen == null:
				errors.append("%s: pool entry without specimen" % label)
			elif entry.weight <= 0.0:
				errors.append("%s: pool entry '%s' has weight <= 0" % [label, entry.specimen.id])
	return errors

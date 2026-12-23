class_name CustomerOrder
extends RefCounted
## The customer order of one market stage. Player-safe: it names a public look,
## never a material, and is rolled without peeking at upcoming specimens.

var customer_id: StringName
var customer_name: String
var request: String
var thanks: String
var appearance_id: StringName
var appearance_name: String
var min_condition: float
var bonus: int
var filled: bool = false


## Rolls the customer and the look they want. Null when nobody can show up.
static func roll(customers: Array[CustomerDefinition], stage_number: int, market: MarketDefinition,
		rng: RandomNumberGenerator) -> CustomerOrder:
	var pool: Array[CustomerDefinition] = []
	for c in customers:
		if c != null and c.min_stage <= stage_number:
			pool.append(c)
	var looks: Array[AppearanceDefinition] = []
	for e in market.free_pool:
		if e.specimen.appearance != null and not looks.has(e.specimen.appearance):
			looks.append(e.specimen.appearance)
	if pool.is_empty() or looks.is_empty():
		return null
	var who := pool[rng.randi_range(0, pool.size() - 1)]
	var look := looks[rng.randi_range(0, looks.size() - 1)]
	var o := CustomerOrder.new()
	o.customer_id = who.id
	o.customer_name = who.display_name
	o.request = who.request.replace("{look}", look.public_name.to_lower())
	o.thanks = who.thanks
	o.appearance_id = look.id
	o.appearance_name = look.public_name
	o.min_condition = who.min_condition
	o.bonus = who.bonus
	return o


## Would this specimen do, if it turns out to be real?
func matches(look_id: StringName, condition: float) -> bool:
	return not filled and look_id == appearance_id and condition >= min_condition - 0.0001

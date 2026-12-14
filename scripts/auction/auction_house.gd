class_name AuctionHouse
extends RefCounted
## The auction board of one market stage (GDD §8.2, MVP: simple price, hidden
## specimen). Lots come from the market's auction pool through the run's
## SpecimenGenerator (AUCTION stream). A bought lot is replaced by a new one.
##
## Price = claimed (rolled) value x a random factor in the market's
## [auction_price_min_factor, auction_price_max_factor]. Real specimens and
## the fakes posing as them are priced by the same rule, so the price alone
## never tells them apart. Some lots are bargains, some are not (§8.2).

var lots: Array[AuctionLot] = []

var _market: MarketDefinition
var _generator: SpecimenGenerator
var _rng: RandomNumberGenerator
var _notes: SellerNotes
var _next_id: int = 1
## Haggler perk: x every lot price (1.0 = no perk).
var _price_multiplier: float = 1.0


func _init(market: MarketDefinition, generator: SpecimenGenerator, rng: RandomNumberGenerator, notes: SellerNotes,
		price_multiplier: float = 1.0) -> void:
	_market = market
	_price_multiplier = price_multiplier
	_generator = generator
	_rng = rng
	_notes = notes
	for i in market.auction_lot_count:
		_add_lot()


func get_lot(lot_id: String) -> AuctionLot:
	for lot in lots:
		if lot.lot_id == lot_id:
			return lot
	return null


## Removes a lot (bought) and lists a fresh one in its place.
func take(lot_id: String) -> AuctionLot:
	var lot := get_lot(lot_id)
	if lot == null:
		return null
	var index := lots.find(lot)
	lots.remove_at(index)
	var fresh := _make_lot()
	if fresh != null:
		lots.insert(index, fresh)
	return lot


func cheapest_price() -> int:
	var best := -1
	for lot in lots:
		if best < 0 or lot.price < best:
			best = lot.price
	return best


func _add_lot() -> void:
	var lot := _make_lot()
	if lot != null:
		lots.append(lot)


func _make_lot() -> AuctionLot:
	var inst := _generator.generate_auction_lot(_market)
	if inst == null:
		return null
	var lot := AuctionLot.new()
	lot.lot_id = "L%d" % _next_id
	_next_id += 1
	lot.instance = inst
	var factor := _rng.randf_range(_market.auction_price_min_factor, _market.auction_price_max_factor)
	lot.price = maxi(1, roundi(inst.hidden_rolled_value() * factor * _price_multiplier))
	lot.claimed_name = ContentRegistry.claimed_name(inst.appearance().id, _market.auction_pool)
	if _notes != null and not _notes.notes.is_empty():
		lot.seller_note = _notes.notes[_rng.randi_range(0, _notes.notes.size() - 1)].replace("{claim}", lot.claimed_name)
	return lot

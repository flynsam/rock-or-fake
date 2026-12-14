class_name AuctionLotView
extends RefCounted
## Player-safe auction lot: preview, claim, seller note, price. No identity,
## material, definition or exact value.

var lot_id: String
var appearance_id: StringName
var visual_variant: String
var public_name: String
var claimed_name: String
var seller_note: String
var price: int
var allowance_cost: int
var can_buy: bool
var blocked_reason: String


static func build(lot: AuctionLot, allowance_cost_value: int, check: ActionResult) -> AuctionLotView:
	var v := AuctionLotView.new()
	var look := lot.instance.appearance()
	v.lot_id = lot.lot_id
	v.appearance_id = look.id
	v.visual_variant = lot.instance.appearance_variant()
	v.public_name = look.public_name
	v.claimed_name = lot.claimed_name
	v.seller_note = lot.seller_note
	v.price = lot.price
	v.allowance_cost = allowance_cost_value
	v.can_buy = check.ok
	v.blocked_reason = "" if check.ok else check.message
	return v

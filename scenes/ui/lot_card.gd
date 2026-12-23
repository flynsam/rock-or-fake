class_name LotCard
extends PanelContainer
## One auction lot, pinned to the cork board: picture, claim, note, price.

signal buy_pressed(lot_id: String)

var lot_id: String
var _buy: Button


static func create(v: AuctionLotView) -> LotCard:
	var card := LotCard.new()
	card.name = "Lot_%s" % v.lot_id
	card.lot_id = v.lot_id
	card.add_theme_stylebox_override("panel", UiTheme.sheet(UiTheme.PAPER, 10, 6))
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	card.add_child(box)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	box.add_child(row)
	var art := SpecimenArt.new()
	art.still = true
	art.show_turntable = false
	art.custom_minimum_size = Vector2(92, 88)
	art.appearance_id = v.appearance_id
	art.visual_variant = v.visual_variant
	row.add_child(art)
	var words := VBoxContainer.new()
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.add_theme_constant_override("separation", 0)
	row.add_child(words)
	UiTheme.label(words, "\"%s\"" % v.claimed_name, 19, UiTheme.INK, true, true)
	var note := UiTheme.label(words, v.seller_note, 14, UiTheme.INK_SOFT, false, true)
	note.add_theme_constant_override("line_spacing", -2)
	card._buy = UiTheme.button(box, "", func() -> void: card.buy_pressed.emit(card.lot_id), UiTheme.SUN, 38)
	card._buy.name = "Buy"
	card._buy.add_theme_font_size_override("font_size", 17)
	card.update_from(v)
	return card


func update_from(v: AuctionLotView) -> void:
	_buy.text = "Buy for $%d (%d allowance)" % [v.price, v.allowance_cost]
	_buy.disabled = not v.can_buy
	_buy.tooltip_text = v.blocked_reason

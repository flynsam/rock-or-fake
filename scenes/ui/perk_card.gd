class_name PerkCard
extends Button
## One perk on offer after a cleared market.

const RARITY_COLOURS := {"Common": Color("e4dff0"), "Uncommon": Color("a9ecc4"), "Rare": Color("bda8ff"), "Legendary": Color("ffd35c")}


static func create(v: PerkView) -> PerkCard:
	var b := PerkCard.new()
	b.name = "Perk_%s" % v.perk_id
	b.custom_minimum_size = Vector2(276, 214)
	UiTheme.paint(b, RARITY_COLOURS.get(v.rarity, UiTheme.PAPER))
	var box := VBoxContainer.new()
	box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 14)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(box)
	UiTheme.label(box, v.display_name, 23, UiTheme.INK, true, true)
	UiTheme.label(box, "%s · %s" % [v.rarity, v.playstyle], 15, UiTheme.INK_SOFT)
	UiTheme.label(box, v.description, 18, UiTheme.INK, false, true)
	if not v.downside.is_empty() and not v.description.contains("costs 2x"):
		UiTheme.label(box, v.downside, 16, UiTheme.BAD, true, true)
	for l: Control in box.get_children():
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return b

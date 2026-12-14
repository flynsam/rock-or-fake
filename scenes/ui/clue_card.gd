class_name ClueCard
extends PanelContainer
## One player-facing clue (GDD §16.2 / §16.4 "clue cards appearing").


static func create(tool_name: String, text: String) -> ClueCard:
	var card := ClueCard.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.96, 0.92, 0.78)
	style.set_corner_radius_all(8)
	style.set_content_margin_all(10)
	card.add_theme_stylebox_override("panel", style)
	var box := VBoxContainer.new()
	card.add_child(box)
	var head := Label.new()
	head.text = tool_name
	head.add_theme_color_override("font_color", Color(0.35, 0.25, 0.15))
	head.add_theme_font_size_override("font_size", 16)
	box.add_child(head)
	var body := Label.new()
	body.text = text
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.add_theme_color_override("font_color", Color(0.1, 0.1, 0.1))
	box.add_child(body)
	return card

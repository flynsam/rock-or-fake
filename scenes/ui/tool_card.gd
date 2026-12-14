class_name ToolCard
extends Button
## A tool in the examination panel (GDD §16.2): name, uses left, allowance,
## damage risk and what it examines. Pressing it SELECTS the tool; the test
## runs only after confirming in the details panel.

var tool_id: StringName
var _icon: ToolIcon


static func create(view: ToolView) -> ToolCard:
	var card := ToolCard.new()
	card.tool_id = view.tool_id
	card.toggle_mode = true
	card.alignment = HORIZONTAL_ALIGNMENT_LEFT
	card.custom_minimum_size = Vector2(0, 72)
	for state: String in ["normal", "hover", "pressed", "disabled", "hover_pressed"]:
		var colour := UiTheme.WOOD
		match state:
			"hover":
				colour = UiTheme.WOOD_HOVER
			"pressed", "hover_pressed":
				colour = UiTheme.WOOD_PRESSED
			"disabled":
				colour = Color(UiTheme.WOOD, 0.4)
		var box := UiTheme._box(colour, 10, 10, UiTheme.GOLD if state.begins_with("pressed") or state == "hover_pressed" else Color(0, 0, 0, 0))
		box.content_margin_left = 72
		card.add_theme_stylebox_override(state, box)
	card._icon = ToolIcon.new(view.tool_id)
	card._icon.position = Vector2(12, 12)
	card._icon.size = Vector2(48, 48)
	card.add_child(card._icon)
	card.update_from(view)
	return card


func update_from(view: ToolView) -> void:
	var risk := "  ⚠ %d%% damage" % roundi(view.damage_chance * 100.0) if view.risks_damage else ""
	if not view.owned:
		text = "%s  [locked]" % view.display_name
		disabled = true
	else:
		var lvl := "  ★%d" % view.upgrade_level if view.upgrade_level > 0 else ""
		var uses := "∞ uses" if view.wear_per_use == 0 else "%d uses left" % view.uses_left
		if view.wear_per_use > 0 and view.uses_left <= 0:
			uses = "WORN OUT"
		text = "%s%s\n%s · %d allowance · %s%s" % [view.display_name, lvl, uses, view.allowance_cost,
			", ".join(view.examines), risk]
		disabled = false
	tooltip_text = view.description
	if _icon != null:
		_icon.dimmed = not view.owned or (view.wear_per_use > 0 and view.uses_left <= 0)
		_icon.queue_redraw()

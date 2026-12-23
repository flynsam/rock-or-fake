class_name ToolCard
extends Button
## A tool hanging on the pegboard (GDD §16.2): name, uses left and damage
## risk. Pressing it SELECTS the tool; the test runs only after confirming in
## the details panel (or on a second press).

var tool_id: StringName
var _icon: ToolIcon
var _name: Label
var _risk: Label
var _lock: UiIcon


static func create(view: ToolView) -> ToolCard:
	var card := ToolCard.new()
	card.tool_id = view.tool_id
	card.toggle_mode = true
	card.alignment = HORIZONTAL_ALIGNMENT_LEFT
	card.custom_minimum_size = Vector2(258, 112)
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.add_theme_font_size_override("font_size", 16)
	card.add_theme_font_override("font", ThemeDB.fallback_font)
	for state: String in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		var box := UiTheme.block(UiTheme.SUN if state.contains("pressed") else UiTheme.PAPER, state, 10, 10)
		box.content_margin_left = 88
		box.content_margin_top = 74
		box.content_margin_bottom = 4
		card.add_theme_stylebox_override(state, box)
	card._icon = ToolIcon.new(view.tool_id)
	card._icon.position = Vector2(10, 18)
	card._icon.size = Vector2(68, 68)
	card._icon.pivot_offset = Vector2(34, 34)
	card.add_child(card._icon)
	card._name = UiTheme.label(card, "", 17, UiTheme.INK, true, true)
	card._name.position = Vector2(88, 10)
	card._name.size = Vector2(164, 50)
	card._name.add_theme_constant_override("line_spacing", -4)
	card._name.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card._risk = UiTheme.label(card, "", 15, UiTheme.BAD, true)
	card._risk.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT, Control.PRESET_MODE_MINSIZE, 10)
	card._risk.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	card._risk.grow_vertical = Control.GROW_DIRECTION_BEGIN
	card._risk.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card._lock = UiIcon.create(&"lock", 34)
	card._lock.position = Vector2(44, 56)
	card.add_child(card._lock)
	card.mouse_entered.connect(card._nudge)
	card.update_from(view)
	return card


func _nudge() -> void:
	if disabled:
		return
	var tween := create_tween()
	for a: float in [-0.2, 0.14, -0.06, 0.0]:
		tween.tween_property(_icon, "rotation", a, 0.07)


func update_from(view: ToolView) -> void:
	_name.text = view.display_name + (" ★%d" % view.upgrade_level if view.upgrade_level > 0 else "")
	_risk.text = "%d%% risk" % roundi(view.damage_chance * 100.0) if view.risks_damage and view.owned else ""
	_lock.visible = not view.owned
	disabled = not view.owned
	_name.modulate.a = 1.0 if view.owned else 0.55
	if not view.owned:
		text = "Locked"
	elif view.wear_per_use == 0:
		text = "∞ uses"
	elif view.uses_left <= 0:
		text = "WORN OUT"
	else:
		text = "%d uses left" % view.uses_left
	tooltip_text = view.description + ("" if view.owned else "\nUnlock it with research in the Workshop.")
	_icon.dimmed = not view.owned or (view.wear_per_use > 0 and view.uses_left <= 0)
	_icon.queue_redraw()

class_name ClueCard
extends Control
## One clue on a paper note (GDD §16.2 / §16.4 "clue cards appearing"),
## slapped onto the table at a slight angle.

const SIZE := Vector2(318, 96)

var _note: PanelContainer


static func create(tool_name: String, text: String, tool_id: StringName = &"") -> ClueCard:
	var card := ClueCard.new()
	card.custom_minimum_size = SIZE
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card._note = UiTheme.panel(UiTheme.PAPER, 10, 5)
	card._note.size = SIZE
	card._note.custom_minimum_size = SIZE
	card._note.pivot_offset = SIZE / 2.0
	card._note.rotation = float(absi(hash(text)) % 100 - 50) * 0.0007
	card._note.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(card._note)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	card._note.add_child(row)
	var icon := ToolIcon.new(tool_id)
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(icon)
	var box := VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 0)
	row.add_child(box)
	var head := UiTheme.label(box, tool_name, 14, UiTheme.INK_SOFT)
	head.clip_text = true
	UiTheme.label(box, text, 18, UiTheme.INK, true, true).add_theme_constant_override("line_spacing", -3)
	return card


func slap(delay: float) -> void:
	var home := _note.rotation
	_note.scale = Vector2(1.5, 1.5)
	_note.modulate.a = 0.0
	_note.rotation = home + 0.18
	var tween := create_tween()
	tween.tween_interval(maxf(0.01, delay))
	tween.tween_property(_note, "modulate:a", 1.0, 0.08)
	tween.parallel().tween_property(_note, "scale", Vector2.ONE, 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.parallel().tween_property(_note, "rotation", home, 0.2)

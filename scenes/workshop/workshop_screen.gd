extends Control
## Workshop (U1, D15): spend research points on tool mastery (each tool's own
## upgrade tree) and on unlocking new tools. Opens from the main menu or in
## the middle of a market; with a `session`, purchases go through the
## RunSession so the open run uses them at once. All rules live in
## WorkshopService; this screen only displays views and forwards presses.
## Purchases are saved immediately.

signal back_requested
signal new_run_requested

var profile: PlayerProfile
## Set when opened during a run (D15).
var session: RunSession
var _service: WorkshopService
var _tools: Dictionary[StringName, ToolDefinition]
var _selected: StringName = &""
var _research_label: Label
var _unlock_box: VBoxContainer
var _tool_list: VBoxContainer
var _tool_buttons: Dictionary[StringName, Button] = {}
var _detail: VBoxContainer
var _status: Label


func _ready() -> void:
	if session != null:
		profile = session.profile
	if profile == null:
		profile = SaveManager.profile
	_tools = Content.get_registry().tools
	_service = session.workshop() if session != null else WorkshopService.new(_tools)
	_build()
	var owned := _owned_upgradeable()
	if not owned.is_empty():
		_select(owned[0])


func _owned_upgradeable() -> Array[StringName]:
	var out: Array[StringName] = []
	var ids: Array = _tools.keys()
	ids.sort_custom(func(a: StringName, b: StringName) -> bool: return _tools[a].display_name < _tools[b].display_name)
	for id: StringName in ids:
		if profile.owns_tool(String(id)) and not _tools[id].upgrades.is_empty():
			out.append(id)
	return out


func _build() -> void:
	theme = UiTheme.build(20)
	set_anchors_preset(Control.PRESET_FULL_RECT)
	UiTheme.background(self)
	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 32)
	add_child(margin)
	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 16)
	margin.add_child(root)

	var top := HBoxContainer.new()
	root.add_child(top)
	var title := Label.new()
	title.text = "Workshop"
	title.add_theme_font_size_override("font_size", 44)
	top.add_child(title)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(spacer)
	_research_label = Label.new()
	_research_label.add_theme_font_size_override("font_size", 32)
	top.add_child(_research_label)
	var hint := Label.new()
	hint.text = "Master your tools with research points: earn them by calling specimens right, discovering materials and clearing markets. Mastery is permanent and works at once, even mid-market."
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.modulate = Color(1, 1, 1, 0.7)
	root.add_child(hint)

	var body := HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 24)
	root.add_child(body)
	_tool_list = VBoxContainer.new()
	_tool_list.custom_minimum_size = Vector2(320, 0)
	_tool_list.add_theme_constant_override("separation", 10)
	body.add_child(_tool_list)
	_unlock_box = VBoxContainer.new()
	_unlock_box.add_theme_constant_override("separation", 10)
	_rebuild_tool_list()
	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	body.add_child(scroll)
	_detail = VBoxContainer.new()
	_detail.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_detail.add_theme_constant_override("separation", 14)
	scroll.add_child(_detail)

	_status = Label.new()
	root.add_child(_status)
	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 16)
	root.add_child(actions)
	var pairs: Array = [["Back to market", back_requested]] if session != null else [["Back to menu", back_requested], ["Start a new run", new_run_requested]]
	for pair: Array in pairs:
		var b := Button.new()
		b.text = pair[0]
		b.custom_minimum_size = Vector2(260, 56)
		var sig: Signal = pair[1]
		b.pressed.connect(func() -> void: sig.emit())
		actions.add_child(b)
	_refresh()


func _rebuild_tool_list() -> void:
	for child in _tool_list.get_children():
		_tool_list.remove_child(child)
		if child != _unlock_box:
			child.queue_free()
	_tool_buttons.clear()
	for id in _owned_upgradeable():
		var b := Button.new()
		b.name = "Tool_%s" % id
		b.toggle_mode = true
		b.custom_minimum_size = Vector2(0, 64)
		b.pressed.connect(_select.bind(id))
		_tool_list.add_child(b)
		_tool_buttons[id] = b
	_tool_list.add_child(_unlock_box)


func _select(tool_id: StringName) -> void:
	_selected = tool_id
	_status.text = ""
	_refresh()


func buy(tool_id: StringName, attribute_id: StringName) -> ActionResult:
	var r := session.buy_upgrade(tool_id, attribute_id) if session != null else _service.buy(profile, tool_id, attribute_id)
	if r.ok:
		var attr: ToolAttribute = r.data["attribute"]
		_status.text = "%s upgraded to level %d." % [attr.display_name, r.data["level"]]
		_save()
	else:
		_status.text = r.message
	_refresh()
	return r


func unlock(tool_id: StringName) -> ActionResult:
	var r := session.unlock_tool(tool_id) if session != null else _service.unlock(profile, tool_id)
	if r.ok:
		_status.text = "Unlocked the %s. It's on your table now." % _tools[tool_id].display_name
		_save()
		_rebuild_tool_list()
		_selected = tool_id
	else:
		_status.text = r.message
	_refresh()
	return r


func _save() -> void:
	if profile == SaveManager.profile:
		SaveManager.save_profile()
		SaveManager.notify_changed()


func _refresh() -> void:
	_research_label.text = "Research %d · Savings $%d" % [profile.research_points, profile.savings]
	_refresh_unlocks()
	for id: StringName in _tool_buttons:
		var total := 0
		for a in _tools[id].upgrades:
			total += profile.tool_level(String(id), String(a.id))
		_tool_buttons[id].text = "%s  ★%d" % [_tools[id].display_name, total] if total > 0 else _tools[id].display_name
		_tool_buttons[id].set_pressed_no_signal(id == _selected)
	for child in _detail.get_children():
		_detail.remove_child(child)
		child.queue_free()
	if _selected == &"":
		var none := Label.new()
		none.text = "No upgradeable tools yet."
		_detail.add_child(none)
		return
	var head := Label.new()
	head.text = "%s: %s" % [_tools[_selected].display_name, _tools[_selected].description]
	head.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_detail.add_child(head)
	_detail.add_child(_stock_row(_selected))
	for v in _service.attribute_views(profile, _selected):
		_detail.add_child(_attribute_card(v))


func _attribute_card(v: AttributeView) -> PanelContainer:
	var panel := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = UiTheme.PANEL
	style.set_corner_radius_all(10)
	style.set_content_margin_all(16)
	panel.add_theme_stylebox_override("panel", style)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	panel.add_child(row)
	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(info)
	var title_label := Label.new()
	title_label.text = "%s   Lv %d / %d   %s" % [v.display_name, v.level, v.max_level, "■".repeat(v.level) + "□".repeat(v.max_level - v.level)]
	title_label.add_theme_font_size_override("font_size", 24)
	info.add_child(title_label)
	var lines := PackedStringArray([v.description, "Now: " + v.current_effect])
	if v.is_maxed():
		lines.append("Mastery ceiling reached: this tool can't get any better. Other tools read what it can't.")
	else:
		lines.append("Next: " + v.next_effect)
	for m in v.milestones:
		lines.append("Milestone " + m)
	var text := Label.new()
	text.text = "\n".join(lines)
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text.modulate = Color(1, 1, 1, 0.85)
	info.add_child(text)
	var b := Button.new()
	b.name = "Buy_%s" % v.attribute_id
	b.custom_minimum_size = Vector2(220, 56)
	b.text = "Mastered" if v.is_maxed() else "Lv %d: %d research" % [v.level + 1, v.next_cost]
	b.disabled = not v.can_buy
	b.tooltip_text = v.blocked_reason
	b.pressed.connect(buy.bind(v.tool_id, v.attribute_id))
	row.add_child(b)
	return panel


## D16: uses left, and (between runs) buying copies with Savings.
func _stock_row(tool_id: StringName) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	var info := Label.new()
	info.text = "Uses left: %d" % profile.uses_left(String(tool_id))
	info.add_theme_font_size_override("font_size", 22)
	row.add_child(info)
	if session != null:
		var note := Label.new()
		note.text = "(buy copies with run cash from the tool panel)"
		note.modulate = Color(1, 1, 1, 0.7)
		row.add_child(note)
		return row
	var b := Button.new()
	b.name = "BuyCopy_%s" % tool_id
	var check := _service.can_buy_copy_with_savings(profile, tool_id)
	var tool := _tools[tool_id]
	b.text = "Buy a copy with Savings: $%d" % tool.copy_price
	b.disabled = not check.ok
	b.tooltip_text = "" if check.ok else check.message
	b.pressed.connect(buy_copy.bind(tool_id))
	row.add_child(b)
	return row


func buy_copy(tool_id: StringName) -> ActionResult:
	var r := _service.buy_copy_with_savings(profile, tool_id)
	if r.ok:
		_status.text = "Bought a new %s: +%d uses." % [_tools[tool_id].display_name, int(r.data["uses"])]
		_save()
	else:
		_status.text = r.message
	_refresh()
	return r


func _refresh_unlocks() -> void:
	for child in _unlock_box.get_children():
		_unlock_box.remove_child(child)
		child.queue_free()
	var locked := _service.locked_tool_ids(profile)
	if locked.is_empty():
		return
	var head := Label.new()
	head.text = "New tools"
	head.add_theme_font_size_override("font_size", 24)
	_unlock_box.add_child(head)
	for id in locked:
		var tool := _tools[id]
		var b := Button.new()
		b.name = "Unlock_%s" % id
		b.custom_minimum_size = Vector2(0, 64)
		b.text = "Unlock %s: %d research" % [tool.display_name, tool.research_cost]
		var check := _service.can_unlock(profile, id)
		b.disabled = not check.ok
		b.tooltip_text = tool.description + ("" if check.ok else "\n" + check.message)
		b.pressed.connect(unlock.bind(id))
		_unlock_box.add_child(b)

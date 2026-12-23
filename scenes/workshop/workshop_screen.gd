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
var _sfx: Sfx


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
	var stall := StallBackdrop.new()
	stall.time_of_day = 2
	stall.table_line = 0.34
	stall.awning = 0.0
	stall.liveliness = 0.3
	add_child(stall)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var margin := UiTheme.margins(self, 32)
	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 18)
	margin.add_child(root)

	var plank := UiTheme.panel(Color("3b2d5c"), 16)
	root.add_child(plank)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 14)
	plank.add_child(top)
	UiTheme.label(top, "Workshop", 42, UiTheme.SUN, true)
	UiTheme.spacer(top)
	top.add_child(UiIcon.create(&"flask", 46))
	_research_label = UiTheme.label(top, "", 28, UiTheme.PAPER, true)

	var body := HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 24)
	root.add_child(body)
	var peg := UiTheme.panel(UiTheme.PEG, 16)
	peg.custom_minimum_size = Vector2(460, 0)
	body.add_child(peg)
	_tool_list = VBoxContainer.new()
	_tool_list.add_theme_constant_override("separation", 12)
	peg.add_child(_tool_list)
	_unlock_box = VBoxContainer.new()
	_unlock_box.add_theme_constant_override("separation", 12)
	_rebuild_tool_list()
	var bench := UiTheme.panel(UiTheme.PAPER, 26)
	bench.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_child(bench)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	bench.add_child(scroll)
	_detail = VBoxContainer.new()
	_detail.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_detail.add_theme_constant_override("separation", 18)
	scroll.add_child(_detail)

	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 16)
	root.add_child(actions)
	var pairs: Array = [["Back to market", back_requested]] if session != null else [["Back to menu", back_requested], ["Open the stall", new_run_requested]]
	for pair: Array in pairs:
		var sig: Signal = pair[1]
		UiTheme.button(actions, pair[0], func() -> void: sig.emit(), UiTheme.SUN, 58).custom_minimum_size.x = 260
	_status = UiTheme.label(actions, "", 20, UiTheme.PAPER, true)
	_status.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_sfx = Sfx.new()
	add_child(_sfx)
	_refresh()


func _rebuild_tool_list() -> void:
	for child in _tool_list.get_children():
		_tool_list.remove_child(child)
		if child != _unlock_box:
			child.queue_free()
	_tool_buttons.clear()
	for id in _owned_upgradeable():
		var b := UiTheme.button(_tool_list, "", _select.bind(id), UiTheme.PAPER, 64)
		b.name = "Tool_%s" % id
		b.toggle_mode = true
		_with_icon(b, id)
		_tool_buttons[id] = b
	_tool_list.add_child(_unlock_box)


## A tool picture at the left edge of a button.
func _with_icon(b: Button, tool_id: StringName) -> void:
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	for state: String in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		var box := UiTheme.block(UiTheme.SUN if state.contains("pressed") else UiTheme.PAPER, state)
		box.content_margin_left = 74
		b.add_theme_stylebox_override(state, box)
	var icon := ToolIcon.new(tool_id)
	icon.position = Vector2(14, 8)
	icon.size = Vector2(48, 48)
	b.add_child(icon)


func _select(tool_id: StringName) -> void:
	_selected = tool_id
	_status.text = ""
	_refresh()


func buy(tool_id: StringName, attribute_id: StringName) -> ActionResult:
	var r := session.buy_upgrade(tool_id, attribute_id) if session != null else _service.buy(profile, tool_id, attribute_id)
	if r.ok:
		var attr: ToolAttribute = r.data["attribute"]
		_sfx.play(&"perk")
		_status.text = "%s upgraded to level %d." % [attr.display_name, r.data["level"]]
		_save()
	else:
		_status.text = r.message
	_refresh()
	return r


func unlock(tool_id: StringName) -> ActionResult:
	var r := session.unlock_tool(tool_id) if session != null else _service.unlock(profile, tool_id)
	if r.ok:
		_sfx.play(&"fanfare")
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
	_research_label.text = "Research %d     Savings $%d" % [profile.research_points, profile.savings]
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
	var hero := HBoxContainer.new()
	hero.add_theme_constant_override("separation", 24)
	_detail.add_child(hero)
	var picture := ToolIcon.new(_selected)
	picture.custom_minimum_size = Vector2(170, 170)
	hero.add_child(picture)
	var words := VBoxContainer.new()
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.alignment = BoxContainer.ALIGNMENT_CENTER
	hero.add_child(words)
	UiTheme.label(words, _tools[_selected].display_name, 36, UiTheme.INK, true, true)
	UiTheme.label(words, _tools[_selected].description, 21, UiTheme.INK_SOFT, false, true)
	words.add_child(_stock_row(_selected))
	for v in _service.attribute_views(profile, _selected):
		_detail.add_child(_attribute_card(v))
	UiTheme.label(_detail, "Research comes from right calls, new materials and cleared markets. Mastery is permanent and works at once, even mid-market.", 17, UiTheme.INK_SOFT, false, true)


func _attribute_card(v: AttributeView) -> PanelContainer:
	var panel := UiTheme.panel(Color("e9e1ff"), 20, 12)
	var info := VBoxContainer.new()
	info.add_theme_constant_override("separation", 10)
	panel.add_child(info)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 6)
	info.add_child(top)
	UiTheme.label(top, "%s   " % v.display_name, 28, UiTheme.INK, true)
	for i in v.max_level:
		var star := UiIcon.create(&"star", 38)
		star.modulate = Color.WHITE if i < v.level else Color(0.55, 0.5, 0.65, 0.35)
		top.add_child(star)
	UiTheme.label(info, v.description, 19, UiTheme.INK_SOFT, false, true)
	if v.level > 0:
		UiTheme.label(info, "Now: " + v.current_effect, 19, UiTheme.INK, false, true)
	if v.is_maxed():
		UiTheme.label(info, "Mastery ceiling reached: this tool can't get any better. Other tools read what it can't.", 19, UiTheme.INK, true, true)
	else:
		UiTheme.label(info, "Next: " + v.next_effect, 19, UiTheme.GOOD, true, true)
	for m in v.milestones:
		UiTheme.label(info, "Milestone " + m, 18, UiTheme.INK_SOFT, false, true)
	var b := UiTheme.button(info, "Mastered" if v.is_maxed() else "Level %d for %d research" % [v.level + 1, v.next_cost], buy.bind(v.tool_id, v.attribute_id), UiTheme.GREEN, 58)
	b.name = "Buy_%s" % v.attribute_id
	b.custom_minimum_size.x = 320
	b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	b.disabled = not v.can_buy
	b.tooltip_text = v.blocked_reason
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
		note.add_theme_color_override("font_color", UiTheme.INK_SOFT)
		row.add_child(note)
		return row
	var b := UiTheme.button(row, "", buy_copy.bind(tool_id), UiTheme.SUN, 46)
	b.name = "BuyCopy_%s" % tool_id
	var check := _service.can_buy_copy_with_savings(profile, tool_id)
	var tool := _tools[tool_id]
	b.text = "Buy a copy with Savings: $%d" % tool.copy_price
	b.disabled = not check.ok
	b.tooltip_text = "" if check.ok else check.message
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
	UiTheme.label(_unlock_box, "Unlock with research", 22, UiTheme.PAPER, true)
	for id in locked:
		var tool := _tools[id]
		var b := UiTheme.button(_unlock_box, "%s: %d" % [tool.display_name, tool.research_cost], unlock.bind(id), UiTheme.PAPER, 64)
		b.name = "Unlock_%s" % id
		_with_icon(b, id)
		var check := _service.can_unlock(profile, id)
		b.disabled = not check.ok
		b.tooltip_text = tool.description + ("" if check.ok else "\n" + check.message)

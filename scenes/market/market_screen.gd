extends Control
## Market screen (GDD §16.2): your stall at the flea market. Auction board and
## customer on the left, the rock in the middle, tools on the right, decisions
## at the bottom. Displays player-safe views and sends commands to a
## RunSession. It never computes identity, damage, probability or money itself
## (GDD §17.1).
##
## Rules settle at once; animations only delay what is SHOWN, never what is so.

signal play_again_requested
signal menu_requested

const WORKSHOP: PackedScene = preload("res://scenes/workshop/WorkshopScreen.tscn")
const TOOL_SOUND := {&"hammer": &"tap", &"magnifier": &"glow", &"uv_flashlight": &"glow", &"magnet": &"tug"}

var session: RunSession
var sfx: Sfx
## The Workshop opened on top of the market (D15), or null.
var workshop: Control
## Set for a Daily Dig: its day number, and whether this try is scored.
var daily_day: int = 0
var daily_scored: bool = false

var _selected_tool: StringName = &""
var _testing_tool: StringName = &""
var _damage: DamageEvent
var _tool_cards: Dictionary[StringName, ToolCard] = {}
var _auction_list: VBoxContainer
var _next_stage_button: Button
var _play_again_button: Button
var _share_button: Button

# Scenery
var _backdrop: StallBackdrop
var _stage_root: Control
var _fx: FxLayer
var _stamp: StampOverlay
var _pebble: Pebble
# Top bar
var _market_label: Label
var _cash_label: Label
var _cash_icon: UiIcon
var _profit_label: Label
var _profit_bar: ProgressBar
var _allowance_label: Label
var _samples_label: Label
var _rep_label: Label
var _research_label: Label
var _streak_box: HBoxContainer
var _streak_label: Label
var _streak_hint: Label
var _flame: UiIcon
var _chip_icons: Array[UiIcon] = []
# Left
var _order_panel: PanelContainer
var _order_title: Label
var _order_text: Label
var _order_bonus: Label
var _order_art: SpecimenArt
# Table
var _twist_panel: PanelContainer
var _twist_label: Label
var _art: SpecimenArt
var _specimen_name: Label
var _specimen_info: Label
var _clue_box: HFlowContainer
# Tools
var _tool_list: GridContainer
var _tool_detail: Label
var _use_tool_button: Button
var _buy_copy_button: Button
var _buy_allowance_button: Button
# Actions
var _sample_button: Button
var _decide_row: HBoxContainer
var _rock_button: Button
var _fake_button: Button
var _double_button: Button
var _leave_button: Button
var _close_button: Button
var _confirm_close: bool = false
## The rock stays on the table while the stamp lands on it.
var _holding: bool = false
var _status: Label
# Overlays
var _dimmer: ColorRect
var _reveal_panel: PanelContainer
var _reveal_art: SpecimenArt
var _reveal_title: Label
var _reveal_text: Label
var _reveal_cash: Label
var _reveal_notes: VBoxContainer
var _reveal_tween: Tween
var _summary_panel: PanelContainer
var _summary_title: Label
var _summary_text: Label
var _summary_strip: CallStrip
var _fade: Control
var _fade_label: Label
var _fade_note: Label
var _fade_tween: Tween
var _last_cash: int = 0
var _shown_cash: int = 0
var _perk_box: VBoxContainer
var _perk_row: HBoxContainer
var _perks_label: Label
var _hint_step: int = 0


## Call before adding to the tree, or any time to switch sessions.
func bind(new_session: RunSession) -> void:
	session = new_session
	if is_node_ready():
		_connect_session()
		_refresh_all()


func _ready() -> void:
	theme = UiTheme.build(20)
	sfx = Sfx.new()
	add_child(sfx)
	_build()
	if session != null:
		_connect_session()
		_refresh_all()
		_welcome()


func _connect_session() -> void:
	_last_cash = session.run.cash
	_shown_cash = session.run.cash
	session.cash_changed.connect(_on_cash_changed)
	session.allowance_changed.connect(func(_v: int) -> void: _refresh_top_bar())
	session.profit_changed.connect(func(_p: int, _t: int) -> void: _refresh_top_bar())
	session.specimen_acquired.connect(_on_specimen_acquired)
	session.specimen_damaged.connect(_on_specimen_damaged)
	session.examination_completed.connect(_on_examination_completed)
	session.specimen_classified.connect(_on_classified)
	session.target_reached.connect(_on_target_reached)
	session.market_ended.connect(_on_market_ended)
	session.run_ended.connect(_on_run_ended)
	session.stage_started.connect(_on_stage_started)
	session.auction_board_changed.connect(_refresh_auctions)
	session.tools_changed.connect(_refresh_all)
	session.free_clue_given.connect(_on_free_clue)
	session.perk_chosen.connect(_on_perk_chosen)


# --- Build ---------------------------------------------------------------------

func _build() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_stage_root = Control.new()
	_stage_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_stage_root)
	_backdrop = StallBackdrop.new()
	_stage_root.add_child(_backdrop)
	var margin := UiTheme.margins(_stage_root, 16)
	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 12)
	margin.add_child(root)
	_build_top_bar(root)
	var middle := HBoxContainer.new()
	middle.size_flags_vertical = Control.SIZE_EXPAND_FILL
	middle.add_theme_constant_override("separation", 18)
	root.add_child(middle)
	_build_left(middle)
	_build_table(middle)
	_build_tools(middle)
	_build_actions(root)
	_build_overlays()


func _build_top_bar(root: VBoxContainer) -> void:
	var plank := UiTheme.panel(Color("3b2d5c"), 12, 14)
	root.add_child(plank)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 26)
	plank.add_child(top)
	var where := VBoxContainer.new()
	where.custom_minimum_size = Vector2(330, 0)
	where.add_theme_constant_override("separation", -2)
	top.add_child(where)
	_market_label = UiTheme.label(where, "", 24, UiTheme.PAPER, true)
	_perks_label = UiTheme.label(where, "", 15, Color("cbbfe6"))
	_perks_label.clip_text = true
	var cash := _stat(top, &"coin")
	_cash_icon = cash.get_child(0) as UiIcon
	_cash_label = UiTheme.label(cash, "", 26, UiTheme.SUN, true)
	_cash_label.custom_minimum_size = Vector2(150, 0)
	var profit_box := VBoxContainer.new()
	profit_box.custom_minimum_size = Vector2(290, 0)
	profit_box.alignment = BoxContainer.ALIGNMENT_CENTER
	top.add_child(profit_box)
	_profit_label = UiTheme.label(profit_box, "", 19, UiTheme.PAPER, true)
	_profit_bar = ProgressBar.new()
	_profit_bar.show_percentage = false
	_profit_bar.custom_minimum_size = Vector2(0, 18)
	profit_box.add_child(_profit_bar)
	var time := _stat(top, &"hourglass")
	time.tooltip_text = "Allowance: your time at the stall. Samples and tests use 1, auction lots use 2."
	_allowance_label = UiTheme.label(time, "", 22, UiTheme.PAPER, true)
	_buy_allowance_button = UiTheme.button(time, "", _on_buy_allowance, UiTheme.SKY, 44)
	_buy_allowance_button.name = "BuyAllowance"
	_buy_allowance_button.add_theme_font_size_override("font_size", 17)
	_buy_allowance_button.tooltip_text = "Pay cash for more time at the stall. Each extra allowance in a market costs more."
	_streak_box = _stat(top, &"flame")
	_flame = _streak_box.get_child(0) as UiIcon
	var streak_words := VBoxContainer.new()
	streak_words.alignment = BoxContainer.ALIGNMENT_CENTER
	streak_words.add_theme_constant_override("separation", -3)
	_streak_box.add_child(streak_words)
	_streak_label = UiTheme.label(streak_words, "", 19, UiTheme.PAPER, true)
	_streak_hint = UiTheme.label(streak_words, "", 14, Color("cbbfe6"))
	_streak_hint.custom_minimum_size = Vector2(120, 0)
	UiTheme.spacer(top)
	var career := VBoxContainer.new()
	career.alignment = BoxContainer.ALIGNMENT_CENTER
	career.add_theme_constant_override("separation", -2)
	top.add_child(career)
	_rep_label = UiTheme.label(career, "", 15, Color("cbbfe6"))
	_research_label = UiTheme.label(career, "", 15, Color("cbbfe6"))
	var shop_button := UiTheme.button(top, "Workshop", open_workshop, UiTheme.PAPER, 52)
	shop_button.name = "WorkshopButton"
	# The Daily Dig is played with borrowed starter tools: nothing to upgrade.
	shop_button.visible = daily_day == 0
	career.visible = daily_day == 0
	shop_button.tooltip_text = "Spend research on tool mastery or new tools. Works mid-market."


func _stat(parent: Control, icon: StringName) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	parent.add_child(row)
	row.add_child(UiIcon.create(icon, 44))
	return row


func _build_left(middle: HBoxContainer) -> void:
	var left := VBoxContainer.new()
	left.custom_minimum_size = Vector2(384, 0)
	left.add_theme_constant_override("separation", 14)
	middle.add_child(left)
	_order_panel = UiTheme.panel(Color("ffd9d1"), 12, 10)
	left.add_child(_order_panel)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	_order_panel.add_child(row)
	_order_art = SpecimenArt.new()
	_order_art.still = true
	_order_art.show_turntable = false
	_order_art.custom_minimum_size = Vector2(92, 96)
	_order_art.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(_order_art)
	var words := VBoxContainer.new()
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.add_theme_constant_override("separation", 0)
	row.add_child(words)
	_order_title = UiTheme.label(words, "", 18, UiTheme.INK, true)
	_order_text = UiTheme.label(words, "", 16, UiTheme.INK, false, true)
	_order_text.add_theme_constant_override("line_spacing", -2)
	_order_bonus = UiTheme.label(words, "", 16, UiTheme.BAD, true, true)

	var cork := UiTheme.panel(UiTheme.CORK, 14, 12)
	cork.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left.add_child(cork)
	var auction := VBoxContainer.new()
	auction.add_theme_constant_override("separation", 8)
	cork.add_child(auction)
	UiTheme.label(auction, "Auction board", 22, UiTheme.INK, true)
	var auction_scroll := ScrollContainer.new()
	auction_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	auction_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	auction.add_child(auction_scroll)
	_auction_list = VBoxContainer.new()
	_auction_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_auction_list.add_theme_constant_override("separation", 14)
	auction_scroll.add_child(_auction_list)


func _build_table(middle: HBoxContainer) -> void:
	var table := VBoxContainer.new()
	table.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	table.add_theme_constant_override("separation", 6)
	middle.add_child(table)
	_twist_panel = UiTheme.panel(UiTheme.SUN, 8, 8)
	_twist_panel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	table.add_child(_twist_panel)
	_twist_label = UiTheme.label(_twist_panel, "", 17, UiTheme.INK, true, true)
	_twist_label.custom_minimum_size = Vector2(620, 0)
	_twist_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_art = SpecimenArt.new()
	_art.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_art.size_flags_stretch_ratio = 2.6
	_art.custom_minimum_size = Vector2(0, 380)
	_art.landed.connect(_on_rock_landed)
	_art.tool_landed.connect(_on_tool_landed)
	table.add_child(_art)
	var plate := UiTheme.panel(UiTheme.PAPER, 10, 10)
	plate.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	table.add_child(plate)
	var plate_box := VBoxContainer.new()
	plate_box.add_theme_constant_override("separation", -2)
	plate.add_child(plate_box)
	_specimen_name = UiTheme.label(plate_box, "", 25, UiTheme.INK, true)
	_specimen_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_specimen_info = UiTheme.label(plate_box, "", 17, UiTheme.INK_SOFT)
	_specimen_info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var clue_scroll := ScrollContainer.new()
	clue_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	clue_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	clue_scroll.custom_minimum_size = Vector2(0, 226)
	table.add_child(clue_scroll)
	_clue_box = HFlowContainer.new()
	_clue_box.alignment = FlowContainer.ALIGNMENT_CENTER
	_clue_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_clue_box.add_theme_constant_override("h_separation", 14)
	_clue_box.add_theme_constant_override("v_separation", 12)
	var clue_pad := MarginContainer.new()
	clue_pad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	clue_pad.add_theme_constant_override("margin_top", 8)
	clue_pad.add_theme_constant_override("margin_bottom", 10)
	clue_scroll.add_child(clue_pad)
	clue_pad.add_child(_clue_box)


func _build_tools(middle: HBoxContainer) -> void:
	var peg := UiTheme.panel(UiTheme.PEG, 14, 12)
	peg.custom_minimum_size = Vector2(572, 0)
	middle.add_child(peg)
	var tools := VBoxContainer.new()
	tools.add_theme_constant_override("separation", 12)
	peg.add_child(tools)
	_tool_list = GridContainer.new()
	_tool_list.columns = 2
	_tool_list.add_theme_constant_override("h_separation", 12)
	_tool_list.add_theme_constant_override("v_separation", 13)
	tools.add_child(_tool_list)
	var detail := UiTheme.panel(UiTheme.PAPER, 12, 8)
	detail.size_flags_vertical = Control.SIZE_EXPAND_FILL
	tools.add_child(detail)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	detail.add_child(scroll)
	_tool_detail = UiTheme.label(scroll, "", 17, UiTheme.INK, false, true)
	_tool_detail.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	tools.add_child(row)
	_use_tool_button = UiTheme.button(row, "Use tool", _on_use_tool, UiTheme.SUN, 60)
	_use_tool_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_use_tool_button.add_theme_font_size_override("font_size", 22)
	_use_tool_button.tooltip_text = "Shortcut: E, or press the tool again"
	_buy_copy_button = UiTheme.button(row, "Buy a copy", _on_buy_copy, UiTheme.PAPER, 60)
	_buy_copy_button.name = "BuyCopy"
	_buy_copy_button.add_theme_font_size_override("font_size", 16)


func _build_actions(root: VBoxContainer) -> void:
	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 18)
	actions.custom_minimum_size = Vector2(0, 132)
	root.add_child(actions)
	# Pebble says what used to be the status line.
	var talk := HBoxContainer.new()
	talk.custom_minimum_size = Vector2(560, 0)
	talk.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	actions.add_child(talk)
	_pebble = Pebble.new()
	talk.add_child(_pebble)
	var bubble := UiTheme.panel(UiTheme.PAPER, 14, 18)
	bubble.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bubble.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	talk.add_child(bubble)
	_status = UiTheme.label(bubble, "", 19, UiTheme.INK, false, true)
	_status.custom_minimum_size = Vector2(0, 56)
	_status.vertical_alignment = VERTICAL_ALIGNMENT_CENTER

	var middle := HBoxContainer.new()
	middle.custom_minimum_size = Vector2(720, 0)
	middle.alignment = BoxContainer.ALIGNMENT_CENTER
	actions.add_child(middle)
	_sample_button = UiTheme.button(middle, "Get free sample", _on_get_sample, UiTheme.SUN, 88)
	_sample_button.custom_minimum_size.x = 440
	_sample_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_sample_button.add_theme_font_size_override("font_size", 28)
	_sample_button.tooltip_text = "Shortcut: Space"
	_decide_row = HBoxContainer.new()
	_decide_row.add_theme_constant_override("separation", 14)
	_decide_row.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	middle.add_child(_decide_row)
	_double_button = UiTheme.button(_decide_row, "Double\nDown", _on_double_toggled, Color("c9b8ff"), 88)
	_double_button.name = "DoubleDown"
	_double_button.toggle_mode = true
	_double_button.custom_minimum_size.x = 120
	_double_button.add_theme_font_size_override("font_size", 18)
	_rock_button = UiTheme.button(_decide_row, "", func() -> void: _on_decide(GameEnums.Classification.ROCK), UiTheme.GREEN, 88)
	_fake_button = UiTheme.button(_decide_row, "REJECT\nIt's a fake", func() -> void: _on_decide(GameEnums.Classification.FAKE), Color("ff8a84"), 88)
	_rock_button.tooltip_text = "Sell it as the real thing. If it's a fake, you pay its full claimed value. Shortcut: C"
	_fake_button.tooltip_text = "Turn it in as a fake. You get scrap value, plus a reward if you tested it first. If it was real, you get nothing. Shortcut: X"
	for b: Button in [_rock_button, _fake_button]:
		b.custom_minimum_size.x = 270
		b.add_theme_font_size_override("font_size", 25)
	var exits := VBoxContainer.new()
	exits.custom_minimum_size = Vector2(560, 0)
	exits.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	exits.alignment = BoxContainer.ALIGNMENT_CENTER
	actions.add_child(exits)
	_samples_label = UiTheme.label(exits, "", 18, UiTheme.PAPER, true)
	_samples_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_leave_button = UiTheme.button(exits, "Pack up and bank it", _on_leave, UiTheme.GREEN, 60)
	_close_button = UiTheme.button(exits, "Close market", _on_close_market, UiTheme.PAPER, 48)
	for b: Button in [_leave_button, _close_button]:
		b.size_flags_horizontal = Control.SIZE_SHRINK_END


func _build_overlays() -> void:
	_stamp = StampOverlay.new()
	_dimmer = ColorRect.new()
	_dimmer.color = Color(UiTheme.INK, 0.6)
	_dimmer.set_anchors_preset(Control.PRESET_FULL_RECT)
	_dimmer.mouse_filter = Control.MOUSE_FILTER_STOP
	_dimmer.visible = false
	add_child(_dimmer)
	_reveal_panel = _overlay_panel(980)
	var rbox := HBoxContainer.new()
	rbox.add_theme_constant_override("separation", 26)
	_reveal_panel.add_child(rbox)
	_reveal_art = SpecimenArt.new()
	_reveal_art.show_turntable = false
	_reveal_art.idle_spin = 0.9
	_reveal_art.clip_contents = true
	_reveal_art.custom_minimum_size = Vector2(390, 420)
	rbox.add_child(_reveal_art)
	var words := VBoxContainer.new()
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.add_theme_constant_override("separation", 10)
	rbox.add_child(words)
	_reveal_title = UiTheme.label(words, "", 34, UiTheme.INK, true, true)
	_reveal_cash = UiTheme.label(words, "", 62, UiTheme.INK, true)
	_reveal_text = UiTheme.label(words, "", 19, UiTheme.INK, false, true)
	_reveal_notes = VBoxContainer.new()
	_reveal_notes.add_theme_constant_override("separation", 8)
	words.add_child(_reveal_notes)
	UiTheme.spacer(words)
	UiTheme.button(words, "Continue", _close_overlays, UiTheme.SUN, 60).tooltip_text = "Shortcut: Space"

	_summary_panel = _overlay_panel(940)
	var sbox := VBoxContainer.new()
	sbox.add_theme_constant_override("separation", 14)
	_summary_panel.add_child(sbox)
	_summary_title = UiTheme.label(sbox, "", 40, UiTheme.INK, true, true)
	_summary_strip = CallStrip.new()
	sbox.add_child(_summary_strip)
	_summary_text = UiTheme.label(sbox, "", 19, UiTheme.INK, false, true)
	_perk_box = VBoxContainer.new()
	_perk_box.add_theme_constant_override("separation", 8)
	sbox.add_child(_perk_box)
	UiTheme.label(_perk_box, "Pick a perk for the rest of this run", 24, UiTheme.INK, true)
	_perk_row = HBoxContainer.new()
	_perk_row.add_theme_constant_override("separation", 14)
	_perk_box.add_child(_perk_row)
	var srow := HBoxContainer.new()
	srow.add_theme_constant_override("separation", 14)
	sbox.add_child(srow)
	_next_stage_button = UiTheme.button(srow, "Next market", _on_next_stage, UiTheme.SUN, 60)
	_play_again_button = UiTheme.button(srow, "Play again", func() -> void: play_again_requested.emit(), UiTheme.SUN, 60)
	_share_button = UiTheme.button(srow, "Copy result to share", _on_share, UiTheme.SKY, 60)
	_share_button.visible = false
	UiTheme.button(srow, "Workshop", open_workshop, UiTheme.PAPER, 60).visible = daily_day == 0
	UiTheme.button(srow, "Main menu", func() -> void: menu_requested.emit(), UiTheme.PAPER, 60)

	add_child(_stamp)
	_stamp.hit.connect(_on_stamp_hit)
	_fx = FxLayer.new()
	add_child(_fx)
	_fade = Control.new()
	_fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fade.mouse_filter = Control.MOUSE_FILTER_STOP
	_fade.visible = false
	_fade.draw.connect(func() -> void: ShutterWipe.paint_cloth(_fade, _fade.size.x, _fade.size.y + 44.0))
	_fade.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.pressed:
			_lift_shutter())
	add_child(_fade)
	var middle := CenterContainer.new()
	middle.set_anchors_preset(Control.PRESET_FULL_RECT)
	middle.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade.add_child(middle)
	var card := UiTheme.panel(UiTheme.PAPER, 40, 20)
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	middle.add_child(card)
	var fbox := VBoxContainer.new()
	fbox.add_theme_constant_override("separation", 14)
	card.add_child(fbox)
	_fade_label = UiTheme.label(fbox, "", 60, UiTheme.INK, true)
	_fade_note = UiTheme.label(fbox, "", 27, UiTheme.INK)
	for l: Label in [_fade_label, _fade_note]:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER


## The market card stays up for `wait` seconds, or until a click or Space.
func _lift_shutter(wait: float = 0.0) -> void:
	if _fade_tween != null:
		_fade_tween.kill()
	_fade_tween = create_tween()
	if wait > 0.0:
		_fade_tween.tween_interval(wait)
	_fade_tween.tween_property(_fade, "position:y", -size.y - 50.0, 0.45).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	_fade_tween.tween_callback(func() -> void: _fade.visible = false)


func _overlay_panel(width: float) -> PanelContainer:
	var panel := UiTheme.panel(UiTheme.PAPER, 28, 18)
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.custom_minimum_size = Vector2(width, 0)
	panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	panel.visible = false
	add_child(panel)
	return panel


# --- Commands ------------------------------------------------------------------

func _on_get_sample() -> void:
	var r := session.acquire_free_sample()
	if not r.ok:
		_set_status(r.message)


func _on_tool_card_pressed(tool_id: StringName) -> void:
	if tool_id == _selected_tool and not _use_tool_button.disabled:
		_on_tool_selected(tool_id)
		_on_use_tool()
		return
	sfx.play(&"click")
	_on_tool_selected(tool_id)


func _on_tool_selected(tool_id: StringName) -> void:
	_selected_tool = tool_id
	for id: StringName in _tool_cards:
		_tool_cards[id].set_pressed_no_signal(id == tool_id)
	_refresh_tool_detail()


func _on_use_tool() -> void:
	if _selected_tool == &"":
		return
	_art.finish_tool()
	_testing_tool = _selected_tool
	_damage = null
	var r := session.examine(_selected_tool)
	_testing_tool = &""
	if not r.ok:
		_set_status(r.message)
		return
	var extras := PackedStringArray()
	if r.data["peeked"]:
		extras.append("Careful work: you saw inside without damaging it.")
	if r.data["allowance_saved"]:
		extras.append("Quick work: that test used no allowance.")
	if r.data["no_wear"]:
		extras.append("Careful hands: that use didn't wear the tool.")
	if not extras.is_empty():
		var now := _status.text
		_set_status((now + "  " if not now.is_empty() else "") + " ".join(extras))


func _on_buy_copy() -> void:
	if _selected_tool == &"":
		return
	var r := session.buy_tool_copy(_selected_tool)
	_set_status(r.message if not r.ok else "Bought a new copy: +%d uses." % int(r.data["uses"]))


func _on_buy_allowance() -> void:
	var r := session.buy_allowance()
	_set_status(r.message if not r.ok else "You paid $%d for more time at the stall." % int(r.data["price"]))


func _on_buy_lot(lot_id: String) -> void:
	var r := session.buy_lot(lot_id)
	if not r.ok:
		_set_status(r.message)
	else:
		_set_status("Sold! Now find out what you bought.")


func _on_close_market() -> void:
	if session.market_profit() < session.profit_target() and not _confirm_close:
		_confirm_close = true
		_close_button.text = "Really close? This ends the run"
		_set_status("Closing below the target ends the run. Press again to confirm.")
		return
	_confirm_close = false
	_close_button.text = "Close market"
	var r := session.close_market()
	if not r.ok:
		_set_status(r.message)


func _on_next_stage() -> void:
	var r := session.start_next_stage()
	if not r.ok:
		_set_status(r.message)
		return
	_close_overlays()


func _on_decide(decision: GameEnums.Classification) -> void:
	if _reveal_panel.visible or not session.has_specimen():
		return
	_art.finish_tool()
	var word := "ROCK!" if decision == GameEnums.Classification.ROCK else "FAKE!"
	var at := _art.global_position - global_position + _art.rock_centre()
	var double_down := _double_button.button_pressed and decision == GameEnums.Classification.ROCK
	_holding = true
	var r := session.classify(decision, double_down)
	if not r.ok:
		_holding = false
		_set_status(r.message)
		return
	_double_button.set_pressed_no_signal(false)
	_refresh_double()
	_stamp.play(word, UiTheme.GREEN if decision == GameEnums.Classification.ROCK else UiTheme.RED, at)


func _on_double_toggled() -> void:
	sfx.play(&"chip")
	_refresh_double()
	if _double_button.button_pressed:
		_set_status("Double Down! Certify a real rock and it sells for double. Certify a fake and the fine doubles too.", Pebble.Mood.SMUG)


func _on_share() -> void:
	DisplayServer.clipboard_set(DailyDig.share_text(session.run_summary, daily_day))
	_share_button.text = "Copied!"


func _on_leave() -> void:
	var r := session.leave_market()
	if not r.ok:
		_set_status(r.message)


# --- Signal handlers -------------------------------------------------------------

func _on_specimen_acquired(_view: SpecimenView) -> void:
	_holding = false
	_clear_clues()
	_refresh_all()
	_set_status(["Ooh. What have we here?", "Fresh from somebody's garage.", "It landed the right way up. Probably.", "Give it a spin. Drag it around!", "I have a feeling about this one. No idea which."].pick_random())
	sfx.play(&"whoosh")
	# GDD §16.4: the specimen drops onto the table.
	_art.drop()
	_hint(1, "Pick a tool: the field guide says what a real one should do. Press Use and compare.")


func _on_rock_landed() -> void:
	sfx.play(&"drop")
	_fx.burst(&"dust", _rock_point() + Vector2(0, _art.size.y * 0.3), 12)


func _rock_point() -> Vector2:
	return _art.global_position - global_position + _art.rock_centre()


func _on_examination_completed(view: SpecimenView, clues: Array[Clue]) -> void:
	var used := _testing_tool
	var wait := 0.0
	if used != &"":
		_art.play_tool(used, _damage != null)
		wait = float(SpecimenArt.TOOL_TIME.get(used, 0.8)) * float(SpecimenArt.HIT_AT.get(used, 0.4)) + 0.12
	sfx.play(&"whoosh")
	_add_clues(clues, used, wait)
	if _damage != null and _damage.destroyed:
		_set_status("It shattered! Nothing left to test, but you can still make the call.", Pebble.Mood.SHOCKED)
	elif _damage != null:
		_set_status("Ouch. Condition %d%% → %d%%. It sells for less now." % [
			roundi(_damage.condition_before * 100.0), roundi(_damage.condition_after * 100.0)], Pebble.Mood.SHOCKED)
	elif clues.is_empty():
		_set_status("That test turned up nothing new.", Pebble.Mood.SAD)
	else:
		_set_status(["Interesting. I nodded, so you know it's serious.", "Write that down.", "Check it against the guide. I can't read.", "I have no hands, so this is all you."].pick_random())
	_refresh_all()
	if view.can_classify:
		_hint(2, "Does it match the guide? CERTIFY sells it as real, REJECT turns it in as a fake. Tests can be a bit off.")


func _on_tool_landed(tool_id: StringName, damaged: bool) -> void:
	sfx.play(TOOL_SOUND.get(tool_id, &"scrape"))
	var at := _rock_point()
	if damaged:
		sfx.play(&"crack")
		_fx.burst(&"shard", at, 16, _art.rock_colour(), 640.0)
		_shake(11.0)
	elif tool_id == &"hammer":
		_fx.burst(&"spark", at + Vector2(30, -50), 9, UiTheme.SUN, 420.0)
		_shake(5.0)
	elif tool_id == &"magnet" or tool_id == &"uv_flashlight" or tool_id == &"magnifier":
		pass
	else:
		_fx.burst(&"dust", at, 5)


func _add_clues(clues: Array[Clue], tool_id: StringName, wait: float) -> void:
	for i in clues.size():
		var card := ClueCard.create(clues[i].tool_name, clues[i].text, tool_id)
		_clue_box.add_child(card)
		card.slap(wait + i * 0.14)


func _on_free_clue(_view: SpecimenView, clues: Array[Clue]) -> void:
	_add_clues(clues, &"magnifier", 0.45)
	_set_status("Suspicious Eyes: you get a free clue on this one.", Pebble.Mood.SMUG)


func _on_specimen_damaged(_view: SpecimenView, event: DamageEvent) -> void:
	_damage = event


func _on_target_reached() -> void:
	_set_status("Target reached! Pack up and bank it, or keep going.", Pebble.Mood.HAPPY)


func _on_stamp_hit() -> void:
	sfx.play(&"stamp")
	_shake(16.0)
	_fx.burst(&"dust", _rock_point(), 10)


func _on_classified(reveal: RevealResult) -> void:
	_refresh_all()
	var good := reveal.is_correct()
	var real := reveal.identity == GameEnums.Identity.REAL
	_reveal_title.text = ("Correct! " if good else "Oops! ") + "It was %s." % reveal.display_name
	_reveal_title.add_theme_color_override("font_color", UiTheme.GOOD if good else UiTheme.BAD)
	_reveal_text.text = "%s\n%s" % [reveal.flavor, reveal.description]
	for c in _reveal_notes.get_children():
		_reveal_notes.remove_child(c)
		c.queue_free()
	if reveal.proof_reward > 0:
		_note("Caught with proof: +$%d reward" % reveal.proof_reward, UiTheme.SUN)
	if reveal.order_bonus > 0:
		_note("Order filled: +$%d   %s" % [reveal.order_bonus, reveal.order_thanks], Color("ffd9d1"))
	if reveal.doubled:
		_note("Double Down paid off!" if good else "Double Down backfired: the fine doubled.", Color("c9b8ff"))
	if reveal.lucky:
		_note("Lucky! This sale paid double.", UiTheme.SUN)
	if reveal.chip_earned:
		_note("%d right in a row! You earned a Double Down chip." % reveal.streak, Color("c9b8ff"))
	if reveal.first_discovery:
		_note("New material for your collection: %s" % reveal.material_name, Color("bff0d2"))
	if reveal.value_lost_to_damage > 0:
		_note("Damage cost you $%d (condition %d%%)." % [reveal.value_lost_to_damage, roundi(reveal.condition * 100.0)], UiTheme.PAPER_DIM)
	_note("Research %+d   ·   Reputation %+d" % [reveal.research_delta, reveal.reputation_delta], UiTheme.PAPER_DIM)
	_reveal_art.show_look(&"", "")
	_reveal_art.show_look(reveal.appearance_id, reveal.visual_variant, reveal.condition)
	_reveal_art.sticker_text = "%s!" % reveal.material_name.to_upper()
	var total := reveal.cash_delta + reveal.order_bonus + reveal.proof_reward
	_reveal_cash.text = _money(0)
	_reveal_cash.add_theme_color_override("font_color", UiTheme.GOOD if total > 0 else (UiTheme.BAD if total < 0 else UiTheme.INK_SOFT))
	_show_overlay(_reveal_panel)
	# Shown only once the stamp has landed; the rules have already settled.
	_reveal_panel.modulate.a = 0.0
	_dimmer.modulate.a = 0.0
	_reveal_tween = create_tween()
	_reveal_tween.tween_interval(0.62)
	_reveal_tween.tween_property(_dimmer, "modulate:a", 1.0, 0.15)
	_reveal_tween.tween_callback(func() -> void:
		_reveal_panel.modulate.a = 1.0
		_pop(_reveal_panel)
		_celebrate(reveal, real, good, total))


func _celebrate(reveal: RevealResult, real: bool, good: bool, total: int) -> void:
	_reveal_art.bump(1.0)
	var tween := create_tween()
	if real:
		tween.tween_property(_reveal_art, "glory", 1.0, 0.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	else:
		tween.tween_property(_reveal_art, "sticker", 1.0, 0.22).set_ease(Tween.EASE_IN)
	tween.parallel().tween_method(func(v: float) -> void: _reveal_cash.text = _money(roundi(v)), 0.0, float(total), 0.55)
	var at := size / 2.0 + Vector2(-260, 0)
	if total > 0:
		sfx.play(&"coin", 1.0 + 0.04 * mini(reveal.streak, 10))
		var home := _cash_icon.global_position - global_position + _cash_icon.size / 2.0
		_fx.burst(&"coin", at, clampi(total / 9, 2, 26), UiTheme.SUN, 720.0, home)
	elif total < 0:
		sfx.play(&"fine")
		_shake(9.0)
	if real and good:
		_fx.burst(&"spark", at, 16, UiTheme.SUN, 620.0)
	if reveal.order_bonus > 0:
		sfx.play(&"bell")
		_fx.burst(&"confetti", size * Vector2(0.5, 0.25), 40, Color.WHITE, 800.0)
	if reveal.chip_earned:
		sfx.play(&"chip")
	elif reveal.streak >= 2:
		sfx.play(&"streak", 0.9 + 0.07 * mini(reveal.streak, 8))
	if good:
		_set_status(["Knew it.", "We are so good at this.", "I would have said the same. After you.", "Textbook. We should write a textbook."].pick_random(), Pebble.Mood.HAPPY)
	else:
		_set_status(["We don't talk about that one.", "In my defence, I am also a rock.", "Everybody gets one. That was ours."].pick_random(), Pebble.Mood.SAD)


func _note(text: String, colour: Color) -> void:
	var p := UiTheme.panel(colour, 8, 8)
	_reveal_notes.add_child(p)
	UiTheme.label(p, text, 17, UiTheme.INK, true, true)


static func _money(v: int) -> String:
	return ("+$%d" if v > 0 else ("-$%d" if v < 0 else "$%d")) % absi(v)


func _on_market_ended(summary: MarketSummary) -> void:
	_summary_title.text = "%s: %s" % [summary.market_name, "cleared!" if summary.succeeded() else "failed"]
	_summary_title.add_theme_color_override("font_color", UiTheme.GOOD if summary.succeeded() else UiTheme.BAD)
	_summary_strip.show_marks(session.run.call_log.slice(maxi(0, session.run.call_log.size() - summary.specimens_classified)))
	var lines := PackedStringArray()
	lines.append("%s  Profit %s of $%d." % [summary.reason, _plain_money(summary.profit), summary.target])
	lines.append("Sales $%d, scrap $%d, orders and rewards $%d. Fines $%d, auctions $%d, tools and time $%d." % [
		summary.sales, summary.scrap, summary.bonuses, summary.penalties, summary.acquisition_costs, summary.tool_purchases + summary.allowance_purchases])
	lines.append("%d of %d calls right with %d tests.%s" % [summary.correct, summary.specimens_classified, summary.tests_performed,
		" Damage cost you $%d." % summary.damage_value_lost if summary.damage_value_lost > 0 else ""])
	if daily_day == 0:
		lines.append("Research +%d, reputation %+d.%s" % [summary.research_earned, summary.reputation_delta,
			" New materials: %s." % ", ".join(summary.discovered_materials) if not summary.discovered_materials.is_empty() else ""])
	var more := not summary.ends_run
	if more:
		var next := session.run_definition.stages[session.stage_index + 1]
		if session.uses_milestones():
			lines.append("Next: %s. Reach $%d run profit (you have %s)." % [next.label(), next.target(), _plain_money(session.run_profit())])
		else:
			lines.append("Next: %s. Target $%d." % [next.label(), next.target()])
	_summary_text.text = "\n".join(lines)
	_refresh_perk_offer()
	_next_stage_button.visible = more
	_play_again_button.visible = not more
	# The reveal of the last specimen shows first; the summary follows after Continue.
	if not _reveal_panel.visible:
		_show_summary()


static func _plain_money(v: int) -> String:
	return "-$%d" % absi(v) if v < 0 else "$%d" % v


func _show_summary() -> void:
	_show_overlay(_summary_panel)
	_dimmer.modulate.a = 1.0
	_pop(_summary_panel)
	var won := session.summary != null and session.summary.succeeded()
	sfx.play(&"fanfare" if won else &"fail")
	if won:
		for x: float in [0.2, 0.5, 0.8]:
			_fx.burst(&"confetti", size * Vector2(x, 0.35), 40, Color.WHITE, 1000.0)
	_set_status("We did it! Drinks are on you. I can't drink." if won else "Well. The parking was free, at least.", Pebble.Mood.HAPPY if won else Pebble.Mood.SAD)
	for i in _perk_row.get_child_count():
		var b := _perk_row.get_child(i) as Control
		b.modulate.a = 0.0
		create_tween().tween_property(b, "modulate:a", 1.0, 0.25).set_delay(0.25 + 0.12 * i)


func _refresh_perk_offer() -> void:
	for child in _perk_row.get_children():
		_perk_row.remove_child(child)
		child.queue_free()
	var offer := session.perk_offer_views()
	_perk_box.visible = not offer.is_empty()
	for v in offer:
		var b := PerkCard.create(v)
		b.pressed.connect(_on_choose_perk.bind(v.perk_id))
		_perk_row.add_child(b)
	_next_stage_button.disabled = not offer.is_empty()


func _on_choose_perk(perk_id: StringName) -> void:
	var r := session.choose_perk(perk_id)
	if not r.ok:
		_set_status(r.message)


func _on_perk_chosen(view: PerkView) -> void:
	sfx.play(&"perk")
	_refresh_perk_offer()
	_fx.float_text(view.display_name, size / 2.0, UiTheme.SUN, 54)
	_set_status("%s. Good pick. I was going to say that." % view.display_name, Pebble.Mood.HAPPY)


func _on_run_ended(run_summary: RunSummary) -> void:
	# GDD §16.3 #10-11: run completion / run failure.
	_summary_strip.show_marks(run_summary.call_log)
	if daily_day > 0:
		_summary_title.text = "Daily Dig: %s" % _plain_money(run_summary.total_profit)
		_share_button.visible = true
		_play_again_button.text = "Practice again"
		_summary_text.text += "\n" + ("That was today's scored try. Same rocks for everyone; new ones tomorrow." if daily_scored
			else "Practice run: today's score was already set.")
		return
	_summary_title.text = ("RUN COMPLETE! " if run_summary.completed else "RUN OVER. ") + "%d of %d markets cleared" % [run_summary.stages_cleared, run_summary.stages_total]
	var lines := PackedStringArray([_summary_text.text])
	lines.append("Whole run: %s profit, best streak %d. You have %d research to spend in the Workshop." % [
		_plain_money(run_summary.total_profit), run_summary.best_streak, session.profile.research_points])
	if run_summary.savings_banked > 0:
		lines.append("Savings: +$%d banked (total $%d)." % [run_summary.savings_banked, run_summary.savings_total])
	var next := _next_goal()
	if not next.is_empty():
		lines.append(next)
	_summary_text.text = "\n".join(lines)


## What the next bit of research could buy: a reason for one more run.
func _next_goal() -> String:
	var have := session.profile.research_points
	var best: ToolView = null
	for v in session.tool_views():
		if not v.owned and (best == null or _unlock_cost(v) < _unlock_cost(best)):
			best = v
	if best == null:
		return ""
	var missing := _unlock_cost(best) - have
	return "You can unlock the %s in the Workshop now!" % best.display_name if missing <= 0 \
		else "Only %d more research until you can unlock the %s." % [missing, best.display_name]


static func _unlock_cost(v: ToolView) -> int:
	return Content.get_registry().get_tool(v.tool_id).research_cost


func _on_stage_started(number: int, count: int) -> void:
	_clear_clues()
	_refresh_all()
	if number > 1:
		# GDD §16.4: market transition.
		_fade_label.text = session.stage_label()
		var note := "Market %d of %d" % [number, count]
		if session.twist != null:
			note += "\n\nToday: %s\n%s\n%s %s" % [session.twist.display_name, session.twist.description, session.twist.upside, session.twist.catch_text]
		_fade_note.text = note
		_fade.visible = true
		_fade.position.y = 0.0
		_lift_shutter(4.0 if session.twist != null else 1.2)
		sfx.play(&"bell")
		if session.uses_milestones():
			_set_status("Reach $%d run profit: $%d more to go." % [session.stage_goal(), session.profit_target()])
		else:
			_set_status("Target: $%d." % session.profit_target())
		if number == 2 and session.chips_active() and int(session.profile.best_stats.get("runs_started", 0)) <= 3:
			_set_status("New: %d more right calls in a row and you earn a Double Down chip!" % session.calls_to_next_chip(), Pebble.Mood.SMUG)


# --- Hints -----------------------------------------------------------------------

## Pebble explains the basics during a player's first two runs.
func _welcome() -> void:
	if daily_day > 0:
		_set_status("Daily Dig! Everyone gets these exact rocks today. %s" % ("This try counts." if daily_scored else "You've had your scored try, so this is practice."))
	elif _teaching():
		_set_status("Hi! I'm Pebble. Some of these rocks are fake. Grab a free sample and let's find out which.", Pebble.Mood.HAPPY)
	else:
		_set_status("Morning! Reach $%d and we can pack up." % session.stage_goal(), Pebble.Mood.HAPPY)


func _teaching() -> bool:
	return daily_day == 0 and int(session.profile.best_stats.get("runs_started", 0)) <= 2


func _hint(step: int, text: String) -> void:
	if _teaching() and _hint_step < step:
		_hint_step = step
		_set_status(((_status.text + " ") if _damage != null else "") + text)


# --- Refresh ---------------------------------------------------------------------

func _refresh_all() -> void:
	_backdrop.time_of_day = session.stage_index if session.stage_count() > 1 else 1
	_refresh_top_bar()
	_refresh_auctions()
	_refresh_order()
	_refresh_specimen()
	_refresh_tools()
	_refresh_actions()


func _refresh_top_bar() -> void:
	if session == null:
		return
	var profit := session.market_profit()
	var target := session.profit_target()
	var profit_name := "Profit"
	if session.uses_milestones():
		profit = session.run_profit()
		target = session.stage_goal()
		profit_name = "Run profit"
	_market_label.text = session.stage_label()
	_cash_label.text = "Cash %s" % _plain_money(_shown_cash)
	_profit_label.text = "%s %s / $%d" % [profit_name, _plain_money(profit), target]
	_profit_bar.max_value = maxi(1, target)
	create_tween().tween_property(_profit_bar, "value", float(clampi(profit, 0, target)), 0.35)
	_allowance_label.text = "Allowance %d" % session.run.allowance
	_allowance_label.add_theme_color_override("font_color", UiTheme.BAD_BRIGHT if session.run.allowance <= 5 else UiTheme.PAPER)
	_buy_allowance_button.text = "+1 for $%d" % session.allowance_price()
	_buy_allowance_button.disabled = not session.can_buy_allowance().ok
	var samples := session.market.free_sample_limit - session.free_samples_used
	_samples_label.text = "%d free sample%s left" % [samples, "" if samples == 1 else "s"]
	_rep_label.text = "Reputation %d" % session.profile.reputation
	_research_label.text = "Research %d" % session.profile.research_points
	_refresh_streak()
	var names := PackedStringArray()
	for v in session.active_perk_views():
		names.append(v.display_name)
	_perks_label.text = "Market %d of %d" % [session.stage_number(), session.stage_count()] if names.is_empty() else "Perks: " + ", ".join(names)
	_perks_label.tooltip_text = _perks_label.text


func _refresh_streak() -> void:
	var streak := session.run.streak
	_flame.level = clampf(streak / 5.0, 0.0, 1.0)
	_streak_label.text = "%d in a row" % streak if streak > 0 else "No streak"
	while _chip_icons.size() < session.max_chips():
		var icon := UiIcon.create(&"chip", 40)
		_streak_box.add_child(icon)
		_chip_icons.append(icon)
	for i in _chip_icons.size():
		_chip_icons[i].visible = session.chips_active()
		_chip_icons[i].level = 1.0 if i < session.run.chips else 0.0
	_streak_hint.text = "next fake: +$%d" % session.next_proof_reward()
	_streak_box.tooltip_text = "Right calls in a row. The longer the streak, the bigger the reward for a fake you test and reject. One wrong call resets it."
	if session.chips_active():
		_streak_hint.text = ("fake +$%d, chips full" % session.next_proof_reward()) if session.run.chips >= session.max_chips() else "fake +$%d, chip in %d" % [session.next_proof_reward(), session.calls_to_next_chip()]


## Keeps the cards of lots that are still there, so nothing flickers.
func _refresh_auctions() -> void:
	if _auction_list == null or session == null:
		return
	var known := {}
	for child in _auction_list.get_children():
		if child is LotCard:
			known[(child as LotCard).lot_id] = child
		else:
			child.queue_free()
	var views := session.auction_views()
	var fresh_board := known.is_empty()
	var keep := {}
	for i in views.size():
		var v := views[i]
		var card: LotCard = known.get(v.lot_id)
		# Lot numbers restart in every market, so check it is the same lot.
		if card != null and card.get_meta("stage", 0) != session.stage_number():
			card = null
		if card == null:
			card = LotCard.create(v)
			card.set_meta("stage", session.stage_number())
			card.buy_pressed.connect(_on_buy_lot)
			_auction_list.add_child(card)
			if not fresh_board:
				card.modulate.a = 0.0
				create_tween().tween_property(card, "modulate:a", 1.0, 0.4)
		else:
			card.update_from(v)
		keep[card] = true
	for child in _auction_list.get_children():
		if not keep.has(child):
			_auction_list.remove_child(child)
			child.queue_free()
	for i in views.size():
		for child in _auction_list.get_children():
			if (child as LotCard).lot_id == views[i].lot_id:
				_auction_list.move_child(child, i)
	if views.is_empty():
		UiTheme.label(_auction_list, "No lots today.", 18)


func _refresh_order() -> void:
	var o := session.order
	_order_panel.visible = o != null
	_twist_panel.visible = session.twist != null
	if session.twist != null:
		_twist_label.text = "%s\n%s %s" % [session.twist.display_name, session.twist.upside, session.twist.catch_text]
	if o == null:
		return
	_order_title.text = o.customer_name
	_order_text.text = o.thanks if o.filled else o.request
	_order_bonus.text = "Paid $%d. Order filled!" % o.bonus if o.filled else ("+$%d · real, perfect condition" % o.bonus if o.min_condition >= 1.0 else "+$%d · real, condition %d%% or better" % [o.bonus, roundi(o.min_condition * 100.0)])
	_order_bonus.add_theme_color_override("font_color", UiTheme.GOOD if o.filled else UiTheme.BAD)
	if _order_art.appearance_id != o.appearance_id:
		_order_art.show_look(o.appearance_id, "wanted")


func _refresh_specimen() -> void:
	if _holding:
		return
	var view := session.current_view()
	if view == null:
		_art.show_specimen(null)
		_art.empty_text = "" if session.is_over() else "What's next?"
		_specimen_name.text = "Empty table"
		_specimen_info.text = "Get a free sample, or buy a lot."
		return
	_art.show_specimen(view)
	_specimen_name.text = view.public_name
	_specimen_info.text = "%s, condition %d%%%s" % [view.condition_label, roundi(view.condition * 100.0),
		"" if view.acquired_from == GameEnums.AcquisitionSource.FREE_SAMPLE else ", from the auction"]
	var wanted := session.order != null and session.order.matches(view.appearance_id, view.condition)
	if wanted:
		_specimen_info.text += ". %s wants one!" % session.order.customer_name


func _refresh_tools() -> void:
	var views := session.tool_views()
	if _tool_cards.is_empty():
		for v in views:
			var card := ToolCard.create(v)
			card.pressed.connect(_on_tool_card_pressed.bind(v.tool_id))
			_tool_list.add_child(card)
			_tool_cards[v.tool_id] = card
	for v in views:
		_tool_cards[v.tool_id].update_from(v)
	_refresh_tool_detail()


func _refresh_tool_detail() -> void:
	if _selected_tool == &"":
		_tool_detail.text = "Pick a tool to see what it can tell you. Tools with a risk can chip the rock: it sells for less, but the damage may show what's inside."
		_use_tool_button.text = "Use tool"
		_use_tool_button.disabled = true
		_buy_copy_button.visible = false
		return
	for v in session.tool_views():
		if v.tool_id != _selected_tool:
			continue
		var lines := PackedStringArray()
		var guide := session.guide_entries(v.tool_id)
		if guide.is_empty():
			lines.append(v.description)
		else:
			lines.append("FIELD GUIDE")
		for e in guide:
			if e.is_real:
				lines.append("Real %s: %s" % [e.material_name.to_lower(), e.text()])
			elif e.same_as(guide[0]):
				lines.append("%s: reads just the same with this tool." % e.material_name)
			else:
				lines.append("%s: %s" % [e.material_name, e.text()])
		if guide.size() == 1:
			lines.append("Fakes: none caught yet. Catch one and it goes in the guide.")
		if not guide.is_empty():
			lines.append("")
		lines.append("Reads %s. Uses %d allowance." % [", ".join(v.examines).to_lower(), v.allowance_cost])
		if v.risks_damage:
			lines.append("About %d%% chance to chip the rock." % roundi(v.damage_chance * 100.0))
		var perks := PackedStringArray()
		if v.allowance_saver_chance > 0.0:
			perks.append("%d%% no allowance used" % roundi(v.allowance_saver_chance * 100.0))
		if v.no_wear_chance > 0.0:
			perks.append("%d%% no wear" % roundi(v.no_wear_chance * 100.0))
		if v.peek_chance > 0.0:
			perks.append("%d%% see inside without damage" % roundi(v.peek_chance * 100.0))
		if not perks.is_empty():
			lines.append("Mastery %d: %s." % [v.upgrade_level, ", ".join(perks)])
		if not v.usable_now and session.has_specimen():
			lines.append("Already used on this one." if v.blocked_reason.contains("already tested") else "Can't use now: %s." % v.blocked_reason)
		_tool_detail.text = "\n".join(lines)
		_use_tool_button.disabled = not v.usable_now
		_use_tool_button.text = "Use it"
		_buy_copy_button.visible = v.owned
		_buy_copy_button.text = "New copy $%d\n+%d uses" % [v.copy_price, v.uses_per_copy]
		_buy_copy_button.disabled = not session.can_buy_tool_copy(v.tool_id).ok


func _refresh_actions() -> void:
	var has := session.has_specimen()
	var over := session.is_over()
	_sample_button.disabled = not session.can_acquire_free_sample().ok
	_sample_button.visible = not has
	_decide_row.visible = has
	_rock_button.disabled = not has or over
	_fake_button.disabled = not has or over
	_refresh_double()
	_leave_button.visible = session.target_reached_once and not over
	_leave_button.disabled = not session.can_leave().ok
	_close_button.visible = not over and not _leave_button.visible
	_close_button.disabled = not session.can_close_market().ok
	if not session.can_close_market().ok:
		_confirm_close = false
		_close_button.text = "Close market"


func _refresh_double() -> void:
	_double_button.visible = session.chips_active() and session.run.chips > 0
	if not _double_button.visible:
		_double_button.set_pressed_no_signal(false)
	var on := _double_button.button_pressed
	UiTheme.paint(_double_button, UiTheme.VIOLET if on else Color("c9b8ff"), Color.WHITE if on else UiTheme.INK)
	_rock_button.text = "CERTIFY x2\nDouble or bust" if on else "CERTIFY\nIt's a rock"
	_double_button.tooltip_text = "Spend a chip on this rock: certify it and the sale doubles, but so does the fine. Shortcut: D"


# --- Input -----------------------------------------------------------------------

func _unhandled_key_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo or session == null or workshop != null:
		return
	if _fade.visible:
		if key.keycode == KEY_SPACE:
			_lift_shutter()
		return
	if _reveal_panel.visible:
		if key.keycode == KEY_SPACE and _reveal_panel.modulate.a > 0.9:
			_close_overlays()
		return
	if _summary_panel.visible:
		return
	match key.keycode:
		KEY_SPACE:
			if not session.has_specimen():
				_on_get_sample()
		KEY_E:
			if not _use_tool_button.disabled:
				_on_use_tool()
		KEY_C:
			_on_decide(GameEnums.Classification.ROCK)
		KEY_X:
			_on_decide(GameEnums.Classification.FAKE)
		KEY_D:
			if _double_button.is_visible_in_tree():
				_double_button.button_pressed = not _double_button.button_pressed
				_on_double_toggled()
		_:
			var i := key.keycode - KEY_1
			if i >= 0 and i < _tool_list.get_child_count():
				var card := _tool_list.get_child(i) as ToolCard
				if not card.disabled:
					_on_tool_card_pressed(card.tool_id)


# --- Overlays --------------------------------------------------------------------

## Money updates (GDD §16.4): the cash counter rolls to the new value and
## flashes green or red.
func _on_cash_changed(cash: int) -> void:
	var delta := cash - _last_cash
	_last_cash = cash
	if delta == 0:
		return
	_cash_label.add_theme_color_override("font_color", UiTheme.GOOD_BRIGHT if delta > 0 else UiTheme.BAD_BRIGHT)
	var tween := create_tween()
	tween.tween_method(func(v: float) -> void:
		_shown_cash = roundi(v)
		_cash_label.text = "Cash %s" % _plain_money(_shown_cash), float(_shown_cash), float(cash), 0.4)
	tween.tween_callback(func() -> void:
		_shown_cash = cash
		_cash_label.text = "Cash %s" % _plain_money(cash)
		_cash_label.add_theme_color_override("font_color", UiTheme.SUN))
	_refresh_top_bar()


func _shake(power: float) -> void:
	var tween := create_tween()
	for i in 6:
		var p := power * (1.0 - i / 6.0)
		tween.tween_property(_stage_root, "position", Vector2(randf_range(-p, p), randf_range(-p, p)), 0.035)
	tween.tween_property(_stage_root, "position", Vector2.ZERO, 0.035)


func _pop(panel: Control) -> void:
	panel.pivot_offset = panel.size / 2.0
	panel.scale = Vector2(0.8, 0.8)
	create_tween().tween_property(panel, "scale", Vector2.ONE, 0.28).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## D15: the Workshop opens on top of the market at any time; mastery bought
## there applies to the next test.
func open_workshop() -> void:
	if workshop != null:
		return
	workshop = WORKSHOP.instantiate()
	workshop.session = session
	workshop.back_requested.connect(close_workshop)
	add_child(workshop)


func close_workshop() -> void:
	if workshop == null:
		return
	workshop.queue_free()
	workshop = null
	_refresh_all()


func _show_overlay(panel: PanelContainer) -> void:
	_dimmer.visible = true
	_reveal_panel.visible = panel == _reveal_panel
	_summary_panel.visible = panel == _summary_panel


func _close_overlays() -> void:
	_holding = false
	if _reveal_tween != null:
		_reveal_tween.kill()
	_stamp.clear()
	_reveal_panel.visible = false
	if session.is_over():
		_refresh_specimen()
		_show_summary()
		return
	_dimmer.visible = false
	_summary_panel.visible = false
	_clear_clues()
	_refresh_all()


func _clear_clues() -> void:
	for c in _clue_box.get_children():
		_clue_box.remove_child(c)
		c.queue_free()


func _set_status(text: String, mood: Pebble.Mood = Pebble.Mood.CALM) -> void:
	# Refusals from the rules come as lower-case fragments.
	_status.text = text.left(1).to_upper() + text.substr(1)
	if not text.is_empty():
		_pebble.react(mood, clampf(text.length() * 0.025, 0.4, 1.6))

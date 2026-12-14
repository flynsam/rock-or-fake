extends Control
## Market screen (GDD §16.2): stages, auction board, examination, decisions.
## Displays player-safe views and sends commands to a RunSession. It never
## computes identity, damage, probability or money itself (GDD §17.1).

signal play_again_requested
signal menu_requested

const WORKSHOP: PackedScene = preload("res://scenes/workshop/WorkshopScreen.tscn")

var session: RunSession
var sfx: Sfx
## The Workshop opened on top of the market (D15), or null.
var workshop: Control

var _selected_tool: StringName = &""
var _damage_message: String = ""
var _tool_cards: Dictionary[StringName, ToolCard] = {}
var _auction_list: VBoxContainer
var _next_stage_button: Button
var _play_again_button: Button

# Top bar
var _market_label: Label
var _cash_label: Label
var _profit_label: Label
var _profit_bar: ProgressBar
var _allowance_label: Label
var _samples_label: Label
var _rep_label: Label
var _research_label: Label
# Table
var _art: SpecimenArt
var _specimen_name: Label
var _specimen_info: Label
var _clue_box: VBoxContainer
var _history_label: Label
# Tools
var _tool_list: VBoxContainer
var _tool_detail: Label
var _use_tool_button: Button
var _buy_copy_button: Button
var _buy_allowance_button: Button
# Actions
var _sample_button: Button
var _rock_button: Button
var _fake_button: Button
var _leave_button: Button
var _close_button: Button
var _confirm_close: bool = false
var _status: Label
# Overlays
var _dimmer: ColorRect
var _reveal_panel: PanelContainer
var _reveal_title: Label
var _reveal_text: Label
var _summary_panel: PanelContainer
var _summary_title: Label
var _summary_text: Label
var _fade: ColorRect
var _fade_label: Label
var _last_cash: int = 0
var _shown_cash: int = 0
var _perk_box: VBoxContainer
var _perk_row: HBoxContainer
var _perks_label: Label


## Call before adding to the tree, or any time to switch sessions.
func bind(new_session: RunSession) -> void:
	session = new_session
	if is_node_ready():
		_connect_session()
		_refresh_all()


func _ready() -> void:
	theme = UiTheme.build(22)
	sfx = Sfx.new()
	add_child(sfx)
	_build()
	if session != null:
		_connect_session()
		_refresh_all()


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
	session.target_reached.connect(func() -> void: _set_status("Target reached! You can leave and bank it, or keep going."))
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
	UiTheme.background(self)
	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	for side: String in ["margin_left", "margin_right", "margin_top", "margin_bottom"]:
		margin.add_theme_constant_override(side, 20)
	add_child(margin)
	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 14)
	margin.add_child(root)

	# Top bar
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 28)
	root.add_child(top)
	_market_label = _label(top, "", 26)
	_cash_label = _label(top, "")
	var profit_box := VBoxContainer.new()
	profit_box.custom_minimum_size = Vector2(320, 0)
	top.add_child(profit_box)
	_profit_label = _label(profit_box, "")
	_profit_bar = ProgressBar.new()
	_profit_bar.show_percentage = false
	_profit_bar.custom_minimum_size = Vector2(300, 14)
	profit_box.add_child(_profit_bar)
	_allowance_label = _label(top, "")
	_buy_allowance_button = _button(top, "+1 allowance", _on_buy_allowance)
	_buy_allowance_button.name = "BuyAllowance"
	_buy_allowance_button.tooltip_text = "Pay cash for more time at the stall. Each extra allowance in a market costs more."
	_samples_label = _label(top, "")
	_rep_label = _label(top, "")
	_research_label = _label(top, "")
	var shop_button := _button(top, "Workshop", open_workshop)
	shop_button.name = "WorkshopButton"
	shop_button.tooltip_text = "Spend research on tool mastery or new tools. Works mid-market."

	# Middle
	var middle := HBoxContainer.new()
	middle.size_flags_vertical = Control.SIZE_EXPAND_FILL
	middle.add_theme_constant_override("separation", 20)
	root.add_child(middle)

	var auction := VBoxContainer.new()
	auction.custom_minimum_size = Vector2(360, 0)
	middle.add_child(auction)
	_label(auction, "Auction board", 24)
	var auction_hint := _label(auction, "Costs cash and 2 allowance. Sellers always claim the real thing.", 16)
	auction_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	auction_hint.modulate = Color(1, 1, 1, 0.6)
	var auction_scroll := ScrollContainer.new()
	auction_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	auction_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	auction.add_child(auction_scroll)
	_auction_list = VBoxContainer.new()
	_auction_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_auction_list.add_theme_constant_override("separation", 10)
	auction_scroll.add_child(_auction_list)

	var table := VBoxContainer.new()
	table.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	table.size_flags_stretch_ratio = 1.6
	middle.add_child(table)
	_art = SpecimenArt.new()
	_art.custom_minimum_size = Vector2(0, 380)
	table.add_child(_art)
	_specimen_name = _label(table, "", 28)
	_specimen_info = _label(table, "")
	_specimen_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_label(table, "Clues", 20)
	var clue_scroll := ScrollContainer.new()
	clue_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	clue_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	table.add_child(clue_scroll)
	_clue_box = VBoxContainer.new()
	_clue_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	clue_scroll.add_child(_clue_box)
	_history_label = _label(table, "")

	var tools := VBoxContainer.new()
	tools.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	middle.add_child(tools)
	_label(tools, "Tools", 24)
	var tool_scroll := ScrollContainer.new()
	tool_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	tool_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	tools.add_child(tool_scroll)
	_tool_list = VBoxContainer.new()
	_tool_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tool_scroll.add_child(_tool_list)
	_tool_detail = _label(tools, "Select a tool to see what it does.")
	_tool_detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_tool_detail.custom_minimum_size = Vector2(0, 120)
	_use_tool_button = _button(tools, "Use tool", _on_use_tool)
	_buy_copy_button = _button(tools, "Buy a copy", _on_buy_copy)
	_buy_copy_button.name = "BuyCopy"

	# Actions
	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 16)
	root.add_child(actions)
	_sample_button = _button(actions, "Get free sample", _on_get_sample)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	actions.add_child(spacer)
	_rock_button = _button(actions, "CERTIFY AS ROCK", func() -> void: _on_decide(GameEnums.Classification.ROCK))
	_fake_button = _button(actions, "REJECT AS FAKE", func() -> void: _on_decide(GameEnums.Classification.FAKE))
	for b: Button in [_rock_button, _fake_button]:
		b.custom_minimum_size = Vector2(260, 64)
		b.add_theme_font_size_override("font_size", 26)
	var spacer2 := Control.new()
	spacer2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	actions.add_child(spacer2)
	_leave_button = _button(actions, "Leave market (bank profit)", _on_leave)
	_close_button = _button(actions, "Close market", _on_close_market)
	_status = _label(root, "")
	_perks_label = _label(root, "", 16)
	_perks_label.modulate = Color(1, 1, 1, 0.7)

	# Overlays
	_dimmer = ColorRect.new()
	_dimmer.color = Color(0, 0, 0, 0.6)
	_dimmer.set_anchors_preset(Control.PRESET_FULL_RECT)
	_dimmer.mouse_filter = Control.MOUSE_FILTER_STOP
	_dimmer.visible = false
	add_child(_dimmer)
	_reveal_panel = _overlay_panel()
	var rbox := _reveal_panel.get_child(0) as VBoxContainer
	_reveal_title = _label(rbox, "", 34)
	_reveal_text = _label(rbox, "")
	_reveal_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_button(rbox, "Continue", _close_overlays)
	_summary_panel = _overlay_panel()
	var sbox := _summary_panel.get_child(0) as VBoxContainer
	_summary_title = _label(sbox, "", 34)
	_summary_text = _label(sbox, "")
	_summary_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_perk_box = VBoxContainer.new()
	sbox.add_child(_perk_box)
	_label(_perk_box, "Choose a perk for the rest of this run:", 24)
	_perk_row = HBoxContainer.new()
	_perk_row.add_theme_constant_override("separation", 12)
	_perk_box.add_child(_perk_row)
	var srow := HBoxContainer.new()
	sbox.add_child(srow)
	_next_stage_button = _button(srow, "Next market", _on_next_stage)
	_play_again_button = _button(srow, "Play again", func() -> void: play_again_requested.emit())
	_button(srow, "Workshop", open_workshop)
	_button(srow, "Main menu", func() -> void: menu_requested.emit())
	_fade = ColorRect.new()
	_fade.color = UiTheme.BG
	_fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade.visible = false
	add_child(_fade)
	_fade_label = Label.new()
	_fade_label.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fade_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_fade_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_fade_label.add_theme_font_size_override("font_size", 56)
	_fade.add_child(_fade_label)


func _overlay_panel() -> PanelContainer:
	var panel := PanelContainer.new()
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.custom_minimum_size = Vector2(900, 0)
	panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 16)
	panel.add_child(box)
	panel.visible = false
	add_child(panel)
	return panel


func _label(parent: Control, text: String, font_size: int = 0) -> Label:
	var l := Label.new()
	l.text = text
	if font_size > 0:
		l.add_theme_font_size_override("font_size", font_size)
	parent.add_child(l)
	return l


func _button(parent: Control, text: String, action: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(0, 52)
	b.pressed.connect(action)
	parent.add_child(b)
	return b


# --- Commands ------------------------------------------------------------------

func _on_get_sample() -> void:
	var r := session.acquire_free_sample()
	if not r.ok:
		_set_status(r.message)


func _on_tool_selected(tool_id: StringName) -> void:
	_selected_tool = tool_id
	for id: StringName in _tool_cards:
		_tool_cards[id].set_pressed_no_signal(id == tool_id)
	_refresh_tool_detail()


func _on_use_tool() -> void:
	if _selected_tool == &"":
		return
	var r := session.examine(_selected_tool)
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
		_set_status("Sold to you! Now find out what you bought.")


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
	var r := session.classify(decision)
	if not r.ok:
		_set_status(r.message)


func _on_leave() -> void:
	var r := session.leave_market()
	if not r.ok:
		_set_status(r.message)


# --- Signal handlers -------------------------------------------------------------

func _on_specimen_acquired(_view: SpecimenView) -> void:
	_clear_clues()
	_refresh_all()
	_set_status("A new specimen lands on the table.")
	sfx.play(&"drop")
	# GDD §16.4: the specimen drops onto the table.
	_art.modulate.a = 1.0
	_art.lift = -_art.size.y * 0.6
	var tween := create_tween()
	tween.tween_property(_art, "lift", 0.0, 0.45).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)


func _on_examination_completed(_view: SpecimenView, clues: Array[Clue]) -> void:
	sfx.play(&"scrape")
	for clue in clues:
		var card := ClueCard.create(clue.tool_name, clue.text)
		card.modulate.a = 0.0
		_clue_box.add_child(card)
		create_tween().tween_property(card, "modulate:a", 1.0, 0.3)
	if not _damage_message.is_empty():
		_set_status(_damage_message)
		_damage_message = ""
	elif clues.is_empty():
		_set_status("That test turned up nothing new.")
	else:
		_set_status("")
	_refresh_all()


func _on_free_clue(_view: SpecimenView, clues: Array[Clue]) -> void:
	for clue in clues:
		_clue_box.add_child(ClueCard.create(clue.tool_name, clue.text))
	_set_status("Suspicious Eyes: you get a free clue on this one.")


func _on_specimen_damaged(view: SpecimenView, event: DamageEvent) -> void:
	sfx.play(&"crack")
	if event.destroyed:
		_damage_message = "It shattered! Nothing left to test, but you can still make the call."
	else:
		_damage_message = "Damaged! Condition %d%% → %d%% (%s). The sale value drops with it." % [
			roundi(event.condition_before * 100.0), roundi(event.condition_after * 100.0), view.condition_label]
	# Shake the specimen.
	var home := _art.position
	var tween := create_tween()
	for i in 4:
		tween.tween_property(_art, "position", home + Vector2(10.0 if i % 2 == 0 else -10.0, 0.0), 0.04)
	tween.tween_property(_art, "position", home, 0.04)


func _on_classified(reveal: RevealResult) -> void:
	_refresh_all()
	var good := reveal.is_correct()
	_reveal_title.text = ("Correct! " if good else "Oops! ") + "It was %s." % reveal.display_name
	_reveal_title.add_theme_color_override("font_color", Color(0.5, 0.95, 0.5) if good else Color(1.0, 0.5, 0.45))
	var lines := PackedStringArray()
	lines.append(reveal.flavor)
	lines.append("Material: %s. %s" % [reveal.material_name, reveal.description])
	lines.append("")
	lines.append("Cash %s$%d   ·   Reputation %+d   ·   Research %+d" % [
		"+" if reveal.cash_delta >= 0 else "-", absi(reveal.cash_delta), reveal.reputation_delta, reveal.research_delta])
	if reveal.value_lost_to_damage > 0:
		lines.append("Damage cost you $%d of its value (condition %d%%)." % [reveal.value_lost_to_damage, roundi(reveal.condition * 100.0)])
	if reveal.first_discovery:
		lines.append("New material discovered: %s!" % reveal.material_name)
	if reveal.lucky:
		lines.append("Lucky Pebble: this sale paid double!")
	_reveal_text.text = "\n".join(lines)
	_show_overlay(_reveal_panel)
	sfx.play(&"coin" if reveal.cash_delta > 0 else (&"fine" if reveal.cash_delta < 0 else &"click"))
	_pop(_reveal_panel)


func _on_market_ended(summary: MarketSummary) -> void:
	sfx.play(&"fanfare" if summary.succeeded() else &"fail")
	var title := "Market cleared! " if summary.succeeded() else "Market failed. "
	_summary_title.text = title + "%s (stage %d of %d)" % [summary.market_name, summary.stage_number, summary.stage_count]
	_summary_title.add_theme_color_override("font_color", Color(0.5, 0.95, 0.5) if summary.succeeded() else Color(1.0, 0.5, 0.45))
	var lines := PackedStringArray()
	lines.append(summary.reason)
	lines.append("Profit $%d of $%d target. Cash now: $%d." % [summary.profit, summary.target, summary.cash_end])
	lines.append("Sales $%d + scrap $%d + bonuses $%d − tools & time $%d − auctions $%d − penalties $%d = $%d" % [
		summary.sales, summary.scrap, summary.bonuses, summary.tool_purchases + summary.allowance_purchases, summary.acquisition_costs, summary.penalties, summary.profit])
	lines.append("Specimens: %d (%d correct, %d fakes certified, %d real ones rejected). Tests: %d." % [
		summary.specimens_classified, summary.correct, summary.false_certifications, summary.false_rejections, summary.tests_performed])
	if summary.specimens_damaged > 0:
		lines.append("Damaged: %d specimen(s), %d destroyed. Value lost on real rocks: $%d." % [
			summary.specimens_damaged, summary.specimens_destroyed, summary.damage_value_lost])
	lines.append("Research earned: %d (kept forever). Reputation %+d." % [summary.research_earned, summary.reputation_delta])
	if not summary.discovered_materials.is_empty():
		lines.append("New materials: %s" % ", ".join(summary.discovered_materials))
	var more := not summary.ends_run
	if more:
		var next := session.run_definition.stages[session.stage_index + 1]
		lines.append("")
		if session.uses_milestones():
			lines.append("Next: %s. Reach $%d total run profit (you have $%d). Your cash comes with you; allowance resets." % [next.label(), next.target(), session.run_profit()])
		else:
			lines.append("Next: %s. Target $%d. Your cash comes with you; allowance resets." % [next.label(), next.target()])
	_summary_text.text = "\n".join(lines)
	_refresh_perk_offer()
	_next_stage_button.visible = more
	_play_again_button.visible = not more
	# The reveal of the last specimen shows first; the summary follows after Continue.
	if not _reveal_panel.visible:
		_show_overlay(_summary_panel)


func _refresh_perk_offer() -> void:
	for child in _perk_row.get_children():
		_perk_row.remove_child(child)
		child.queue_free()
	var offer := session.perk_offer_views()
	_perk_box.visible = not offer.is_empty()
	for v in offer:
		var b := Button.new()
		b.name = "Perk_%s" % v.perk_id
		b.custom_minimum_size = Vector2(280, 150)
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		var text := "%s\n[%s · %s]\n%s" % [v.display_name, v.rarity, v.playstyle, v.description]
		if not v.downside.is_empty():
			text += "\nBut: " + v.downside
		b.text = text
		b.pressed.connect(_on_choose_perk.bind(v.perk_id))
		_perk_row.add_child(b)
		b.pivot_offset = b.custom_minimum_size / 2.0
		b.scale = Vector2(0.7, 0.7)
		create_tween().tween_property(b, "scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT).set_delay(0.08 * _perk_row.get_child_count())
	_next_stage_button.disabled = not offer.is_empty()


func _on_choose_perk(perk_id: StringName) -> void:
	var r := session.choose_perk(perk_id)
	if not r.ok:
		_set_status(r.message)


func _on_perk_chosen(view: PerkView) -> void:
	sfx.play(&"perk")
	_refresh_perk_offer()
	_set_status("Perk chosen: %s." % view.display_name)


func _on_run_ended(run_summary: RunSummary) -> void:
	# GDD §16.3 #10-11: run completion / run failure.
	_summary_title.text = ("RUN COMPLETE! " if run_summary.completed else "RUN OVER. ") + _summary_title.text
	_summary_title.add_theme_color_override("font_color", UiTheme.GOLD if run_summary.completed else UiTheme.BAD)
	var lines := PackedStringArray([_summary_text.text, ""])
	lines.append("RUN %s: %d of %d markets cleared. Run profit $%d." % [
		"COMPLETE" if run_summary.completed else "OVER", run_summary.stages_cleared, run_summary.stages_total, run_summary.total_profit])
	lines.append("Research earned this run: %d (you have %d to spend in the Workshop)." % [run_summary.research_earned, session.profile.research_points])
	lines.append("Savings: +$%d banked (total $%d)." % [run_summary.savings_banked, run_summary.savings_total])
	if not run_summary.perks.is_empty():
		lines.append("Perks this run: %s." % ", ".join(run_summary.perks))
	if run_summary.auctions_bought > 0:
		lines.append("Auctions: %d bought, net %s$%d." % [run_summary.auctions_bought, "+" if run_summary.auction_net >= 0 else "-", absi(run_summary.auction_net)])
	_summary_text.text = "\n".join(lines)


func _on_stage_started(number: int, count: int) -> void:
	_clear_clues()
	_refresh_all()
	if number > 1 and _fade != null:
		# GDD §16.4: market transition.
		_fade_label.text = "%s\nStage %d of %d" % [session.stage_label(), number, count]
		_fade.visible = true
		_fade.modulate.a = 1.0
		var tween := create_tween()
		tween.tween_interval(0.6)
		tween.tween_property(_fade, "modulate:a", 0.0, 0.6)
		tween.tween_callback(func() -> void: _fade.visible = false)
	if number > 1:
		if session.uses_milestones():
			_set_status("Stage %d of %d: %s. Reach $%d run profit: $%d more to go." % [number, count, session.stage_label(), session.stage_goal(), session.profit_target()])
		else:
			_set_status("Stage %d of %d: %s. Target $%d." % [number, count, session.stage_label(), session.profit_target()])


# --- Refresh ---------------------------------------------------------------------

func _refresh_all() -> void:
	_refresh_top_bar()
	_refresh_auctions()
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
	_market_label.text = "%s (%d/%d)" % [session.stage_label(), session.stage_number(), session.stage_count()]
	_cash_label.text = "Cash $%d" % _shown_cash
	_profit_label.text = "%s $%d / $%d" % [profit_name, profit, target]
	_profit_bar.max_value = maxi(1, target)
	create_tween().tween_property(_profit_bar, "value", float(clampi(profit, 0, target)), 0.35)
	_allowance_label.text = "Allowance %d" % session.run.allowance
	_buy_allowance_button.text = "+1 allowance ($%d)" % session.allowance_price()
	_buy_allowance_button.disabled = not session.can_buy_allowance().ok
	_samples_label.text = "Free samples %d" % (session.market.free_sample_limit - session.free_samples_used)
	_rep_label.text = "Reputation %d" % session.profile.reputation
	_research_label.text = "Research %d" % session.profile.research_points
	var names := PackedStringArray()
	for v in session.active_perk_views():
		names.append(v.display_name)
	_perks_label.text = "Perks: " + (", ".join(names) if not names.is_empty() else "none yet (clear a market to pick one)")


func _refresh_auctions() -> void:
	if _auction_list == null or session == null:
		return
	for child in _auction_list.get_children():
		child.queue_free()
	var views := session.auction_views()
	if views.is_empty():
		_label(_auction_list, "No lots today.", 18)
	for v in views:
		_auction_list.add_child(_lot_card(v))


func _lot_card(v: AuctionLotView) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.name = "Lot_%s" % v.lot_id
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.27, 0.22, 0.17)
	style.set_corner_radius_all(8)
	style.set_content_margin_all(10)
	panel.add_theme_stylebox_override("panel", style)
	var box := VBoxContainer.new()
	panel.add_child(box)
	var head := _label(box, v.public_name, 20)
	head.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var claim := _label(box, "Seller claims: %s" % v.claimed_name, 16)
	claim.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var note := _label(box, v.seller_note, 15)
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.modulate = Color(1, 1, 1, 0.65)
	var b := _button(box, "Buy for $%d (%d allowance)" % [v.price, v.allowance_cost], _on_buy_lot.bind(v.lot_id))
	b.name = "Buy"
	b.disabled = not v.can_buy
	b.tooltip_text = v.blocked_reason
	return panel


func _refresh_specimen() -> void:
	var view := session.current_view()
	_art.show_specimen(view)
	if view == null:
		_specimen_name.text = "No specimen"
		_specimen_info.text = "Get a free sample to start appraising."
		_history_label.text = ""
		return
	_specimen_name.text = view.public_name
	_specimen_info.text = "%s\nCondition %d%% (%s) · %s" % [view.public_description, roundi(view.condition * 100.0), view.condition_label,
		"Free sample" if view.acquired_from == GameEnums.AcquisitionSource.FREE_SAMPLE else "Auction"]
	_history_label.text = "Tests so far: %s" % (", ".join(view.tests_performed) if not view.tests_performed.is_empty() else "none")


func _refresh_tools() -> void:
	var views := session.tool_views()
	if _tool_cards.is_empty():
		for v in views:
			var card := ToolCard.create(v)
			card.pressed.connect(_on_tool_selected.bind(v.tool_id))
			_tool_list.add_child(card)
			_tool_cards[v.tool_id] = card
	for v in views:
		_tool_cards[v.tool_id].update_from(v)
	_refresh_tool_detail()


func _refresh_tool_detail() -> void:
	if _selected_tool == &"":
		_tool_detail.text = "Select a tool to see what it does."
		_use_tool_button.disabled = true
		_buy_copy_button.visible = false
		return
	for v in session.tool_views():
		if v.tool_id != _selected_tool:
			continue
		var lines := PackedStringArray()
		lines.append(v.display_name)
		lines.append(v.description)
		lines.append("Examines: %s. Each use: %s and %d allowance." % [", ".join(v.examines),
			"no wear" if v.wear_per_use == 0 else "%d durability" % v.wear_per_use, v.allowance_cost])
		if v.owned:
			lines.append("Uses left: %d. A new copy costs $%d and adds %d uses." % [v.uses_left, v.copy_price, v.uses_per_copy])
		var perks := PackedStringArray()
		if v.allowance_saver_chance > 0.0:
			perks.append("%d%% chance to use no allowance" % roundi(v.allowance_saver_chance * 100.0))
		if v.no_wear_chance > 0.0:
			perks.append("%d%% chance a use doesn't wear it" % roundi(v.no_wear_chance * 100.0))
		if v.peek_chance > 0.0:
			perks.append("%d%% chance to see inside without damage" % roundi(v.peek_chance * 100.0))
		if v.upgrade_level > 0:
			lines.append("Upgrades: %d level(s)%s" % [v.upgrade_level, (". " + ", ".join(perks)) if not perks.is_empty() else ""])
		if v.risks_damage:
			lines.append("Risky: about %d%% chance to damage the specimen (more for fragile ones). A damaged rock sells for less, but damage can also expose what's inside." % roundi(v.damage_chance * 100.0))
		if not v.usable_now and session.has_specimen():
			lines.append("Can't use now: %s" % v.blocked_reason)
		_tool_detail.text = "\n".join(lines)
		_use_tool_button.disabled = not v.usable_now
		_use_tool_button.text = "Use %s" % v.display_name
		_buy_copy_button.visible = v.owned
		_buy_copy_button.text = "Buy a copy: $%d (+%d uses)" % [v.copy_price, v.uses_per_copy]
		_buy_copy_button.disabled = not session.can_buy_tool_copy(v.tool_id).ok


func _refresh_actions() -> void:
	var has := session.has_specimen()
	var over := session.is_over()
	_sample_button.disabled = not session.can_acquire_free_sample().ok
	_rock_button.disabled = not has or over
	_fake_button.disabled = not has or over
	_leave_button.visible = session.target_reached_once and not over
	_leave_button.disabled = not session.can_leave().ok
	_close_button.visible = not over and not _leave_button.visible
	_close_button.disabled = not session.can_close_market().ok
	if not session.can_close_market().ok:
		_confirm_close = false
		_close_button.text = "Close market"


# --- Overlays --------------------------------------------------------------------

## Money updates (GDD §16.4): the cash counter rolls to the new value and
## flashes green or red.
func _on_cash_changed(cash: int) -> void:
	var delta := cash - _last_cash
	_last_cash = cash
	if delta == 0:
		return
	_cash_label.add_theme_color_override("font_color", UiTheme.GOOD if delta > 0 else UiTheme.BAD)
	var tween := create_tween()
	tween.tween_method(func(v: float) -> void:
		_shown_cash = roundi(v)
		_cash_label.text = "Cash $%d" % _shown_cash, float(_shown_cash), float(cash), 0.4)
	tween.tween_callback(func() -> void:
		_shown_cash = cash
		_cash_label.text = "Cash $%d" % cash
		_cash_label.remove_theme_color_override("font_color"))
	_refresh_top_bar()


func _pop(panel: Control) -> void:
	panel.pivot_offset = panel.size / 2.0
	panel.scale = Vector2(0.85, 0.85)
	create_tween().tween_property(panel, "scale", Vector2.ONE, 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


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
	_reveal_panel.visible = false
	if session.is_over():
		_show_overlay(_summary_panel)
		return
	_dimmer.visible = false
	_summary_panel.visible = false
	_clear_clues()
	_refresh_all()


func _clear_clues() -> void:
	for c in _clue_box.get_children():
		c.queue_free()


func _set_status(text: String) -> void:
	_status.text = text

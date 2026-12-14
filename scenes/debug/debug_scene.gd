extends Control
## DEVELOPER debug scene (Phases 1-4). Not player UI.
## Shows boot status, lets you spawn a specimen instance (public view only by
## default) and save/load the permanent profile. Hidden specimen data is only
## shown when the developer explicitly ticks "Reveal hidden data", and that
## toggle does not exist in release builds (GDD §4.3 / §26).

var _rng := RandomNumberGenerator.new()
var _factory: SpecimenFactory
var _streams: RngStreams
var _generator: SpecimenGenerator
var _seed_label: Label
var _current: SpecimenInstance
var _engine: EvidenceEngine
var _exam_service: ExaminationService
var _run: RunState
var _run_label: Label
var _tools_box: VBoxContainer
var _unlock_all: CheckBox
var _exam_status: Label
var _classifier: ClassificationService
## Scratch copy of the profile for the test run, so debug classifications
## never change your real saved progress.
var _scratch_profile: PlayerProfile
var _reveal_label: RichTextLabel

var _status_label: RichTextLabel
var _definition_list: ItemList
var _specimen_label: RichTextLabel
var _hidden_toggle: CheckBox
var _profile_label: RichTextLabel
var _save_status: Label
var _definition_ids: Array[StringName] = []


func _ready() -> void:
	_rng.randomize()
	_factory = SpecimenFactory.new(_rng, "DBG")
	_engine = EvidenceEngine.new(Content.get_registry().materials)
	_build_ui()
	_new_seed(_rng.randi())
	SaveManager.profile_changed.connect(_refresh_profile)
	_refresh_status()
	_refresh_profile()
	_refresh_specimen()


func _build_ui() -> void:
	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	for side: String in ["margin_left", "margin_right", "margin_top", "margin_bottom"]:
		margin.add_theme_constant_override(side, 24)
	add_child(margin)

	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 12)
	margin.add_child(root)

	var title := Label.new()
	title.text = "ROCK OR FAKE: developer debug scene (Phase 1 foundation, not the game UI)"
	title.add_theme_font_size_override("font_size", 28)
	root.add_child(title)

	_status_label = _make_rich(80)
	root.add_child(_status_label)

	var columns := HBoxContainer.new()
	columns.size_flags_vertical = Control.SIZE_EXPAND_FILL
	columns.add_theme_constant_override("separation", 24)
	root.add_child(columns)

	# Column 1: definitions
	var col1 := _make_column(columns, "Specimen definitions (developer list)")
	_definition_list = ItemList.new()
	_definition_list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col1.add_child(_definition_list)
	var spawn_selected := Button.new()
	spawn_selected.text = "Create instance of selected"
	spawn_selected.pressed.connect(_on_spawn_selected)
	col1.add_child(spawn_selected)
	var gen_heading := Label.new()
	gen_heading.text = "Flea Market generation (real weighted pools)"
	col1.add_child(gen_heading)
	_seed_label = Label.new()
	col1.add_child(_seed_label)
	_add_button(col1, "Generate free sample", func() -> void: _show_generated(false))
	_add_button(col1, "Generate auction lot", func() -> void: _show_generated(true))
	_add_button(col1, "New run seed", func() -> void: _new_seed(_rng.randi()))

	# Column 2: specimen
	var col2 := _make_column(columns, "Specimen on the table (public view)")
	_specimen_label = _make_rich(0)
	_specimen_label.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col2.add_child(_specimen_label)
	_run_label = Label.new()
	col2.add_child(_run_label)
	var tools_heading := Label.new()
	tools_heading.text = "Examine with (test run: $100, 20 allowance):"
	col2.add_child(tools_heading)
	_tools_box = VBoxContainer.new()
	col2.add_child(_tools_box)
	_unlock_all = CheckBox.new()
	_unlock_all.text = "Debug: unlock every tool in this test run"
	_unlock_all.toggled.connect(func(_on: bool) -> void: _reset_run())
	col2.add_child(_unlock_all)
	_exam_status = Label.new()
	_exam_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col2.add_child(_exam_status)
	var decide := HBoxContainer.new()
	col2.add_child(decide)
	_add_button(decide, "CERTIFY AS ROCK", func() -> void: _on_classify(GameEnums.Classification.ROCK))
	_add_button(decide, "REJECT AS FAKE", func() -> void: _on_classify(GameEnums.Classification.FAKE))
	_reveal_label = _make_rich(90)
	col2.add_child(_reveal_label)
	if OS.is_debug_build():
		_hidden_toggle = CheckBox.new()
		_hidden_toggle.text = "Reveal hidden data (DEVELOPER ONLY)"
		_hidden_toggle.toggled.connect(func(_on: bool) -> void: _refresh_specimen())
		col2.add_child(_hidden_toggle)

	# Column 3: profile
	var col3 := _make_column(columns, "Permanent profile")
	_profile_label = _make_rich(0)
	_profile_label.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col3.add_child(_profile_label)
	var buttons := HFlowContainer.new()
	col3.add_child(buttons)
	_add_button(buttons, "+5 research (debug)", func() -> void:
		SaveManager.profile.add_research_points(5)
		SaveManager.notify_changed())
	_add_button(buttons, "Save", func() -> void:
		var err := SaveManager.save_profile()
		_save_status.text = "Saved." if err == OK else "Save failed: %s" % error_string(err))
	_add_button(buttons, "Load", func() -> void:
		SaveManager.load_profile()
		_save_status.text = "Loaded. Warnings: %d" % SaveManager.last_warnings.size())
	_add_button(buttons, "Reset profile", func() -> void:
		SaveManager.reset_profile()
		_save_status.text = "Profile reset to defaults (file deleted).")
	_save_status = Label.new()
	col3.add_child(_save_status)

	var registry := Content.get_registry()
	_definition_ids.assign(registry.specimens.keys())
	_definition_ids.sort()
	for def_id in _definition_ids:
		_definition_list.add_item(String(def_id))


func _make_column(parent: Control, heading: String) -> VBoxContainer:
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(col)
	var label := Label.new()
	label.text = heading
	label.add_theme_font_size_override("font_size", 20)
	col.add_child(label)
	return col


func _make_rich(min_height: int) -> RichTextLabel:
	var label := RichTextLabel.new()
	label.bbcode_enabled = true
	label.fit_content = min_height > 0
	label.custom_minimum_size = Vector2(0, min_height)
	label.selection_enabled = true
	return label


func _add_button(parent: Control, text: String, action: Callable) -> void:
	var button := Button.new()
	button.text = text
	button.pressed.connect(action)
	parent.add_child(button)


func _on_spawn_selected() -> void:
	var selected := _definition_list.get_selected_items()
	if selected.is_empty():
		return
	_spawn(_definition_ids[selected[0]])


func _new_seed(seed_value: int) -> void:
	_streams = RngStreams.new(seed_value)
	_generator = SpecimenGenerator.new(_streams, "RUN")
	_seed_label.text = "Run seed: %d (same seed = same specimens)" % seed_value
	_reset_run()


## Fresh $100 / 20-allowance test run using the profile's owned tools.
func _reset_run() -> void:
	var tools: Array[String] = SaveManager.profile.owned_tools.duplicate()
	if _unlock_all.button_pressed:
		tools.clear()
		for tool_id: StringName in Content.get_registry().tools:
			tools.append(String(tool_id))
	_run = RunState.new(_streams.master_seed, 100, 20, tools)
	_scratch_profile = SaveManager.profile.clone()
	var registry := Content.get_registry()
	_classifier = ClassificationService.new(EconomyService.new(), registry.progression_rules, registry.reveal_lines)
	if _reveal_label != null:
		_reveal_label.text = ""
	_exam_service = ExaminationService.new(Content.get_registry().tools, _engine, EconomyService.new(),
		_streams.stream(RngStreams.OBSERVATION), DamageSystem.new(_streams.stream(RngStreams.DAMAGE)))
	_rebuild_tool_buttons()
	_refresh_run()


func _rebuild_tool_buttons() -> void:
	for child in _tools_box.get_children():
		child.queue_free()
	var tool_ids: Array = Content.get_registry().tools.keys()
	tool_ids.sort()
	for tool_id: StringName in tool_ids:
		var tool := Content.get_registry().get_tool(tool_id)
		var button := Button.new()
		var owned := _run.owns_tool(tool_id)
		button.text = "%s  (%d uses/copy, %d allowance%s)%s" % [tool.display_name, tool.uses_per_copy, tool.allowance_cost,
			", may damage" if tool.is_destructive() else "", "" if owned else "  [locked]"]
		button.tooltip_text = tool.description
		button.disabled = not owned
		button.pressed.connect(_on_examine.bind(tool_id))
		_tools_box.add_child(button)


func _on_examine(tool_id: StringName) -> void:
	var result := _exam_service.examine(_run, _current, tool_id)
	if result.ok:
		var clues: Array = result.data["clues"]
		_exam_status.text = "Test done (-%d wear, -%d allowance). %d new clue(s)." % [
			result.data["wear"], result.data["allowance_cost"], clues.size()]
	else:
		_exam_status.text = "Can't: %s (%s)" % [result.message, result.error_code]
	_refresh_run()
	_refresh_specimen()


func _on_classify(decision: GameEnums.Classification) -> void:
	var market := Content.get_registry().get_market(&"flea_market")
	var result := _classifier.classify(_run, _scratch_profile, market, _current, decision)
	if not result.ok:
		_reveal_label.text = "Can't: %s (%s)" % [result.message, result.error_code]
		return
	var reveal: RevealResult = result.data["reveal"]
	var colour := "green" if reveal.is_correct() else "red"
	_reveal_label.text = "[b][color=%s]%s[/color][/b]: it was [b]%s[/b] (%s).\n%s\nCash %+d · Reputation %+d · Research %+d%s" % [
		colour, GameEnums.outcome_name(reveal.outcome).replace("_", " "), reveal.display_name, reveal.material_name,
		reveal.flavor, reveal.cash_delta, reveal.reputation_delta, reveal.research_delta,
		" · NEW MATERIAL!" if reveal.first_discovery else ""]
	_refresh_run()
	_refresh_specimen()


func _refresh_run() -> void:
	_run_label.text = "Cash: $%d · Allowance: %d · Tests: %d · Market profit (ledger): $%d · Test-run research: %d, reputation: %d" % [
		_run.cash, _run.allowance, _run.tests_performed, _run.ledger.profit(),
		_scratch_profile.research_points, _scratch_profile.reputation]


func _show_generated(auction: bool) -> void:
	var market := Content.get_registry().get_market(&"flea_market")
	if market == null:
		return
	if auction:
		_current = _generator.generate_auction_lot(market)
	else:
		_current = _generator.generate_free_sample(market)
		if _current != null:
			_current.set_acquisition(GameEnums.AcquisitionSource.FREE_SAMPLE, 0)
			_current.transition_to(GameEnums.SpecimenState.AVAILABLE)
	_exam_status.text = ""
	_reveal_label.text = ""
	_refresh_specimen()


func _spawn(def_id: StringName) -> void:
	var definition := Content.get_registry().get_specimen(def_id)
	if definition == null:
		return
	_current = _factory.create(definition)
	var flea := Content.get_registry().get_market(&"flea_market")
	if flea != null:
		_current.attach_evidence(SpecimenGenerator.material_prior(flea.free_pool))
	_current.set_acquisition(GameEnums.AcquisitionSource.FREE_SAMPLE, 0)
	_current.transition_to(GameEnums.SpecimenState.AVAILABLE)
	_refresh_specimen()


func _refresh_status() -> void:
	var status := GameManager.boot_status()
	var registry := Content.get_registry()
	var content_errors: PackedStringArray = status["content_errors"]
	var save_warnings: PackedStringArray = status["save_warnings"]
	var lines := PackedStringArray()
	lines.append("Engine %s · game %s · content: %s · %d specimens, %d materials, %d tools, %d markets" % [
		status["engine"], status["game_version"],
		"[color=green]valid[/color]" if status["content_valid"] else "[color=red]%d errors[/color]" % content_errors.size(),
		registry.specimens.size(), registry.materials.size(), registry.tools.size(), registry.markets.size()])
	for e in content_errors:
		lines.append("[color=red]content: %s[/color]" % e)
	for w in save_warnings:
		lines.append("[color=yellow]save: %s[/color]" % w)
	_status_label.text = "\n".join(lines)


func _refresh_specimen() -> void:
	if _current == null:
		_specimen_label.text = "No specimen yet. Create one from the list."
		return
	var view := SpecimenView.from_instance(_current)
	var lines := PackedStringArray()
	lines.append("[b]%s[/b]  (%s)" % [view.public_name, view.specimen_id])
	lines.append(view.public_description)
	lines.append("Visual variant: %s" % view.visual_variant)
	lines.append("Condition: %d%%" % roundi(view.condition * 100.0))
	lines.append("Source: %s · State: %s" % [GameEnums.source_name(view.acquired_from), GameEnums.state_name(view.state)])
	if view.clues.is_empty():
		lines.append("Clues: none yet")
	else:
		lines.append("Tests: %s" % ", ".join(view.tests_performed))
		lines.append("[b]Clues:[/b]")
		for clue in view.clues:
			lines.append("  • %s" % clue)
	if _hidden_toggle != null and _hidden_toggle.button_pressed:
		lines.append("")
		lines.append("[color=orange][b]DEVELOPER: hidden data[/b][/color]")
		lines.append("[color=orange]Identity: %s · Material: %s · Definition: %s[/color]" % [
			GameEnums.identity_name(_current.hidden_identity()), _current.hidden_material().display_name,
			_current.hidden_definition().id])
		lines.append("[color=orange]Rolled value: $%d[/color]" % _current.hidden_rolled_value())
		if _current.hidden_evidence() != null:
			var post := _engine.posterior(_current.hidden_evidence())
			var ranked: Array = post.keys()
			ranked.sort_custom(func(a: StringName, b: StringName) -> bool: return post[a] > post[b])
			var top := PackedStringArray()
			for i in mini(3, ranked.size()):
				top.append("%s %.0f%%" % [ranked[i], post[ranked[i]] * 100.0])
			lines.append("[color=orange]Hidden P(REAL): %.0f%% · top materials: %s[/color]" % [
				_engine.probability_real(_current.hidden_evidence()) * 100.0, ", ".join(top)])
		var flea := Content.get_registry().get_market(&"flea_market")
		if flea != null:
			lines.append("[color=orange]Flea prior P(REAL): free %.2f · auction %.2f[/color]" % [
				SpecimenGenerator.identity_prior(flea.free_pool), SpecimenGenerator.identity_prior(flea.auction_pool)])
		for prop_id: StringName in _current.hidden_property_ids():
			lines.append("[color=orange]  %s = %s[/color]" % [prop_id, str(_current.hidden_property(prop_id))])
	_specimen_label.text = "\n".join(lines)


func _refresh_profile() -> void:
	var p := SaveManager.profile
	var lines := PackedStringArray()
	lines.append("Save file: %s%s" % [SaveManager.save_path(), "  [color=red](READ-ONLY: newer version)[/color]" if SaveManager.is_read_only() else ""])
	lines.append("Research points: %d" % p.research_points)
	lines.append("Reputation: %d" % p.reputation)
	lines.append("Owned tools: %s" % ", ".join(p.owned_tools))
	lines.append("Unlocked markets: %s" % ", ".join(p.unlocked_markets))
	lines.append("Discovered materials: %d" % p.discovered_materials.size())
	_profile_label.text = "\n".join(lines)

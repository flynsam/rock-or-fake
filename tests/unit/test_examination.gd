extends GutTest
## Phase 3: examination rules, costs, history and clues (GDD §21 Phase 3, §25).

var reg: ContentRegistry
var flea: MarketDefinition
var engine: EvidenceEngine


func before_all() -> void:
	reg = ContentRegistry.new()
	reg.load_from(ContentRegistry.DEFAULT_ROOT)
	flea = reg.get_market(&"flea_market")
	engine = EvidenceEngine.new(reg.materials)


func _all_tools() -> Array[String]:
	var ids: Array[String] = []
	for k: StringName in reg.tools:
		ids.append(String(k))
	return ids


func _run(cash: int = 1000, allowance: int = 100, tools: Array[String] = []) -> RunState:
	return RunState.new(1, cash, allowance, tools if not tools.is_empty() else _all_tools())


func _service(seed_value: int = 1) -> ExaminationService:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	return ExaminationService.new(reg.tools, engine, EconomyService.new(), rng)


func _on_table(def_id: StringName, gen_seed: int = 1) -> SpecimenInstance:
	# A specific definition, with the Flea Market prior attached as the generator would.
	var factory := SpecimenFactory.new(RngStreams.new(gen_seed).stream(RngStreams.GENERATION))
	var inst := factory.create(reg.get_specimen(def_id))
	inst.attach_evidence(SpecimenGenerator.material_prior(flea.free_pool))
	inst.set_acquisition(GameEnums.AcquisitionSource.FREE_SAMPLE, 0)
	inst.transition_to(GameEnums.SpecimenState.AVAILABLE)
	return inst


func test_examination_costs_allowance_and_durability_never_cash() -> void:
	var run := _run(100, 20)
	run.track_durability = true
	run.tool_stock = {"uv_flashlight": 2}
	var inst := _on_table(&"real_quartz_cluster")
	var r := _service().examine(run, inst, &"uv_flashlight")
	assert_true(r.ok, r.message)
	assert_eq(run.cash, 100, "D16: no cash per use")
	assert_eq(run.allowance, 19)
	assert_eq(run.tests_performed, 1)
	assert_eq(run.ledger.entries.size(), 0)
	assert_eq(run.uses_left(&"uv_flashlight"), 1)
	assert_eq(r.data["wear"], 1)
	assert_eq(inst.state(), GameEnums.SpecimenState.AVAILABLE)


func test_worn_out_tool_is_blocked_but_debt_is_not() -> void:
	var run := _run(-50, 20)
	run.track_durability = true
	run.tool_stock = {"uv_flashlight": 1}
	assert_true(_service().examine(run, _on_table(&"real_quartz_cluster"), &"uv_flashlight").ok, "usable in debt")
	assert_eq(_service().validate(run, _on_table(&"real_quartz_cluster", 2), &"uv_flashlight").error_code, &"worn_out")


func test_free_tool_creates_no_ledger_entry_but_uses_allowance() -> void:
	var run := _run(100, 20)
	var free_tool := ContentFixtures.tool(&"free_probe", reg.properties[&"hardness"])
	var tools := reg.tools.duplicate()
	tools[&"free_probe"] = free_tool
	var rng := RandomNumberGenerator.new()
	var service := ExaminationService.new(tools, engine, EconomyService.new(), rng)
	run.owned_tools.append("free_probe")
	assert_true(service.examine(run, _on_table(&"real_quartz_cluster"), &"free_probe").ok)
	assert_eq(run.cash, 100)
	assert_eq(run.allowance, 19)
	assert_eq(run.ledger.entries.size(), 0)


func test_every_tool_examines_its_intended_properties() -> void:
	for tool_id: StringName in reg.tools:
		var tool := reg.get_tool(tool_id)
		var inst := _on_table(&"real_quartz_cluster")
		var r := _service().examine(_run(), inst, tool_id)
		assert_true(r.ok, "%s: %s" % [tool_id, r.message])
		var observed: Array[StringName] = []
		for o in inst.examination_history[0].observations:
			observed.append(o.property_id)
		for m in tool.measurements:
			if m.requires_damage:
				assert_false(observed.has(m.property_id()), "%s: damage-only %s not observed without damage" % [tool_id, m.property_id()])
			else:
				assert_true(observed.has(m.property_id()), "%s measures %s" % [tool_id, m.property_id()])


func test_results_reflect_actual_properties() -> void:
	# Exact tools: observed value equals the hidden property; noisy tools stay near it.
	var gen := SpecimenGenerator.new(RngStreams.new(3))
	var service := _service(4)
	for i in 300:
		var inst := gen.generate_free_sample(flea)
		inst.transition_to(GameEnums.SpecimenState.AVAILABLE)
		var run := _run()
		for tool_id: StringName in [&"magnifier", &"uv_flashlight", &"magnet", &"blade", &"screwdriver", &"hammer"]:
			assert_true(service.examine(run, inst, tool_id).ok)
		for record in inst.examination_history:
			for o in record.observations:
				var truth: Variant = inst.hidden_property(o.property_id)
				if o.measurement.property.kind == GameEnums.PropertyKind.NUMBER:
					var bound := 5.0 * o.measurement.noise_sd + o.measurement.resolution
					assert_almost_eq(float(o.observed_value), float(truth), bound)
				else:
					assert_eq(o.observed_value, truth)
				assert_eq(o.measurement.bin_for(o.observed_value).clue_id, o.clue_id)


func _worn_run() -> RunState:
	var run := _run()
	run.track_durability = true
	run.tool_stock = {"uv_flashlight": 0}
	return run


func test_invalid_tool_usage_is_rejected_without_side_effects() -> void:
	var inst := _on_table(&"real_quartz_cluster")
	var service := _service()
	var cases := {
		&"unknown_tool": [_run(), &"laser_of_truth"],
		&"tool_not_owned": [_run(1000, 100, ["screwdriver"] as Array[String]), &"magnifier"],
		&"worn_out": [_worn_run(), &"uv_flashlight"],
		&"insufficient_allowance": [_run(1000, 0), &"screwdriver"],
	}
	for code: StringName in cases:
		var run: RunState = cases[code][0]
		var cash_before := run.cash
		var allowance_before := run.allowance
		var r := service.examine(run, inst, cases[code][1])
		assert_false(r.ok)
		assert_eq(r.error_code, code)
		assert_eq(run.cash, cash_before)
		assert_eq(run.allowance, allowance_before)
		assert_eq(run.ledger.entries.size(), 0)
	assert_eq(inst.examination_history.size(), 0)


func test_cannot_examine_unavailable_finalised_or_destroyed_specimens() -> void:
	var service := _service()
	var listed := SpecimenGenerator.new(RngStreams.new(1)).generate_auction_lot(flea)
	assert_eq(service.examine(_run(), listed, &"magnet").error_code, &"cannot_examine", "auction lot not on the table yet")
	var done := _on_table(&"real_quartz_cluster")
	done.record_classification(GameEnums.Classification.ROCK)
	assert_eq(service.examine(_run(), done, &"magnet").error_code, &"cannot_examine")
	var broken := _on_table(&"real_quartz_cluster")
	broken.reduce_condition(1.0)
	assert_eq(service.examine(_run(), broken, &"magnet").error_code, &"specimen_destroyed")
	var orphan := SpecimenFactory.new(RandomNumberGenerator.new()).create(reg.get_specimen(&"real_quartz_cluster"))
	orphan.transition_to(GameEnums.SpecimenState.AVAILABLE)
	assert_eq(service.examine(_run(), orphan, &"magnet").error_code, &"no_evidence_context")
	assert_eq(service.examine(_run(), null, &"magnet").error_code, &"no_specimen")


func test_repeating_same_tool_is_blocked_until_specimen_changes() -> void:
	var run := _run()
	var inst := _on_table(&"real_quartz_cluster")
	var service := _service()
	assert_true(service.examine(run, inst, &"screwdriver").ok)
	var again := service.examine(run, inst, &"screwdriver")
	assert_false(again.ok)
	assert_eq(again.error_code, &"repeat_test")
	assert_eq(run.tests_performed, 1, "blocked repeat costs nothing")
	inst.reduce_condition(0.2) # specimen changed (e.g. later damage)
	assert_true(service.examine(run, inst, &"screwdriver").ok, "changed specimen may be re-tested")


func test_history_is_ordered_and_preserved() -> void:
	var run := _run()
	var inst := _on_table(&"fake_resin_calcite")
	var service := _service()
	var order: Array[StringName] = [&"magnifier", &"nail", &"uv_flashlight", &"hammer"]
	for t in order:
		assert_true(service.examine(run, inst, t).ok)
	assert_eq(inst.examination_history.size(), 4)
	for i in order.size():
		assert_eq(inst.examination_history[i].sequence, i + 1)
		assert_eq(inst.examination_history[i].tool_id, order[i])
	var view := SpecimenView.from_instance(inst)
	assert_eq(view.tests_performed.size(), 4)
	assert_eq(view.tests_performed[0], reg.get_tool(&"magnifier").display_name)
	assert_eq(view.clues.size(), 4)


func test_result_payload_is_player_safe() -> void:
	var r := _service().examine(_run(), _on_table(&"fake_plastic_quartz"), &"magnifier")
	assert_eq(r.data.keys().size(), 8)
	for key: String in ["clues", "wear", "allowance_cost", "damaged", "damage", "allowance_saved", "no_wear", "peeked"]:
		assert_true(r.data.has(key))
	var clues: Array = r.data["clues"]
	assert_eq(clues.size(), 1)
	var clue: Clue = clues[0]
	var names := []
	for p: Dictionary in clue.get_property_list():
		names.append(p["name"])
	for forbidden: String in ["observed_value", "evidence_strength", "identity", "material", "information"]:
		assert_false(names.has(forbidden))


func test_clues_never_state_or_name_the_answer() -> void:
	var words := ContentRegistry.FORBIDDEN_CLUE_WORDS
	for t: ToolDefinition in reg.tools.values():
		for m in t.measurements:
			for b in m.clue_bins:
				var lower := b.text.to_lower()
				for w in words:
					assert_false((" %s " % lower.replace(".", " ")).contains(" %s " % w), "%s: %s" % [b.clue_id, b.text])
				for mat: MaterialDefinition in reg.materials.values():
					assert_false(lower.contains(mat.display_name.to_lower()), "%s names %s" % [b.clue_id, mat.display_name])


func test_view_never_exposes_probability() -> void:
	var inst := _on_table(&"real_pyrite_nugget")
	_service().examine(_run(), inst, &"magnet")
	var text := JSON.stringify(SpecimenView.from_instance(inst).to_dictionary()).to_lower()
	for leak: String in ["probability", "posterior", "pyrite", "real_", "strength", "%"]:
		assert_false(text.contains(leak), "view leaks '%s'" % leak)

extends GutTest
## Phase 7: per-tool upgrade trees (one mastery path per tool since Phase 12b), EffectiveTool, Workshop and Savings
## (U1-U3; Sam 2026-12-13: "as we upgrade the tools the output is more reliable").

var reg: ContentRegistry
var flea: MarketDefinition
var engine: EvidenceEngine
var prior: Dictionary[StringName, float]


func before_all() -> void:
	reg = ContentRegistry.new()
	reg.load_from(ContentRegistry.DEFAULT_ROOT)
	flea = reg.get_market(&"flea_market")
	engine = EvidenceEngine.new(reg.materials)
	prior = SpecimenGenerator.material_prior(flea.free_pool)


func _rng(seed_value: int) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = seed_value
	return r


func _all_tools() -> Array[String]:
	var ids: Array[String] = []
	for k: StringName in reg.tools:
		ids.append(String(k))
	return ids


func _maxed(tool: ToolDefinition) -> Dictionary[StringName, int]:
	var levels: Dictionary[StringName, int] = {}
	for a in tool.upgrades:
		levels[a.id] = a.max_level
	return levels


func _run_with(levels: Dictionary = {}) -> RunState:
	var run := RunState.new(1, 100000, 100000, _all_tools())
	run.tool_levels = levels
	return run


func _service(seed_value: int = 1) -> ExaminationService:
	return ExaminationService.new(reg.tools, engine, EconomyService.new(), _rng(seed_value),
		DamageSystem.new(_rng(seed_value + 1)), _rng(seed_value + 2))


func _on_table(def_id: StringName, gen_seed: int = 1) -> SpecimenInstance:
	var factory := SpecimenFactory.new(RngStreams.new(gen_seed).stream(RngStreams.GENERATION))
	var inst := factory.create(reg.get_specimen(def_id))
	inst.attach_evidence(prior)
	inst.set_acquisition(GameEnums.AcquisitionSource.FREE_SAMPLE, 0)
	inst.transition_to(GameEnums.SpecimenState.AVAILABLE)
	return inst


func _profile() -> PlayerProfile:
	return PlayerProfile.create_default(reg.starting_tool_ids(), ["flea_market"])


# --- Content ---------------------------------------------------------------------

func test_every_tool_has_one_mastery_path() -> void:
	var seen := {}
	for t: ToolDefinition in reg.tools.values():
		assert_eq(t.upgrades.size(), 1, "%s: one path (Sam, 2026-12-14)" % t.id)
		assert_eq(t.upgrades[0].max_level, 5, "%s: mastery ceiling" % t.id)
		assert_eq(t.validate(), PackedStringArray())
		for a in t.upgrades:
			assert_false(seen.has(a.display_name), "attribute names are tool-specific: %s" % a.display_name)
			seen[a.display_name] = true


func test_level_costs_follow_the_curve() -> void:
	var a := reg.get_tool(&"screwdriver").get_attribute(&"screwdriver_mastery")
	var costs := []
	for l in range(1, 6):
		costs.append(a.cost_for_level(l))
	assert_eq(costs, [8, 13, 20, 33, 52], "Phase 12b: research prices")
	assert_eq(a.total_cost(), 126)
	assert_eq(a.cost_for_level(0), 0)
	assert_eq(a.cost_for_level(6), 0)


func test_content_validation_catches_bad_upgrades() -> void:
	var t := reg.get_tool(&"nail").duplicate(true) as ToolDefinition
	var bad := ToolAttribute.new()
	bad.id = &"broken"
	bad.display_name = "Broken"
	var e := UpgradeEffect.new()
	e.kind = UpgradeEffect.Kind.FINER_READOUT
	e.from_level = 9
	bad.effects.append(e)
	t.upgrades.append(bad)
	t.upgrades.append(t.upgrades[0])
	var errors := "\n".join(t.validate())
	assert_string_contains(errors, "needs a property and a measurement")
	assert_string_contains(errors, "above max level")
	assert_string_contains(errors, "duplicate upgrade attribute")


# --- EffectiveTool -------------------------------------------------------------------

func test_level_zero_matches_the_definition() -> void:
	for t: ToolDefinition in reg.tools.values():
		var e := EffectiveTool.build(t)
		assert_eq(e.copy_price, t.copy_price)
		assert_eq(e.uses_per_copy, t.uses_per_copy)
		assert_eq(e.wear_per_use, 1)
		assert_eq(e.allowance_cost, t.allowance_cost)
		assert_eq(e.allowance_saver_chance, 0.0)
		assert_eq(e.no_wear_chance, 0.0)
		assert_eq(e.peek_chance, 0.0)
		assert_almost_eq(e.damage.probability, t.damage.probability, 1e-9)
		assert_eq(e.measurements.size(), t.measurements.size())
		for i in t.measurements.size():
			assert_same(e.measurements[i], t.measurements[i], "unchanged readings share the definition's object")


func test_steadier_readings_reduce_noise() -> void:
	var sd := reg.get_tool(&"screwdriver")
	var base_noise := sd.measurements[0].noise_sd
	var levels: Dictionary[StringName, int] = {&"screwdriver_mastery": 2}
	var e := EffectiveTool.build(sd, levels)
	assert_almost_eq(e.measurements[0].noise_sd, base_noise * (1.0 - 0.20), 1e-6)
	assert_eq(sd.measurements[0].noise_sd, base_noise, "definition untouched")


func test_finer_readout_unlocks_at_milestone_and_most_detailed_wins() -> void:
	var sd := reg.get_tool(&"screwdriver")
	var hardness_bins := func(levels: Dictionary[StringName, int]) -> int:
		return EffectiveTool.build(sd, levels).measurements[0].clue_bins.size()
	assert_eq(hardness_bins.call({&"screwdriver_mastery": 2} as Dictionary[StringName, int]), 3)
	assert_eq(hardness_bins.call({&"screwdriver_mastery": 3} as Dictionary[StringName, int]), 4)
	assert_eq(hardness_bins.call({&"screwdriver_mastery": 4} as Dictionary[StringName, int]), 4)
	assert_eq(hardness_bins.call({&"screwdriver_mastery": 5} as Dictionary[StringName, int]), 5)


func test_new_reading_is_added() -> void:
	var blade := reg.get_tool(&"blade")
	var before := EffectiveTool.build(blade).measurements.size()
	assert_eq(EffectiveTool.build(blade, {&"blade_mastery": 2} as Dictionary[StringName, int]).measurements.size(), before)
	var after := EffectiveTool.build(blade, {&"blade_mastery": 3} as Dictionary[StringName, int]).measurements
	assert_eq(after.size(), before + 1)
	assert_eq(after[-1].property_id(), &"texture")


func test_gentler_tools_damage_less() -> void:
	var hammer := reg.get_tool(&"hammer")
	var e := EffectiveTool.build(hammer, {&"hammer_mastery": 3} as Dictionary[StringName, int])
	assert_almost_eq(e.damage.probability, hammer.damage.probability, 1e-6)
	assert_almost_eq(e.damage.real_severity, hammer.damage.real_severity * 0.7, 1e-6)
	assert_almost_eq(e.damage.fake_severity, hammer.damage.fake_severity * 0.7, 1e-6)
	assert_true(e.is_destructive(), "destructive tools stay destructive")
	var sd := reg.get_tool(&"screwdriver")
	var s := EffectiveTool.build(sd, {&"screwdriver_mastery": 3} as Dictionary[StringName, int])
	assert_almost_eq(s.damage.probability, sd.damage.probability * 0.76, 1e-6)


func test_levels_are_clamped() -> void:
	var e := EffectiveTool.build(reg.get_tool(&"nail"), {&"nail_mastery": 99, &"nope": 3} as Dictionary[StringName, int])
	assert_eq(e.level_of(&"nail_mastery"), 5, "mastery ceiling")
	assert_almost_eq(e.allowance_saver_chance, 0.30, 1e-6)
	assert_almost_eq(e.measurements[0].noise_sd, reg.get_tool(&"nail").measurements[0].noise_sd * 0.5, 1e-6, "noise floor: half")
	assert_eq(e.level_of(&"nope"), 0)


# --- Reliability (Sam's requirement) --------------------------------------------------

func _misread_rate(tool_id: StringName, levels: Dictionary[StringName, int], n: int) -> float:
	# How often the clue shown differs from the clue the TRUE value would give.
	var tool := EffectiveTool.build(reg.get_tool(tool_id), levels)
	var m := tool.measurements[0]
	var gen := SpecimenGenerator.new(RngStreams.new(3))
	var rng := _rng(4)
	var wrong := 0
	for i in n:
		var inst := gen.generate_free_sample(flea)
		var o := engine.observe(inst, tool.definition, m, rng, 1)
		if o.clue_id != m.bin_for(inst.hidden_property(m.property_id())).clue_id:
			wrong += 1
	return float(wrong) / n


func test_upgrading_makes_readings_more_reliable() -> void:
	for pair: Array in [[&"nail", &"nail_mastery"], [&"screwdriver", &"screwdriver_mastery"], [&"hammer", &"hammer_mastery"]]:
		var rates := []
		# Levels below the finer-readout milestone (L3), so the clue set is the
		# same and only the noise changes. Finer readouts are covered by
		# test_upgraded_tools_call_more_specimens_correctly.
		for level in [0, 1, 2]:
			rates.append(_misread_rate(pair[0], {pair[1]: level} as Dictionary[StringName, int], 4000))
		assert_gt(rates[0], rates[1], "%s L0 > L1: %s" % [pair[0], rates])
		assert_gt(rates[1], rates[2], "%s L1 > L2: %s" % [pair[0], rates])


func _call_accuracy(tool_id: StringName, levels: Dictionary, n: int) -> float:
	var gen := SpecimenGenerator.new(RngStreams.new(8))
	var service := _service(9)
	var correct := 0
	for i in n:
		var inst := gen.generate_free_sample(flea)
		inst.transition_to(GameEnums.SpecimenState.AVAILABLE)
		service.examine(_run_with(levels), inst, tool_id)
		var said_real := engine.probability_real(inst.hidden_evidence()) > 0.5
		if said_real == (inst.hidden_identity() == GameEnums.Identity.REAL):
			correct += 1
	return float(correct) / n


func test_upgraded_tools_call_more_specimens_correctly() -> void:
	var sd := [_call_accuracy(&"screwdriver", {}, 3000),
		_call_accuracy(&"screwdriver", {"screwdriver/screwdriver_mastery": 5}, 3000)]
	# +1 point, not +2: since the engine also reads chips (2026-12-14), the
	# unupgraded screwdriver already gets more out of each test.
	assert_gt(sd[1], sd[0] + 0.01, "screwdriver: %s" % [sd])
	var nail := [_call_accuracy(&"nail", {}, 3000), _call_accuracy(&"nail", {"nail/nail_mastery": 5}, 3000)]
	assert_gt(nail[1], nail[0] + 0.02, "nail: %s" % [nail])
	gut.p("Call accuracy from one test: screwdriver %s, nail %s" % [sd, nail])


func test_engine_stays_calibrated_with_maxed_tools() -> void:
	var levels := {}
	for t: ToolDefinition in reg.tools.values():
		for a in t.upgrades:
			levels[PlayerProfile.level_key(String(t.id), String(a.id))] = a.max_level
	var gen := SpecimenGenerator.new(RngStreams.new(77))
	var service := _service(78)
	var buckets := 5
	var count := [0, 0, 0, 0, 0]
	var real := [0, 0, 0, 0, 0]
	var sum_p := [0.0, 0.0, 0.0, 0.0, 0.0]
	var sets: Array = [[&"screwdriver"], [&"nail", &"hammer"], [&"blade"], [&"hammer", &"screwdriver"]]
	for i in 5000:
		var inst := gen.generate_free_sample(flea)
		inst.transition_to(GameEnums.SpecimenState.AVAILABLE)
		for t: StringName in sets[i % sets.size()]:
			service.examine(_run_with(levels), inst, t)
		var p := engine.probability_real(inst.hidden_evidence())
		var b := mini(int(p * buckets), buckets - 1)
		count[b] += 1
		sum_p[b] += p
		if inst.hidden_identity() == GameEnums.Identity.REAL:
			real[b] += 1
	for b in buckets:
		if count[b] < 200:
			continue
		assert_almost_eq(float(real[b]) / count[b], sum_p[b] / count[b], 0.05, "bucket %d (n=%d)" % [b, count[b]])


func test_no_maxed_tool_removes_all_doubt() -> void:
	# Guardrail from the proposal: even at max level, every tool has an outcome
	# that leaves P(REAL) well away from certain.
	for t: ToolDefinition in reg.tools.values():
		if t.upgrades.is_empty():
			continue
		var e := EffectiveTool.build(t, _maxed(t))
		var ambiguous := false
		for m in e.measurements:
			for bin_index in m.clue_bins.size():
				var state := EvidenceState.new(prior)
				var o := Observation.new()
				o.measurement = m
				o.bin_index = bin_index
				o.evidence_group = m.property.evidence_group
				engine.record(state, o)
				var p := engine.probability_real(state)
				if p > 0.15 and p < 0.85:
					ambiguous = true
		assert_true(ambiguous, "maxed %s still leaves doubt" % t.id)


# --- Examination with upgrades ----------------------------------------------------------

func test_allowance_saver_and_no_wear_match_their_chance() -> void:
	var service := _service(10)
	var levels := {"nail/nail_mastery": 3}
	var saved := 0
	var free := 0
	var n := 2000
	for i in n:
		var run := _run_with(levels)
		run.track_durability = true
		run.tool_stock = {"nail": 5}
		var r := service.examine(run, _on_table(&"real_quartz_cluster", i), &"nail")
		assert_true(r.ok)
		if r.data["allowance_saved"]:
			saved += 1
			assert_eq(run.allowance, 100000)
		if r.data["no_wear"]:
			free += 1
			assert_eq(run.uses_left(&"nail"), 5, "no wear this time")
		else:
			assert_eq(run.uses_left(&"nail"), 4)
	assert_almost_eq(float(saved) / n, 0.18, 0.04)
	assert_almost_eq(float(free) / n, 0.24, 0.04)


func test_insufficient_allowance_still_blocks_even_with_saver() -> void:
	var run := _run_with({"nail/nail_mastery": 5})
	run.allowance = 0
	assert_eq(_service().validate(run, _on_table(&"real_quartz_cluster"), &"nail").error_code, &"insufficient_allowance")


func test_peek_reads_coating_without_damage() -> void:
	var service := _service(12)
	var levels := {"screwdriver/screwdriver_mastery": 5}
	var peeks := 0
	for i in 400:
		var inst := _on_table(&"fake_painted_pyrite", i)
		var r := service.examine(_run_with(levels), inst, &"screwdriver")
		var record: ExaminationRecord = inst.examination_history[0]
		var has_coating := false
		for o in record.observations:
			if o.property_id == &"surface_coating":
				has_coating = true
		assert_eq(has_coating, record.damaged or r.data["peeked"])
		if r.data["peeked"]:
			peeks += 1
			assert_false(record.damaged)
			assert_eq(inst.condition(), 1.0)
	assert_gt(peeks, 50)


func test_upgrade_rolls_do_not_shift_clues() -> void:
	# Upgrade rolls use their own stream: the same seed gives the same clues
	# with or without "faster" upgrades.
	var traces := []
	for levels: Dictionary in [{}, {"nail/nail_mastery": 5}]:
		var service := _service(30)
		var out := PackedStringArray()
		for i in 30:
			var r := service.examine(_run_with(levels), _on_table(&"real_hematite_lump", i), &"nail")
			for c: Clue in r.data["clues"]:
				out.append(c.text)
		traces.append(out)
	assert_eq(traces[0], traces[1])


# --- Workshop: mastery with research (D15) and Savings ------------------------------------

func test_workshop_buys_levels_with_research() -> void:
	var ws := WorkshopService.new(reg.tools)
	var p := _profile()
	p.research_points = 25
	p.savings = 500
	var r := ws.buy(p, &"screwdriver", &"screwdriver_mastery")
	assert_true(r.ok, r.message)
	assert_eq(p.research_points, 17)
	assert_eq(p.tool_level("screwdriver", "screwdriver_mastery"), 1)
	assert_true(ws.buy(p, &"screwdriver", &"screwdriver_mastery").ok)
	assert_eq(p.research_points, 4)
	var broke := ws.buy(p, &"screwdriver", &"screwdriver_mastery")
	assert_eq(broke.error_code, &"insufficient_research")
	assert_eq(p.research_points, 4, "failed purchase changes nothing")
	assert_eq(p.tool_level("screwdriver", "screwdriver_mastery"), 2)
	assert_eq(p.savings, 500, "money never buys mastery")


func test_workshop_unlocks_new_tools_with_research() -> void:
	var ws := WorkshopService.new(reg.tools)
	var p := _profile()
	assert_eq(ws.locked_tool_ids(p), [&"magnifier", &"uv_flashlight", &"magnet"] as Array[StringName], "cheapest first")
	p.research_points = 29
	assert_eq(ws.unlock(p, &"magnifier").error_code, &"insufficient_research")
	assert_eq(ws.buy(p, &"magnifier", &"magnifier_mastery").error_code, &"tool_not_owned")
	p.research_points = 38
	assert_true(ws.unlock(p, &"magnifier").ok)
	assert_true(p.owns_tool("magnifier"))
	assert_eq(p.research_points, 8)
	assert_eq(ws.unlock(p, &"magnifier").error_code, &"already_owned")
	assert_eq(ws.unlock(p, &"laser").error_code, &"unknown_tool")
	assert_true(ws.buy(p, &"magnifier", &"magnifier_mastery").ok, "a new tool has its own mastery tree")


func test_workshop_rejects_invalid_purchases() -> void:
	var ws := WorkshopService.new(reg.tools)
	var p := _profile()
	p.research_points = 100000
	assert_eq(ws.buy(p, &"laser", &"x").error_code, &"unknown_tool")
	assert_eq(ws.buy(p, &"nail", &"x").error_code, &"unknown_attribute")
	p.owned_tools.erase("nail")
	assert_eq(ws.buy(p, &"nail", &"nail_mastery").error_code, &"tool_not_owned")
	p.set_tool_level("blade", "blade_mastery", 4)
	assert_true(ws.buy(p, &"blade", &"blade_mastery").ok)
	assert_eq(ws.buy(p, &"blade", &"blade_mastery").error_code, &"maxed", "mastery ceiling")


func test_attribute_views_describe_levels() -> void:
	var ws := WorkshopService.new(reg.tools)
	var p := _profile()
	p.set_tool_level("screwdriver", "screwdriver_mastery", 4)
	p.research_points = 52
	var views := ws.attribute_views(p, &"screwdriver")
	assert_eq(views.size(), 1)
	var grip := views[0]
	assert_eq(grip.level, 4)
	assert_eq(grip.next_cost, 52)
	assert_true(grip.can_buy)
	assert_string_contains(grip.current_effect, "40% steadier")
	assert_string_contains(grip.current_effect, "4 clues")
	assert_string_contains(grip.next_effect, "5 clues")
	assert_false(grip.next_effect.contains("4 clues"), "only the most detailed readout is listed")
	assert_eq(grip.milestones.size(), 3)


func _no_auctions() -> MarketDefinition:
	var m := flea.duplicate() as MarketDefinition
	m.auction_lot_count = 0
	return m


func test_market_end_banks_profit_as_savings() -> void:
	var p := _profile()
	var s := RunSession.new(reg, p, _no_auctions(), 5)
	while not s.is_over():
		s.acquire_free_sample()
		var real := s._current.hidden_identity() == GameEnums.Identity.REAL
		s.classify(GameEnums.Classification.ROCK if real else GameEnums.Classification.FAKE)
		if s.can_leave().ok:
			s.leave_market()
	assert_gt(s.summary.profit, 0)
	assert_eq(s.run_summary.savings_banked, s.summary.profit)
	assert_eq(p.savings, s.summary.profit)
	assert_eq(s.run_summary.savings_total, p.savings)


func test_losing_market_banks_nothing() -> void:
	var p := _profile()
	p.savings = 30
	var s := RunSession.new(reg, p, _no_auctions(), 6)
	while not s.is_over():
		s.acquire_free_sample()
		var real := s._current.hidden_identity() == GameEnums.Identity.REAL
		s.classify(GameEnums.Classification.FAKE if real else GameEnums.Classification.ROCK)
	assert_lt(s.summary.profit, 0)
	assert_eq(s.run_summary.savings_banked, 0)
	assert_eq(p.savings, 30, "debt never eats Savings")


func test_run_uses_a_snapshot_of_levels() -> void:
	var p := _profile()
	p.set_tool_level("nail", "nail_mastery", 2)
	var s := RunSession.new(reg, p, flea, 7)
	p.set_tool_level("nail", "nail_mastery", 5)
	for v in s.tool_views():
		if v.tool_id == &"nail":
			assert_almost_eq(v.allowance_saver_chance, 0.12, 1e-6, "mid-run purchases apply next run")
			assert_eq(v.upgrade_level, 2)


# --- Save v2 --------------------------------------------------------------------------

func test_save_roundtrips_savings_and_levels() -> void:
	var p := _profile()
	p.savings = 321
	p.set_tool_level("hammer", "hammer_mastery", 3)
	var back := SaveCodec.decode_json(SaveCodec.to_json(p), _profile())
	assert_true(back.parsed_ok)
	assert_eq(back.profile.savings, 321)
	assert_eq(back.profile.tool_level("hammer", "hammer_mastery"), 3)
	assert_eq(SaveCodec.encode(p)["save_version"], SaveCodec.CURRENT_VERSION)


func test_v1_save_migrates_with_no_savings_or_levels() -> void:
	var v1 := {"save_version": 1, "owned_tools": ["nail"], "research_points": 7}
	var result := SaveCodec.decode(v1, _profile())
	assert_true(result.parsed_ok)
	assert_eq(result.profile.research_points, 7)
	assert_eq(result.profile.savings, 0)
	assert_eq(result.profile.tool_levels, {})
	for w in result.warnings:
		assert_false(w.contains("tool_levels") or w.contains("savings"), "migration fills new fields: %s" % w)


func test_bad_level_entries_are_dropped() -> void:
	var data := SaveCodec.encode(_profile())
	data["savings"] = -50
	data["tool_levels"] = {"nail/nail_mastery": 3, "broken": 2, "nail/x": -1, "nail/y": "lots", "nail/z": 99}
	var result := SaveCodec.decode(data, _profile())
	assert_eq(result.profile.savings, 0)
	assert_eq(result.profile.tool_levels, {"nail/nail_mastery": 3})


func test_v3_save_refunds_old_upgrade_paths() -> void:
	# Phase 12b: the old 3-4 paths per tool became one mastery path. Research
	# spent on old levels comes back so nothing is lost.
	var data := SaveCodec.encode(_profile())
	data["save_version"] = 3
	data["research_points"] = 5
	data["tool_levels"] = {"nail/quick_jab": 2, "screwdriver/steady_grip": 3, "blade/trained_eye": 1, "bad/x": "lots"}
	var result := SaveCodec.decode(data, _profile())
	assert_true(result.parsed_ok)
	# quick_jab 4+6, steady_grip 4+6+9, trained_eye 12
	assert_eq(result.profile.research_points, 5 + 10 + 19 + 12)
	assert_eq(result.profile.tool_levels, {})

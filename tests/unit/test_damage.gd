extends GutTest
## Phase 6: damage and condition (GDD §6.4, §7, §25 "Damage tests").

var reg: ContentRegistry
var flea: MarketDefinition
var engine: EvidenceEngine


func before_all() -> void:
	reg = ContentRegistry.new()
	reg.load_from(ContentRegistry.DEFAULT_ROOT)
	flea = reg.get_market(&"flea_market")
	engine = EvidenceEngine.new(reg.materials)


func _rng(seed_value: int) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = seed_value
	return r


func _on_table(def_id: StringName, gen_seed: int = 1) -> SpecimenInstance:
	var factory := SpecimenFactory.new(RngStreams.new(gen_seed).stream(RngStreams.GENERATION))
	var inst := factory.create(reg.get_specimen(def_id))
	inst.attach_evidence(SpecimenGenerator.material_prior(flea.free_pool))
	inst.set_acquisition(GameEnums.AcquisitionSource.FREE_SAMPLE, 0)
	inst.transition_to(GameEnums.SpecimenState.AVAILABLE)
	return inst


func _all_tools() -> Array[String]:
	var ids: Array[String] = []
	for k: StringName in reg.tools:
		ids.append(String(k))
	return ids


func _service(seed_value: int = 1) -> ExaminationService:
	return ExaminationService.new(reg.tools, engine, EconomyService.new(), _rng(seed_value), DamageSystem.new(_rng(seed_value + 1000)))


func _hit_rate(tool_id: StringName, def_id: StringName, n: int) -> float:
	var ds := DamageSystem.new(_rng(77))
	var tool := reg.get_tool(tool_id)
	var hits := 0
	for i in n:
		if ds.roll(tool.damage, _on_table(def_id, i)).damaged:
			hits += 1
	return float(hits) / n


func test_damage_probability_matches_tool_and_fragility() -> void:
	for pair: Array in [[&"screwdriver", &"real_quartz_cluster"], [&"hammer", &"fake_glass_quartz"], [&"nail", &"real_obsidian_chunk"]]:
		var tool := reg.get_tool(pair[0])
		var mat := reg.get_specimen(pair[1]).material
		var expected := clampf(tool.damage.probability * mat.fragility, 0.0, 1.0)
		assert_almost_eq(DamageSystem.damage_chance(tool.damage, mat), expected, 1e-9)
		assert_almost_eq(_hit_rate(pair[0], pair[1], 3000), expected, 0.035, "%s on %s" % pair)


func test_nondestructive_tools_never_damage() -> void:
	var ds := DamageSystem.new(_rng(1))
	for tool: ToolDefinition in reg.tools.values():
		if tool.is_destructive():
			continue
		for i in 200:
			var inst := _on_table(&"fake_glass_obsidian", i)
			assert_false(ds.roll(tool.damage, inst).damaged)
			assert_eq(inst.condition(), 1.0)


func test_severity_follows_profile_and_material_within_variance() -> void:
	var ds := DamageSystem.new(_rng(5))
	var tool := reg.get_tool(&"hammer")
	for def_id: StringName in [&"real_obsidian_chunk", &"fake_plastic_quartz", &"real_quartz_cluster"]:
		var base := DamageSystem.base_severity(tool.damage, reg.get_specimen(def_id).material)
		var v := tool.damage.severity_variance
		for i in 300:
			var e := ds.roll(tool.damage, _on_table(def_id, i))
			if e.damaged:
				assert_between(e.condition_lost(), base * (1.0 - v) - 1e-6, minf(1.0, base * (1.0 + v)) + 1e-6)


func test_condition_stays_in_range_and_destroys_at_zero() -> void:
	var ds := DamageSystem.new(_rng(9))
	var brutal := reg.get_tool(&"hammer").duplicate(true) as ToolDefinition
	brutal.damage.probability = 1.0
	brutal.damage.real_severity = 0.6
	brutal.damage.fake_severity = 0.6
	var inst := _on_table(&"real_obsidian_chunk")
	var destroyed_seen := false
	for i in 5:
		var e := ds.roll(brutal.damage, inst)
		assert_between(inst.condition(), 0.0, 1.0)
		destroyed_seen = destroyed_seen or e.destroyed
	assert_true(destroyed_seen)
	assert_true(inst.is_destroyed())
	assert_false(ds.roll(brutal.damage, inst).damaged, "nothing left to damage")


func test_damage_never_changes_identity_or_material() -> void:
	var ds := DamageSystem.new(_rng(3))
	var tool := reg.get_tool(&"hammer")
	for def_id: StringName in reg.specimens:
		var inst := _on_table(def_id)
		var identity := inst.hidden_identity()
		var material := inst.hidden_material()
		for i in 10:
			ds.roll(tool.damage, inst)
		assert_eq(inst.hidden_identity(), identity)
		assert_eq(inst.hidden_material(), material)


func test_damage_amount_does_not_reveal_identity() -> void:
	# D13: real and fake lose condition by the same rules. Shipped tools must
	# have equal real/fake severity, and condition lost must not predict identity.
	for tool: ToolDefinition in reg.tools.values():
		if tool.damage != null:
			assert_eq(tool.damage.real_severity, tool.damage.fake_severity, String(tool.id))
	var gen := SpecimenGenerator.new(RngStreams.new(11))
	var ds := DamageSystem.new(_rng(12))
	var tool := reg.get_tool(&"screwdriver")
	var losses: Array = []
	for i in 6000:
		var inst := gen.generate_free_sample(flea)
		var e := ds.roll(tool.damage, inst)
		if e.damaged:
			losses.append([e.condition_lost(), inst.hidden_identity() == GameEnums.Identity.REAL])
	var base_real := 0
	for l: Array in losses:
		if l[1]:
			base_real += 1
	var baseline := maxf(base_real, losses.size() - base_real) / losses.size()
	var best := 0.0
	for t100 in range(0, 101):
		for real_below: bool in [true, false]:
			var ok := 0
			for l: Array in losses:
				if ((l[0] <= t100 / 100.0) == real_below) == l[1]:
					ok += 1
			best = maxf(best, float(ok) / losses.size())
	assert_lt(best - baseline, 0.08, "loss amount predicts identity: best %.2f vs baseline %.2f" % [best, baseline])


func test_damage_gated_readings_only_when_damaged() -> void:
	var service := _service(21)
	var seen_damaged := false
	var seen_clean := false
	for i in 60:
		var run := RunState.new(1, 1000, 100, _all_tools())
		var inst := _on_table(&"fake_painted_pyrite", i)
		var r := service.examine(run, inst, &"screwdriver")
		assert_true(r.ok)
		var record: ExaminationRecord = inst.examination_history[0]
		var has_coating := false
		for o in record.observations:
			if o.property_id == &"surface_coating":
				has_coating = true
		assert_eq(has_coating, record.damaged)
		assert_eq(r.data["damaged"], record.damaged)
		assert_eq(record.condition_after, inst.condition())
		seen_damaged = seen_damaged or record.damaged
		seen_clean = seen_clean or not record.damaged
	assert_true(seen_damaged and seen_clean, "both outcomes happen")


func test_damage_unblocks_repeat_and_destroyed_blocks_tests() -> void:
	var service := _service(31)
	var run := RunState.new(1, 1000, 1000, _all_tools())
	var inst: SpecimenInstance
	# Nail first, then hammer until a blow damages without destroying.
	for i in 200:
		inst = _on_table(&"real_calcite_rhomb", i)
		assert_true(service.examine(run, inst, &"nail").ok)
		assert_eq(service.validate(run, inst, &"nail").error_code, &"repeat_test")
		var r := service.examine(run, inst, &"hammer")
		if r.data["damaged"] and not inst.is_destroyed():
			break
	assert_true(inst.condition() < 1.0)
	assert_true(service.validate(run, inst, &"nail").ok, "the hammer changed the specimen, so the nail may be used again")
	assert_eq(service.validate(run, inst, &"hammer").error_code, &"repeat_test", "nothing changed since the hammer's own blow")
	inst.reduce_condition(1.0)
	assert_eq(service.validate(run, inst, &"magnet").error_code, &"specimen_destroyed")
	assert_true(inst.can_classify(), "destroyed specimens can still be classified (D12)")


func test_destroyed_real_sells_for_nothing_and_value_lost_is_reported() -> void:
	var profile := PlayerProfile.new()
	var run := RunState.new(1, 100, 20, _all_tools())
	var classifier := ClassificationService.new(EconomyService.new(), reg.progression_rules, reg.reveal_lines)
	var inst := _on_table(&"real_quartz_cluster")
	var value := inst.hidden_rolled_value()
	inst.reduce_condition(1.0)
	var r := classifier.classify(run, profile, flea, inst, GameEnums.Classification.ROCK)
	assert_true(r.ok)
	var reveal: RevealResult = r.data["reveal"]
	assert_eq(reveal.cash_delta, 0, "destroyed: no normal sale")
	assert_eq(reveal.value_lost_to_damage, value)
	assert_eq(run.specimens_damaged, 1)
	assert_eq(run.specimens_destroyed, 1)
	assert_eq(run.damage_value_lost, value)


func test_damaged_values_scale_with_condition() -> void:
	var profile := PlayerProfile.new()
	var run := RunState.new(1, 100, 20, _all_tools())
	var classifier := ClassificationService.new(EconomyService.new(), reg.progression_rules, reg.reveal_lines)
	var real := _on_table(&"real_pyrite_nugget")
	real.reduce_condition(0.4)
	var sale: RevealResult = classifier.classify(run, profile, flea, real, GameEnums.Classification.ROCK).data["reveal"]
	assert_eq(sale.cash_delta, roundi(real.hidden_rolled_value() * 0.6))
	var fake := _on_table(&"fake_resin_calcite")
	fake.reduce_condition(0.5)
	var scrap: RevealResult = classifier.classify(run, profile, flea, fake, GameEnums.Classification.FAKE).data["reveal"]
	assert_eq(scrap.cash_delta, roundi(fake.hidden_definition().scrap_value * 0.5))
	assert_eq(scrap.value_lost_to_damage, 0, "fakes have no sale value to lose")


func test_session_emits_damage_and_is_deterministic() -> void:
	var conditions := []
	for attempt in 2:
		var p := PlayerProfile.new()
		p.owned_tools = _all_tools()
		p.tool_stock = {"hammer": 100}
		var s := RunSession.new(reg, p, flea, 99)
		watch_signals(s)
		var damaged_any := false
		var trace: Array = []
		for k in 6:
			s.acquire_free_sample()
			var r := s.examine(&"hammer")
			if r.data["damaged"]:
				damaged_any = true
				assert_signal_emitted(s, "specimen_damaged")
			trace.append(s.current_view().condition)
			s.classify(GameEnums.Classification.FAKE)
		assert_true(damaged_any)
		conditions.append(trace)
	assert_eq(conditions[0], conditions[1], "same seed, same damage")


func test_damage_stream_is_separate_from_observations() -> void:
	# Damage draws from its own stream, so the clue texts for a seed do not
	# depend on whether damage happened to roll.
	var clues_a := _clue_trace(5, 100)
	var clues_b := _clue_trace(5, 200)
	assert_eq(clues_a, clues_b)


func _clue_trace(obs_seed: int, damage_seed: int) -> PackedStringArray:
	var service := ExaminationService.new(reg.tools, engine, EconomyService.new(), _rng(obs_seed), DamageSystem.new(_rng(damage_seed)))
	var out := PackedStringArray()
	for i in 20:
		var inst := _on_table(&"real_hematite_lump", i)
		var r := service.examine(RunState.new(1, 1000, 100, _all_tools()), inst, &"nail")
		for c: Clue in r.data["clues"]:
			out.append(c.text)
	return out


func test_condition_labels() -> void:
	assert_eq(SpecimenView.describe_condition(1.0), "Pristine")
	assert_eq(SpecimenView.describe_condition(0.8), "Scuffed")
	assert_eq(SpecimenView.describe_condition(0.6), "Chipped")
	assert_eq(SpecimenView.describe_condition(0.3), "Cracked")
	assert_eq(SpecimenView.describe_condition(0.1), "Badly damaged")
	assert_eq(SpecimenView.describe_condition(0.0), "Destroyed")


# --- Damage rolls as evidence (fix 2026-12-14) ----------------------------------------
# Fragility differs by material and damage-gated readings only appear after a
# hit, so whether a test chipped the specimen is evidence. Ignoring it made the
# hidden odds drift by ~6 points for tool pairs such as nail + hammer.

func test_destructive_tests_record_each_damage_roll() -> void:
	var service := _service(5)
	var run := RunState.new(1, 100000, 100000, _all_tools())
	var inst := _on_table(&"fake_glass_quartz")
	assert_true(service.examine(run, inst, &"magnifier").ok)
	assert_eq(inst.hidden_evidence().damage_rolls.size(), 0, "safe tools never roll")
	assert_true(service.examine(run, inst, &"hammer").ok)
	var ev := inst.hidden_evidence()
	assert_eq(ev.damage_rolls.size(), 1)
	assert_eq(ev.damage_rolls[0].hit, inst.examination_history[-1].damaged)
	assert_almost_eq(ev.damage_rolls[0].condition_after, inst.condition(), 1e-9)


func test_a_hit_favours_fragile_materials_and_a_miss_sturdy_ones() -> void:
	var prior := SpecimenGenerator.material_prior(flea.free_pool)
	var glass := reg.materials[&"painted_glass"]
	var quartz := reg.materials[&"quartz"]
	assert_gt(glass.fragility, quartz.fragility, "content premise")
	var base := engine.posterior(EvidenceState.new(prior))
	var profile := DamageProfile.new()
	profile.probability = 0.5
	profile.severity_variance = 0.0
	var hit := EvidenceState.new(prior)
	hit.add_damage_roll(profile, _event(true, 1.0, 1.0))
	var miss := EvidenceState.new(prior)
	miss.add_damage_roll(profile, _event(false, 1.0, 1.0))
	var ph := engine.posterior(hit)
	var pm := engine.posterior(miss)
	assert_gt(ph[&"painted_glass"] / ph[&"quartz"], base[&"painted_glass"] / base[&"quartz"])
	assert_lt(pm[&"painted_glass"] / pm[&"quartz"], base[&"painted_glass"] / base[&"quartz"])
	# Exact likelihood: chance x fragility (severity 0 with no spread: loss 0 fits).
	assert_almost_eq(engine.damage_likelihood(hit, glass), 0.5 * glass.fragility, 1e-9)
	assert_almost_eq(engine.damage_likelihood(miss, quartz), 1.0 - 0.5 * quartz.fragility, 1e-9)


func _event(hit: bool, before: float, after: float) -> DamageEvent:
	var e := DamageEvent.new()
	e.rolled = true
	e.damaged = hit
	e.condition_before = before
	e.condition_after = after
	return e


func test_condition_lost_is_weighed_by_each_materials_severity() -> void:
	var prior := SpecimenGenerator.material_prior(flea.free_pool)
	var profile := DamageProfile.new()
	profile.probability = 0.5
	profile.real_severity = 0.3
	profile.fake_severity = 0.3
	profile.severity_variance = 0.3
	var quartz := reg.materials[&"quartz"] # severity multiplier 1.0
	var glass := reg.materials[&"painted_glass"] # 1.2
	# Loss 0.38 is possible for both (quartz 0.21-0.39, glass 0.252-0.468).
	var both := EvidenceState.new(prior)
	both.add_damage_roll(profile, _event(true, 1.0, 0.62))
	assert_gt(engine.damage_likelihood(both, quartz), 0.0)
	assert_gt(engine.damage_likelihood(both, glass), 0.0)
	# Loss 0.44 is impossible for quartz: only the more fragile kinds remain.
	var big := EvidenceState.new(prior)
	big.add_damage_roll(profile, _event(true, 1.0, 0.56))
	assert_lt(engine.damage_likelihood(big, quartz), 1e-6)
	assert_gt(engine.damage_likelihood(big, glass), 0.1)
	# Destroyed from 0.4 condition: quartz needs severity >= 0.4 (impossible, max 0.39).
	var gone := EvidenceState.new(prior)
	gone.add_damage_roll(profile, _event(true, 0.4, 0.0))
	assert_lt(engine.damage_likelihood(gone, quartz), 1e-6)
	assert_almost_eq(engine.damage_likelihood(gone, glass), 0.5 * glass.fragility * (0.468 - 0.4) / (0.468 - 0.252), 1e-6)


func test_hammer_odds_stay_calibrated_including_damage_gated_readings() -> void:
	var gen := SpecimenGenerator.new(RngStreams.new(177))
	var service := _service(178)
	var levels := {}
	var lo := [0, 0.0]
	var hi := [0, 0.0]
	var lo_real := 0
	var hi_real := 0
	for i in 6000:
		var inst := gen.generate_free_sample(flea)
		inst.transition_to(GameEnums.SpecimenState.AVAILABLE)
		var run := RunState.new(1, 100000, 100000, _all_tools())
		run.tool_levels = levels
		service.examine(run, inst, &"nail")
		service.examine(run, inst, &"hammer")
		var p := engine.probability_real(inst.hidden_evidence())
		var real := inst.hidden_identity() == GameEnums.Identity.REAL
		if p >= 0.6 and p < 0.8:
			lo[0] += 1
			lo[1] += p
			lo_real += int(real)
		elif p >= 0.4 and p < 0.6:
			hi[0] += 1
			hi[1] += p
			hi_real += int(real)
	for pair: Array in [[lo, lo_real], [hi, hi_real]]:
		var b: Array = pair[0]
		if b[0] >= 300:
			assert_almost_eq(float(pair[1]) / b[0], b[1] / b[0], 0.045, "nail + hammer bucket n=%d" % b[0])

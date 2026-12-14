extends GutTest
## Phase 3: hidden probability engine (GDD §5.2, §5.4, §25 examination tests).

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


func _service(seed_value: int) -> ExaminationService:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	return ExaminationService.new(reg.tools, engine, EconomyService.new(), rng)


func _run() -> RunState:
	var tools: Array[String] = []
	for k: StringName in reg.tools:
		tools.append(String(k))
	return RunState.new(1, 100000, 100000, tools)


func _measurement(tool_id: StringName, property_id: StringName) -> ToolMeasurement:
	for m in reg.get_tool(tool_id).measurements:
		if m.property_id() == property_id:
			return m
	return null


func test_bin_likelihoods_are_distributions() -> void:
	for t: ToolDefinition in reg.tools.values():
		for m in t.measurements:
			for mat: MaterialDefinition in reg.materials.values():
				var row := engine.bin_likelihoods(m, mat)
				var total := 0.0
				for v in row:
					assert_true(v >= 0.0)
					total += v
				assert_almost_eq(total, 1.0, 1e-6, "%s/%s/%s" % [t.id, m.property_id(), mat.id])


func test_likelihoods_match_physics() -> void:
	# Quartz (hardness 7) never gets gouged by the screwdriver; plastic (2-3) almost always does.
	var sd := _measurement(&"screwdriver", &"hardness")
	var quartz := engine.bin_likelihoods(sd, reg.materials[&"quartz"])
	var plastic := engine.bin_likelihoods(sd, reg.materials[&"plastic"])
	assert_lt(quartz[0], 0.001)
	assert_gt(quartz[2], 0.85)
	assert_gt(plastic[0], 0.99)
	# Magnet: hematite always tugs, quartz never.
	var mag := _measurement(&"magnet", &"magnetic")
	assert_eq(engine.bin_likelihoods(mag, reg.materials[&"hematite"])[1], 1.0)
	assert_eq(engine.bin_likelihoods(mag, reg.materials[&"quartz"])[1], 0.0)
	# Magnifier on plastic: MOLDED 0.6 / CRYSTALLINE 0.4.
	var lens := _measurement(&"magnifier", &"texture")
	var row := engine.bin_likelihoods(lens, reg.materials[&"plastic"])
	assert_almost_eq(row[0], 0.4, 1e-6)
	assert_almost_eq(row[4], 0.6, 1e-6)


func test_numeric_likelihood_matches_simulation() -> void:
	# The analytic likelihood must agree with what observe() actually produces.
	var nail := _measurement(&"nail", &"hardness")
	var tool := reg.get_tool(&"nail")
	var mat: MaterialDefinition = reg.materials[&"painted_stone"] # hardness 3.0-4.5, near the 4.0 boundary
	var expected := engine.bin_likelihoods(nail, mat)
	var gen_rng := RandomNumberGenerator.new()
	gen_rng.seed = 5
	var obs_rng := RandomNumberGenerator.new()
	obs_rng.seed = 6
	var factory := SpecimenFactory.new(gen_rng)
	var counts := [0, 0]
	var n := 8000
	for i in n:
		var inst := factory.create(reg.get_specimen(&"fake_painted_pyrite"))
		var o := engine.observe(inst, tool, nail, obs_rng, 1)
		counts[o.bin_index] += 1
	assert_almost_eq(float(counts[0]) / n, expected[0], 0.02)


func test_no_evidence_means_prior() -> void:
	var state := EvidenceState.new(prior)
	assert_almost_eq(engine.probability_real(state), SpecimenGenerator.identity_prior(flea.free_pool), 1e-9)
	assert_almost_eq(engine.probability_real(state), 0.5, 1e-6)


func test_posterior_is_normalised_and_bayesian() -> void:
	var gen := SpecimenGenerator.new(RngStreams.new(8))
	var service := _service(8)
	for i in 50:
		var inst := gen.generate_free_sample(flea)
		inst.transition_to(GameEnums.SpecimenState.AVAILABLE)
		service.examine(_run(), inst, &"magnifier")
		var post := engine.posterior(inst.hidden_evidence())
		var total := 0.0
		for k: StringName in post:
			total += post[k]
		assert_almost_eq(total, 1.0, 1e-9)
		# Manual Bayes for a single observation.
		var o: Observation = inst.examination_history[0].observations[0]
		var denom := 0.0
		for k: StringName in prior:
			denom += prior[k] * maxf(engine.bin_likelihoods(o.measurement, reg.materials[k])[o.bin_index], EvidenceEngine.MIN_LIKELIHOOD)
		var mat_id := inst.hidden_material().id
		var expected := prior[mat_id] * maxf(engine.bin_likelihoods(o.measurement, reg.materials[mat_id])[o.bin_index], EvidenceEngine.MIN_LIKELIHOOD) / denom
		assert_almost_eq(post[mat_id], expected, 1e-9)
		assert_gt(post[mat_id], 0.0, "the true material is never ruled out")


func test_correlated_hardness_tests_are_not_double_counted() -> void:
	# Nail and screwdriver both measure hardness (same evidence group).
	var sd_m := _measurement(&"screwdriver", &"hardness")
	var nail_m := _measurement(&"nail", &"hardness")
	assert_gt(engine.expected_information(sd_m, prior), engine.expected_information(nail_m, prior),
		"screwdriver is the more informative hardness test")
	var gen := SpecimenGenerator.new(RngStreams.new(31))
	for i in 40:
		var a := gen.generate_free_sample(flea)
		a.transition_to(GameEnums.SpecimenState.AVAILABLE)
		var service := _service(100 + i)
		service.examine(_run(), a, &"screwdriver")
		var after_sd := engine.probability_real(a.hidden_evidence())
		service.examine(_run(), a, &"nail")
		assert_almost_eq(engine.probability_real(a.hidden_evidence()), after_sd, 1e-12,
			"weaker correlated test adds nothing")
		var sd_obs: Observation = a.examination_history[0].observations[0]
		var nail_obs: Observation = a.examination_history[1].observations[0]
		assert_true(a.hidden_evidence().is_counted(sd_obs))
		assert_false(a.hidden_evidence().is_counted(nail_obs))


func test_stronger_tool_replaces_weaker_in_same_group() -> void:
	var gen := SpecimenGenerator.new(RngStreams.new(32))
	var inst := gen.generate_free_sample(flea)
	inst.transition_to(GameEnums.SpecimenState.AVAILABLE)
	var service := _service(1)
	service.examine(_run(), inst, &"nail")
	service.examine(_run(), inst, &"screwdriver")
	var selected := inst.hidden_evidence().selected_observations()
	var hardness_tools: Array[StringName] = []
	for o in selected:
		if o.evidence_group == &"surface_hardness":
			hardness_tools.append(o.tool_id)
	assert_eq(hardness_tools, [&"screwdriver"] as Array[StringName])


func test_independent_groups_combine() -> void:
	# Hematite: heavy (hammer heft) and magnetic. Both should push towards REAL.
	var factory := SpecimenFactory.new(RandomNumberGenerator.new())
	var inst := factory.create(reg.get_specimen(&"real_hematite_lump"))
	inst.attach_evidence(prior)
	inst.transition_to(GameEnums.SpecimenState.AVAILABLE)
	var service := _service(2)
	var p0 := engine.probability_real(inst.hidden_evidence())
	service.examine(_run(), inst, &"magnet")
	var p1 := engine.probability_real(inst.hidden_evidence())
	service.examine(_run(), inst, &"hammer")
	var p2 := engine.probability_real(inst.hidden_evidence())
	assert_gt(p1, p0)
	assert_gte(p2, p1 - 1e-9)
	assert_almost_eq(p2, 1.0, 0.01, "only hematite is magnetic in this pool")


func test_evidence_strength_sign_matches_direction() -> void:
	var gen := SpecimenGenerator.new(RngStreams.new(40))
	var service := _service(40)
	for i in 100:
		var inst := gen.generate_free_sample(flea)
		inst.transition_to(GameEnums.SpecimenState.AVAILABLE)
		var before := engine.probability_real(inst.hidden_evidence())
		service.examine(_run(), inst, &"blade")
		var after := engine.probability_real(inst.hidden_evidence())
		var o: Observation = inst.examination_history[0].observations[0]
		if o.evidence_strength > 1e-6:
			assert_gt(after, before)
		elif o.evidence_strength < -1e-6:
			assert_lt(after, before)


func test_hidden_probability_is_calibrated_against_generation() -> void:
	# Principle 14: among specimens the engine rates ~p real, about p of them
	# really are real. Uses the same generator and tools as the game.
	var gen := SpecimenGenerator.new(RngStreams.new(2026))
	var service := _service(2026)
	var buckets := 5
	var count := []
	var real := []
	var sum_p := []
	for b in buckets:
		count.append(0)
		real.append(0)
		sum_p.append(0.0)
	var tool_sets: Array = [[&"screwdriver"], [&"magnifier"], [&"blade", &"hammer"], [&"uv_flashlight", &"nail"], [&"magnet", &"magnifier", &"screwdriver"]]
	for i in 6000:
		var inst := gen.generate_free_sample(flea)
		inst.transition_to(GameEnums.SpecimenState.AVAILABLE)
		var run := _run()
		for t: StringName in tool_sets[i % tool_sets.size()]:
			service.examine(run, inst, t)
		var p := engine.probability_real(inst.hidden_evidence())
		var b := mini(int(p * buckets), buckets - 1)
		count[b] += 1
		sum_p[b] += p
		if inst.hidden_identity() == GameEnums.Identity.REAL:
			real[b] += 1
	for b in buckets:
		if count[b] < 200:
			continue
		var predicted: float = sum_p[b] / count[b]
		var actual: float = float(real[b]) / count[b]
		assert_almost_eq(actual, predicted, 0.05, "bucket %d (n=%d)" % [b, count[b]])


func test_no_single_early_tool_solves_every_specimen() -> void:
	# GDD §6.5 / Principle 8: for every Gen 1-2 tool, some outcome leaves P(REAL) far from certain.
	for t: ToolDefinition in reg.tools.values():
		if t.generation > 2:
			continue
		var ambiguous := false
		for m in t.measurements:
			if m.requires_damage:
				continue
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
		assert_true(ambiguous, "%s leaves at least one ambiguous outcome" % t.id)


func test_normal_cdf() -> void:
	assert_almost_eq(EvidenceEngine.normal_cdf(0.0), 0.5, 1e-7)
	assert_almost_eq(EvidenceEngine.normal_cdf(1.96), 0.9750021, 1e-6)
	assert_almost_eq(EvidenceEngine.normal_cdf(-1.0), 0.1586553, 1e-6)

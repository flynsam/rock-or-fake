extends GutTest
## Phase 2: weighted generation from market pools (GDD §21 Phase 2, §25).

const N := 20000

var reg: ContentRegistry
var flea: MarketDefinition


func before_all() -> void:
	reg = ContentRegistry.new()
	reg.load_from(ContentRegistry.DEFAULT_ROOT)
	flea = reg.get_market(&"flea_market")


func _gen(seed_value: int = 1) -> SpecimenGenerator:
	return SpecimenGenerator.new(RngStreams.new(seed_value))


func _defs(n: int, gen: SpecimenGenerator, auction: bool = false, market: MarketDefinition = null) -> Dictionary:
	var m := market if market != null else flea
	var counts := {}
	for i in n:
		var inst := gen.generate_auction_lot(m) if auction else gen.generate_free_sample(m)
		var key := inst.hidden_definition().id
		counts[key] = counts.get(key, 0) + 1
	return counts


func test_generates_both_real_and_fake() -> void:
	var gen := _gen()
	var seen := {}
	for i in 200:
		seen[gen.generate_free_sample(flea).hidden_identity()] = true
	assert_true(seen.has(GameEnums.Identity.REAL))
	assert_true(seen.has(GameEnums.Identity.FAKE))


func test_free_pool_frequencies_match_weights() -> void:
	var expected := SpecimenGenerator.definition_probabilities(flea.free_pool)
	var counts := _defs(N, _gen(11))
	for def_id: StringName in expected:
		var observed := float(counts.get(def_id, 0)) / N
		var p: float = expected[def_id]
		var tolerance := 4.0 * sqrt(p * (1.0 - p) / N) + 0.002
		assert_almost_eq(observed, p, tolerance, "%s frequency" % def_id)


func test_auction_pool_frequencies_match_weights() -> void:
	var expected := SpecimenGenerator.definition_probabilities(flea.auction_pool)
	var counts := _defs(N, _gen(12), true)
	for def_id: StringName in expected:
		var observed := float(counts.get(def_id, 0)) / N
		var p: float = expected[def_id]
		assert_almost_eq(observed, p, 4.0 * sqrt(p * (1.0 - p) / N) + 0.002, "%s frequency" % def_id)


func test_auction_pool_favours_uncommon_specimens() -> void:
	var free := SpecimenGenerator.definition_probabilities(flea.free_pool)
	var auction := SpecimenGenerator.definition_probabilities(flea.auction_pool)
	# Phase 12: auctions are mostly real (so lots pay back), so compare each
	# uncommon specimen's share among specimens of its own identity.
	for def_id: StringName in free:
		var def := reg.get_specimen(def_id)
		if def.rarity >= GameEnums.Rarity.UNCOMMON:
			assert_gt(_share(auction, def), _share(free, def), "%s more likely at auction among its identity" % def_id)


func test_auction_pool_is_mostly_real() -> void:
	var auction := SpecimenGenerator.definition_probabilities(flea.auction_pool)
	var real := 0.0
	for def_id: StringName in auction:
		if reg.get_specimen(def_id).get_identity() == GameEnums.Identity.REAL:
			real += auction[def_id]
	assert_between(real, 0.6, 0.8, "Phase 12: auction lots must pay back on average")


func _share(probs: Dictionary, def: SpecimenDefinition) -> float:
	var total := 0.0
	for id: StringName in probs:
		if reg.get_specimen(id).get_identity() == def.get_identity():
			total += probs[id]
	return probs[def.id] / total


func test_market_weights_change_generation() -> void:
	var real_def := reg.get_specimen(&"real_quartz_cluster")
	var fake_def := reg.get_specimen(&"fake_plastic_quartz")
	# Neutralise the definitions' own generation weights (20 vs 14) to isolate the market weight.
	var pool: Array[WeightedEntry] = [
		ContentFixtures.entry(real_def, 9.0 / real_def.generation_weight),
		ContentFixtures.entry(fake_def, 1.0 / fake_def.generation_weight),
	]
	var m := ContentFixtures.market(&"biased", pool)
	var counts := _defs(5000, _gen(3), false, m)
	assert_almost_eq(float(counts.get(&"real_quartz_cluster", 0)) / 5000.0, 0.9, 0.02)
	pool[0].weight = 1.0 / real_def.generation_weight
	pool[1].weight = 9.0 / fake_def.generation_weight
	counts = _defs(5000, _gen(3), false, m)
	assert_almost_eq(float(counts.get(&"real_quartz_cluster", 0)) / 5000.0, 0.1, 0.02)


func test_zero_weight_entries_are_never_generated() -> void:
	var pool: Array[WeightedEntry] = [
		ContentFixtures.entry(reg.get_specimen(&"real_quartz_cluster"), 1.0),
		ContentFixtures.entry(reg.get_specimen(&"fake_plastic_quartz"), 0.0),
	]
	var counts := _defs(1000, _gen(5), false, ContentFixtures.market(&"m", pool))
	assert_eq(counts.get(&"fake_plastic_quartz", 0), 0)


func test_empty_pool_returns_null_without_crash() -> void:
	var empty: Array[WeightedEntry] = []
	var m := ContentFixtures.market(&"empty", empty)
	m.auction_pool = empty
	var gen := _gen()
	assert_null(gen.generate_free_sample(m))
	assert_null(gen.generate_auction_lot(m))
	assert_eq(SpecimenGenerator.identity_prior(empty), 0.0)
	assert_true(SpecimenGenerator.material_prior(empty).is_empty())


func test_identity_prior_matches_generated_frequency() -> void:
	for auction: bool in [false, true]:
		var pool := flea.auction_pool if auction else flea.free_pool
		var prior := SpecimenGenerator.identity_prior(pool)
		var gen := _gen(21)
		var real := 0
		for i in N:
			var inst := gen.generate_auction_lot(flea) if auction else gen.generate_free_sample(flea)
			if inst.hidden_identity() == GameEnums.Identity.REAL:
				real += 1
		assert_almost_eq(float(real) / N, prior, 0.015, "auction=%s" % auction)


func test_flea_free_prior_is_fifty_fifty() -> void:
	assert_almost_eq(SpecimenGenerator.identity_prior(flea.free_pool), 0.5, 0.0001)


func test_material_prior_sums_to_one_and_matches_identity_prior() -> void:
	var prior := SpecimenGenerator.material_prior(flea.free_pool)
	var total := 0.0
	var real := 0.0
	for mat_id: StringName in prior:
		total += prior[mat_id]
		if reg.materials[mat_id].identity == GameEnums.Identity.REAL:
			real += prior[mat_id]
	assert_almost_eq(total, 1.0, 0.0001)
	assert_almost_eq(real, SpecimenGenerator.identity_prior(flea.free_pool), 0.0001)
	# painted_glass appears in two specimen definitions; its prior is their sum.
	var probs := SpecimenGenerator.definition_probabilities(flea.free_pool)
	assert_almost_eq(prior[&"painted_glass"], probs[&"fake_glass_quartz"] + probs[&"fake_glass_obsidian"], 0.0001)


func test_states_after_generation() -> void:
	var gen := _gen()
	var free := gen.generate_free_sample(flea)
	var lot := gen.generate_auction_lot(flea)
	assert_eq(free.state(), GameEnums.SpecimenState.GENERATED)
	assert_eq(lot.state(), GameEnums.SpecimenState.LISTED)
	assert_true(free.transition_to(GameEnums.SpecimenState.AVAILABLE).ok)
	assert_true(lot.transition_to(GameEnums.SpecimenState.AVAILABLE).ok)


func test_ids_unique_across_free_and_auction() -> void:
	var gen := _gen()
	var ids := {}
	for i in 1000:
		ids[gen.generate_free_sample(flea).specimen_id()] = true
		ids[gen.generate_auction_lot(flea).specimen_id()] = true
	assert_eq(ids.size(), 2000)


func test_repeated_generations_are_distinct_instances() -> void:
	var gen := _gen()
	var a := gen.generate_free_sample(flea)
	var b := gen.generate_free_sample(flea)
	assert_ne(a, b)
	assert_ne(a.specimen_id(), b.specimen_id())
	a.transition_to(GameEnums.SpecimenState.AVAILABLE)
	a.reduce_condition(0.5)
	assert_eq(b.condition(), 1.0, "instances do not share state")


func test_same_seed_reproduces_the_same_specimens() -> void:
	var a := _gen(77)
	var b := _gen(77)
	for i in 100:
		var x := a.generate_free_sample(flea)
		var y := b.generate_free_sample(flea)
		assert_eq(x.hidden_definition().id, y.hidden_definition().id)
		assert_eq(x.hidden_rolled_value(), y.hidden_rolled_value())
		assert_eq(x.appearance_variant(), y.appearance_variant())


func test_auctions_do_not_shift_free_sample_sequence() -> void:
	var with_auctions := _gen(88)
	var without := _gen(88)
	for i in 50:
		with_auctions.generate_auction_lot(flea)
		with_auctions.generate_auction_lot(flea)
		var x := with_auctions.generate_free_sample(flea)
		var y := without.generate_free_sample(flea)
		assert_eq(x.hidden_definition().id, y.hidden_definition().id)
		assert_eq(x.hidden_rolled_value(), y.hidden_rolled_value())


func test_generated_values_and_properties_are_valid() -> void:
	var gen := _gen(5)
	for i in 2000:
		var inst := gen.generate_free_sample(flea)
		var def := inst.hidden_definition()
		for spec in def.material.properties:
			assert_true(spec.can_produce(inst.hidden_property(spec.property_id())))
		var v := def.value_variance
		assert_between(inst.hidden_rolled_value(), floori(def.base_value * (1.0 - v)), ceili(def.base_value * (1.0 + v)))


func test_classification_cannot_change_generated_identity() -> void:
	var gen := _gen(9)
	for i in 200:
		var inst := gen.generate_free_sample(flea)
		var before := inst.hidden_identity()
		inst.transition_to(GameEnums.SpecimenState.AVAILABLE)
		var guess := GameEnums.Classification.FAKE if before == GameEnums.Identity.REAL else GameEnums.Classification.ROCK
		inst.record_classification(guess)
		assert_eq(inst.hidden_identity(), before)


func test_public_view_cannot_distinguish_real_from_fake() -> void:
	# For every appearance, the set of public names/variants seen for REAL and
	# FAKE specimens must be identical: nothing visible separates them.
	var gen := _gen(13)
	var by_look := {}
	for i in 5000:
		var inst := gen.generate_free_sample(flea)
		var view := SpecimenView.from_instance(inst)
		var look := view.appearance_id
		if not by_look.has(look):
			by_look[look] = {GameEnums.Identity.REAL: {}, GameEnums.Identity.FAKE: {}}
		by_look[look][inst.hidden_identity()]["%s|%s|%s" % [view.public_name, view.public_description, view.visual_variant]] = true
	for look: StringName in by_look:
		var real_keys: Array = by_look[look][GameEnums.Identity.REAL].keys()
		var fake_keys: Array = by_look[look][GameEnums.Identity.FAKE].keys()
		real_keys.sort()
		fake_keys.sort()
		assert_eq(real_keys, fake_keys, "appearance %s" % look)

extends GutTest
## Phase 4: classification, reveal, payouts, reputation, research (GDD §10, §11, §21 Phase 5 criteria, §25 economy).

var reg: ContentRegistry
var flea: MarketDefinition
var engine: EvidenceEngine
var service: ClassificationService
var profile: PlayerProfile


func before_all() -> void:
	reg = ContentRegistry.new()
	reg.load_from(ContentRegistry.DEFAULT_ROOT)
	flea = reg.get_market(&"flea_market")
	engine = EvidenceEngine.new(reg.materials)


func before_each() -> void:
	service = ClassificationService.new(EconomyService.new(), reg.progression_rules, reg.reveal_lines)
	var tools: Array[String] = ["screwdriver"]
	var markets: Array[String] = ["flea_market"]
	profile = PlayerProfile.create_default(tools, markets)


func _run(cash: int = 100) -> RunState:
	var tools: Array[String] = []
	for k: StringName in reg.tools:
		tools.append(String(k))
	return RunState.new(1, cash, 20, tools)


func _on_table(def_id: StringName, definition: SpecimenDefinition = null) -> SpecimenInstance:
	var def := definition if definition != null else reg.get_specimen(def_id)
	var inst := SpecimenFactory.new(RandomNumberGenerator.new()).create(def)
	inst.attach_evidence(SpecimenGenerator.material_prior(flea.free_pool))
	inst.set_acquisition(GameEnums.AcquisitionSource.FREE_SAMPLE, 0)
	inst.transition_to(GameEnums.SpecimenState.AVAILABLE)
	return inst


func _classify(run: RunState, inst: SpecimenInstance, decision: GameEnums.Classification, market: MarketDefinition = null) -> RevealResult:
	var r := service.classify(run, profile, market if market != null else flea, inst, decision)
	assert_true(r.ok, r.message)
	return r.data.get("reveal")


func test_real_certified_pays_full_condition_adjusted_value() -> void:
	var run := _run()
	var inst := _on_table(&"real_quartz_cluster")
	var value := inst.hidden_rolled_value()
	var reveal := _classify(run, inst, GameEnums.Classification.ROCK)
	assert_eq(reveal.outcome, GameEnums.Outcome.CORRECT_ROCK)
	assert_eq(run.cash, 100 + value)
	assert_eq(reveal.cash_delta, value)
	assert_eq(run.ledger.entries[0].type, GameEnums.LedgerType.SALE)
	assert_eq(reveal.reputation_delta, 1)
	assert_eq(profile.reputation, 1)
	assert_eq(reveal.research_delta, 1 + 5, "correct + first discovery of quartz")
	assert_eq(profile.research_points, 6)
	assert_eq(profile.collection["real_quartz_cluster"], 1)
	assert_eq(inst.state(), GameEnums.SpecimenState.SOLD)


func test_damaged_real_pays_less_and_destroyed_pays_nothing() -> void:
	var run := _run()
	var half := _on_table(&"real_quartz_cluster")
	half.reduce_condition(0.5)
	var r1 := _classify(run, half, GameEnums.Classification.ROCK)
	assert_eq(r1.cash_delta, roundi(half.hidden_rolled_value() * 0.5))
	var gone := _on_table(&"real_quartz_cluster")
	gone.reduce_condition(1.0)
	var r2 := _classify(run, gone, GameEnums.Classification.ROCK)
	assert_eq(r2.outcome, GameEnums.Outcome.CORRECT_ROCK, "destroyed specimens can be classified (D12)")
	assert_eq(r2.cash_delta, 0, "destroyed specimens cannot be sold for value")


func test_fake_rejected_pays_scrap() -> void:
	var run := _run()
	var inst := _on_table(&"fake_glass_quartz") # scrap 8
	var reveal := _classify(run, inst, GameEnums.Classification.FAKE)
	assert_eq(reveal.outcome, GameEnums.Outcome.CORRECT_FAKE)
	assert_eq(reveal.cash_delta, 8)
	assert_eq(run.ledger.entries[0].type, GameEnums.LedgerType.SCRAP)
	assert_eq(reveal.reputation_delta, 1)
	var damaged := _on_table(&"fake_glass_quartz")
	damaged.reduce_condition(0.5)
	assert_eq(_classify(run, damaged, GameEnums.Classification.FAKE).cash_delta, 4, "severe damage reduces scrap")


func test_fake_certified_costs_full_claimed_value_even_into_debt() -> void:
	var run := _run(10)
	var inst := _on_table(&"fake_plastic_quartz")
	var value := inst.hidden_rolled_value()
	inst.reduce_condition(0.9)
	var reveal := _classify(run, inst, GameEnums.Classification.ROCK)
	assert_eq(reveal.outcome, GameEnums.Outcome.FALSE_CERTIFY)
	assert_eq(reveal.cash_delta, -value, "U4: 100% of claimed value, independent of condition")
	assert_eq(run.cash, 10 - value, "penalties may create debt (D11)")
	assert_eq(run.ledger.entries[0].type, GameEnums.LedgerType.PENALTY)
	assert_eq(reveal.reputation_delta, 0, "reputation floors at 0")
	assert_eq(reveal.research_delta, 5, "no identification research, only the plastic discovery")
	assert_eq(run.false_certifications, 1)


func test_penalty_rate_is_configurable_per_market() -> void:
	var cheap := flea.duplicate() as MarketDefinition
	cheap.false_certify_penalty_rate = 0.5
	var run := _run()
	var inst := _on_table(&"fake_plastic_quartz")
	var reveal := _classify(run, inst, GameEnums.Classification.ROCK, cheap)
	assert_eq(reveal.cash_delta, -roundi(inst.hidden_rolled_value() * 0.5))


func test_real_rejected_earns_nothing_and_small_reputation_loss() -> void:
	profile.reputation = 10
	var run := _run()
	var reveal := _classify(run, _on_table(&"real_pyrite_nugget"), GameEnums.Classification.FAKE)
	assert_eq(reveal.outcome, GameEnums.Outcome.FALSE_REJECT)
	assert_eq(reveal.cash_delta, 0)
	assert_eq(run.ledger.entries.size(), 0)
	assert_eq(reveal.reputation_delta, -1)
	assert_eq(profile.reputation, 9)
	profile.reputation = 10
	var cert := _classify(run, _on_table(&"fake_plastic_quartz"), GameEnums.Classification.ROCK)
	assert_lt(cert.reputation_delta, reveal.reputation_delta, "false certification hurts reputation more")


func test_discovery_bonus_only_once_per_material() -> void:
	var run := _run()
	var first := _classify(run, _on_table(&"fake_glass_quartz"), GameEnums.Classification.FAKE)
	var second := _classify(run, _on_table(&"fake_glass_obsidian"), GameEnums.Classification.FAKE)
	assert_true(first.first_discovery)
	assert_false(second.first_discovery, "same material (painted glass), different specimen")
	assert_eq(second.research_delta, 1)
	assert_eq(run.discovered_materials, ["painted_glass"] as Array[String])


func test_rare_specimen_bonus() -> void:
	var rare := reg.get_specimen(&"real_hematite_lump").duplicate() as SpecimenDefinition
	rare.rarity = GameEnums.Rarity.RARE
	profile.discovered_materials.append("hematite")
	var reveal := _classify(_run(), _on_table(&"", rare), GameEnums.Classification.ROCK)
	assert_eq(reveal.research_delta, 1 + 10)


func test_cannot_classify_twice_or_out_of_state() -> void:
	var run := _run()
	var inst := _on_table(&"real_quartz_cluster")
	_classify(run, inst, GameEnums.Classification.ROCK)
	var cash := run.cash
	var again := service.classify(run, profile, flea, inst, GameEnums.Classification.FAKE)
	assert_false(again.ok)
	assert_eq(again.error_code, &"already_classified")
	assert_eq(run.cash, cash, "no second payout: cannot be sold twice")
	assert_eq(inst.classification(), GameEnums.Classification.ROCK)
	var lot := SpecimenGenerator.new(RngStreams.new(1)).generate_auction_lot(flea)
	assert_eq(service.classify(run, profile, flea, lot, GameEnums.Classification.ROCK).error_code, &"cannot_classify")
	assert_eq(service.classify(run, profile, flea, _on_table(&"real_quartz_cluster"), GameEnums.Classification.UNDECIDED).error_code, &"undecided")
	assert_eq(service.classify(run, profile, flea, null, GameEnums.Classification.ROCK).error_code, &"no_specimen")


func test_identity_is_unchanged_by_the_decision() -> void:
	for decision: GameEnums.Classification in [GameEnums.Classification.ROCK, GameEnums.Classification.FAKE]:
		var inst := _on_table(&"fake_resin_obsidian")
		var reveal := _classify(_run(), inst, decision)
		assert_eq(inst.hidden_identity(), GameEnums.Identity.FAKE)
		assert_eq(reveal.identity, GameEnums.Identity.FAKE)
		assert_eq(reveal.material_name, "Resin")


func test_reveal_flavor_is_filled_in() -> void:
	var reveal := _classify(_run(), _on_table(&"fake_plastic_quartz"), GameEnums.Classification.ROCK)
	assert_false(reveal.flavor.is_empty())
	assert_false(reveal.flavor.contains("{"), "placeholders replaced: " + reveal.flavor)
	assert_false(reveal.display_name.is_empty())


func test_market_profit_always_matches_the_ledger() -> void:
	var gen := SpecimenGenerator.new(RngStreams.new(55))
	var rng := RandomNumberGenerator.new()
	rng.seed = 55
	var exams := ExaminationService.new(reg.tools, engine, EconomyService.new(), rng)
	var run := _run(100)
	for i in 300:
		var inst := gen.generate_free_sample(flea)
		inst.transition_to(GameEnums.SpecimenState.AVAILABLE)
		run.cash += 10 # keep the bot solvent for tests (not recorded: not market income)
		var cash_before := run.cash - 10
		var profit_before := run.ledger.profit()
		exams.examine(run, inst, &"screwdriver")
		var decision := GameEnums.Classification.ROCK if engine.probability_real(inst.hidden_evidence()) >= 0.5 else GameEnums.Classification.FAKE
		service.classify(run, profile, flea, inst, decision)
		assert_eq(run.cash - 10 - cash_before, run.ledger.profit() - profit_before, "every cash change is in the ledger")
	var expected := run.ledger.total(GameEnums.LedgerType.SALE) + run.ledger.total(GameEnums.LedgerType.SCRAP) \
		+ run.ledger.total(GameEnums.LedgerType.BONUS) - run.ledger.total(GameEnums.LedgerType.EXAM_COST) \
		- run.ledger.total(GameEnums.LedgerType.ACQUISITION) - run.ledger.total(GameEnums.LedgerType.PENALTY)
	assert_eq(run.ledger.profit(), expected, "P = S + A - Ct - Ca - P (GDD §9.5)")
	assert_eq(run.correct_classifications + run.false_certifications + run.false_rejections, 300)


func test_permanent_rewards_survive_through_save() -> void:
	var run := _run()
	_classify(run, _on_table(&"real_quartz_cluster"), GameEnums.Classification.ROCK)
	var decoded := SaveCodec.decode_json(SaveCodec.to_json(profile), PlayerProfile.new())
	assert_eq(decoded.profile.research_points, profile.research_points)
	assert_eq(decoded.profile.reputation, 1)
	assert_eq(decoded.profile.discovered_materials, ["quartz"] as Array[String])
	assert_eq(decoded.profile.collection["real_quartz_cluster"], 1)


func test_shipped_rules_match_gdd() -> void:
	var rules := reg.progression_rules
	assert_eq(rules.research_correct, 1)
	assert_eq(rules.research_new_material, 5)
	assert_eq(rules.research_rare, 10)
	assert_eq(rules.research_complete_market, 15)
	assert_eq(rules.research_beat_target_50, 10)
	assert_eq(rules.research_full_run, 40)
	assert_eq(reg.reveal_lines.validate().size(), 0)

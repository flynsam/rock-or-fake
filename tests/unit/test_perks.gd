extends GutTest
## Phase 10: perks (GDD §12). Offers after a cleared market, one chosen,
## effects last for the run.

var reg: ContentRegistry
var flea: MarketDefinition
var engine: EvidenceEngine
var profile: PlayerProfile


func before_all() -> void:
	reg = ContentRegistry.new()
	reg.load_from(ContentRegistry.DEFAULT_ROOT)
	flea = reg.get_market(&"flea_market")
	engine = EvidenceEngine.new(reg.materials)


func before_each() -> void:
	profile = reg.new_profile()


func _rng(seed_value: int) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = seed_value
	return r


func _mods(ids: Array) -> PerkModifiers:
	var perks: Array[PerkDefinition] = []
	for id in ids:
		perks.append(reg.get_perk(StringName(id)))
	return PerkModifiers.from_perks(perks)


func _run_with(ids: Array) -> RunState:
	var tools: Array[String] = []
	for k: StringName in reg.tools:
		tools.append(String(k))
	var run := RunState.new(1, 1000, 100, tools)
	for id in ids:
		run.perk_ids.append(StringName(id))
	run.perk_mods = _mods(ids)
	return run


func _on_table(def_id: StringName, seed_value: int = 1) -> SpecimenInstance:
	var inst := SpecimenFactory.new(_rng(seed_value)).create(reg.get_specimen(def_id))
	inst.attach_evidence(SpecimenGenerator.material_prior(flea.free_pool))
	inst.set_acquisition(GameEnums.AcquisitionSource.FREE_SAMPLE, 0)
	inst.transition_to(GameEnums.SpecimenState.AVAILABLE)
	return inst


func _classify(run: RunState, inst: SpecimenInstance, decision: GameEnums.Classification, rng: RandomNumberGenerator = null) -> RevealResult:
	var service := ClassificationService.new(EconomyService.new(), reg.progression_rules, reg.reveal_lines, rng)
	var r := service.classify(run, profile, flea, inst, decision)
	assert_true(r.ok, r.message)
	return r.data.get("reveal")


func _session(seed_value: int = 3) -> RunSession:
	return RunSession.new(reg, profile, reg.get_run(&"flea_run"), seed_value)


func _right(s: RunSession) -> GameEnums.Classification:
	return GameEnums.Classification.ROCK if s._current.hidden_identity() == GameEnums.Identity.REAL else GameEnums.Classification.FAKE


func _clear_stage(s: RunSession) -> void:
	while not s.is_over():
		if s.can_leave().ok:
			s.leave_market()
			return
		if not s.acquire_free_sample().ok:
			s.close_market()
			return
		s.classify(_right(s))


# --- Content ------------------------------------------------------------------------

func test_gdd_perks_ship_with_all_rarities_and_some_downsides() -> void:
	assert_eq(reg.validate(), PackedStringArray())
	for id in ["lucky_pebble", "suspicious_eyes", "safety_first", "fake_enthusiast", "grandpas_notebook", "greedy_hands"]:
		assert_not_null(reg.get_perk(StringName(id)), "GDD §12.1 perk %s" % id)
	var rarities := {}
	var downsides := 0
	var styles := {}
	for p in reg.perk_list():
		rarities[p.rarity] = true
		styles[p.playstyle] = true
		if not p.downside.is_empty():
			downsides += 1
	assert_eq(rarities.size(), 4, "COMMON..LEGENDARY all used")
	assert_gte(downsides, 2, "GDD §12.3: some perks have real downsides")
	assert_gte(styles.size(), 4, "GDD §12.3: several playstyles")


func test_invalid_perk_is_flagged() -> void:
	var p := PerkDefinition.new()
	p.id = &"broken"
	p.display_name = "Broken"
	p.description = "x"
	var e := PerkEffect.new()
	e.kind = PerkEffect.Kind.LUCKY_DOUBLE_CHANCE
	e.amount = 2.0
	p.effects.append(e)
	assert_false(p.validate().is_empty())


# --- Offers -------------------------------------------------------------------------

func test_offer_is_three_distinct_new_perks_and_deterministic() -> void:
	var active: Array[StringName] = [&"lucky_pebble"]
	var a := PerkDeck.draw(reg.perk_list(), active, 3, _rng(11))
	var b := PerkDeck.draw(reg.perk_list(), active, 3, _rng(11))
	assert_eq(a.size(), 3)
	assert_eq(a, b, "same seed, same offer")
	var ids := {}
	for p in a:
		ids[p.id] = true
		assert_ne(p.id, &"lucky_pebble", "active perks are not offered again")
	assert_eq(ids.size(), 3)


func test_common_perks_show_up_more_than_legendary() -> void:
	var rng := _rng(5)
	var seen := {}
	for i in 2000:
		for p in PerkDeck.draw(reg.perk_list(), [] as Array[StringName], 1, rng):
			seen[p.id] = int(seen.get(p.id, 0)) + 1
	assert_gt(int(seen.get(&"safety_first", 0)), int(seen.get(&"greedy_hands", 0)))
	assert_gt(int(seen.get(&"greedy_hands", 0)), int(seen.get(&"research_grant", 0)))
	assert_gt(int(seen.get(&"research_grant", 0)), 0, "legendary still possible")


func test_cleared_market_offers_perks_and_requires_a_choice() -> void:
	var s := _session(3)
	s.run.cash = 100000
	_clear_stage(s)
	if not s.summary.succeeded():
		pending("seed did not clear stage 1")
		return
	assert_eq(s.perk_offer_views().size(), 3)
	assert_eq(s.start_next_stage().error_code, &"perk_not_chosen")
	assert_eq(s.choose_perk(&"nope").error_code, &"not_offered")
	var pick := s.perk_offer[1].id
	assert_true(s.choose_perk(pick).ok)
	assert_eq(s.run.perk_ids, [pick] as Array[StringName])
	assert_true(s.perk_offer.is_empty())
	assert_true(s.start_next_stage().ok)
	assert_eq(s.active_perk_views()[0].perk_id, pick)


func test_no_offer_when_the_run_ends() -> void:
	var s := _session(9)
	s.acquire_free_sample()
	s.classify(_right(s))
	s.close_market()
	assert_true(s.is_run_over())
	assert_true(s.perk_offer.is_empty(), "a failed market offers nothing")


# --- Effects ------------------------------------------------------------------------

func test_greedy_hands_boosts_sales_and_doubles_penalties() -> void:
	var run := _run_with(["greedy_hands"])
	var real := _on_table(&"real_quartz_cluster")
	var reveal := _classify(run, real, GameEnums.Classification.ROCK)
	assert_eq(reveal.cash_delta, roundi(real.hidden_rolled_value() * 1.5))
	var fake := _on_table(&"fake_glass_quartz")
	var fine := _classify(run, fake, GameEnums.Classification.ROCK)
	assert_eq(fine.cash_delta, -roundi(fake.hidden_rolled_value() * flea.false_certify_penalty_rate * 2.0))


func test_fake_enthusiast_multiplies_scrap() -> void:
	var run := _run_with(["fake_enthusiast"])
	var fake := _on_table(&"fake_glass_quartz")
	var reveal := _classify(run, fake, GameEnums.Classification.FAKE)
	assert_eq(reveal.cash_delta, fake.hidden_definition().scrap_value * 6)


func test_lucky_pebble_doubles_about_one_sale_in_four() -> void:
	var rng := _rng(21)
	var lucky := 0
	for i in 2000:
		var run := _run_with(["lucky_pebble"])
		var inst := _on_table(&"real_quartz_cluster", i)
		var reveal := _classify(run, inst, GameEnums.Classification.ROCK, rng)
		if reveal.lucky:
			lucky += 1
			assert_eq(reveal.cash_delta, inst.hidden_rolled_value() * 2)
	assert_between(lucky, 420, 580, "about 25%")


func test_safety_first_and_demolition_change_destructive_tools_only() -> void:
	var hammer := reg.get_tool(&"hammer")
	var base := EffectiveTool.build(hammer, {} as Dictionary[StringName, int])
	var safe := EffectiveTool.build(hammer, {} as Dictionary[StringName, int])
	_mods(["safety_first"]).apply_to(safe)
	assert_almost_eq(safe.damage.probability, base.damage.probability, 1e-6, "Phase 12: same chance to hit")
	assert_almost_eq(safe.damage.real_severity, base.damage.real_severity * 0.5, 1e-6)
	assert_almost_eq(safe.damage.fake_severity, base.damage.fake_severity * 0.5, 1e-6, "D13: same for real and fake")
	assert_almost_eq(hammer.damage.real_severity, base.damage.real_severity, 1e-6, "definition untouched")
	var demo := EffectiveTool.build(hammer, {} as Dictionary[StringName, int])
	_mods(["demolition_discount"]).apply_to(demo)
	assert_eq(demo.wear_per_use, 0, "destructive tools never wear out")
	assert_almost_eq(demo.damage.probability, base.damage.probability * 1.3, 1e-6)
	var lens := EffectiveTool.build(reg.get_tool(&"magnifier"), {} as Dictionary[StringName, int])
	_mods(["demolition_discount"]).apply_to(lens)
	assert_eq(lens.wear_per_use, 1, "safe tools still wear")


func test_session_uses_perk_adjusted_tools() -> void:
	var s := _session(4)
	s.run.perk_ids.append(&"safety_first")
	s.run.perk_mods = _mods(["safety_first"])
	for v in s.tool_views():
		if v.tool_id == &"hammer":
			assert_almost_eq(v.damage_chance, reg.get_tool(&"hammer").damage.probability, 1e-6)
	var hammer := s._exams.effective_tool(s.run, &"hammer")
	assert_almost_eq(hammer.damage.real_severity, reg.get_tool(&"hammer").damage.real_severity * 0.5, 1e-6)


func test_suspicious_eyes_gives_every_third_specimen_a_free_clue() -> void:
	var s := _session(6)
	s.run.perk_ids.append(&"suspicious_eyes")
	s.run.perk_mods = _mods(["suspicious_eyes"])
	watch_signals(s)
	for i in 3:
		var cash := s.run.cash
		assert_true(s.acquire_free_sample().ok)
		var allowance_after_sample := s.run.allowance
		var history := s._current.examination_history
		if i < 2:
			assert_eq(history.size(), 0)
		else:
			assert_eq(history.size(), 1, "3rd specimen gets a clue")
			assert_eq(history[0].tool_id, &"perk_free_clue")
			assert_eq(s.run.cash, cash, "free")
			assert_eq(s.run.allowance, allowance_after_sample)
			assert_signal_emitted(s, "free_clue_given")
			for v in s.tool_views():
				assert_false(v.blocked_reason.contains("already tested"), "the hunch does not block %s" % v.tool_id)
		s.classify(_right(s))


func test_grandpas_notebook_steadies_readings_on_known_looks() -> void:
	var tools := reg.tools
	var run := _run_with(["grandpas_notebook"])
	var service := ExaminationService.new(tools, engine, EconomyService.new(), _rng(1), DamageSystem.new(_rng(2)), _rng(3))
	var first := _on_table(&"real_quartz_cluster", 1)
	assert_true(service.examine(run, first, &"nail").ok)
	var nail_sd := reg.get_tool(&"nail").measurements[0].noise_sd
	assert_almost_eq(first.examination_history[0].observations[0].measurement.noise_sd, nail_sd, 1e-6, "unknown look: normal")
	_classify(run, first, GameEnums.Classification.ROCK)
	assert_true(run.seen_looks.has(first.appearance().id))
	var second := _on_table(&"fake_glass_quartz", 2)
	assert_eq(second.appearance().id, first.appearance().id, "fakes share the look (no leak)")
	assert_true(service.examine(run, second, &"nail").ok)
	assert_almost_eq(second.examination_history[0].observations[0].measurement.noise_sd, nail_sd * 0.4, 1e-6)


func test_haggler_cuts_auction_prices() -> void:
	var a := AuctionHouse.new(flea, SpecimenGenerator.new(RngStreams.new(4)), _rng(8), null)
	var b := AuctionHouse.new(flea, SpecimenGenerator.new(RngStreams.new(4)), _rng(8), null, 0.6)
	for i in a.lots.size():
		assert_almost_eq(float(b.lots[i].price), a.lots[i].price * 0.6, 1.0)


func test_research_grant_adds_allowance_each_market() -> void:
	var s := _session(3)
	s.run.cash = 100000
	_clear_stage(s)
	if not s.summary.succeeded():
		pending("seed did not clear stage 1")
		return
	s.perk_offer = [reg.get_perk(&"research_grant")] as Array[PerkDefinition]
	assert_true(s.choose_perk(&"research_grant").ok)
	assert_true(s.start_next_stage().ok)
	assert_eq(s.run.allowance, s.market.allowance + 5)


func test_friendly_organiser_halves_the_price_of_time() -> void:
	var s := _session(3)
	assert_eq(s.allowance_price(), 5)
	s.run.perk_ids.append(&"friendly_organiser")
	s.run.perk_mods = _mods(["friendly_organiser"])
	assert_eq(s.allowance_price(), 3, "half of $5, rounded")
	assert_eq(s.allowance_cost_for(2), 3 + 4)
	var cash := s.run.cash
	assert_true(s.buy_allowance().ok)
	assert_eq(s.run.cash, cash - 3)

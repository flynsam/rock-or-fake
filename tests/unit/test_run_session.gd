extends GutTest
## Phase 5: RunSession command API and slice market rules (D4, D7, D10, GDD §9.4, §21 Phase 6 criteria).

var reg: ContentRegistry
var flea: MarketDefinition
var profile: PlayerProfile


func before_all() -> void:
	reg = ContentRegistry.new()
	reg.load_from(ContentRegistry.DEFAULT_ROOT)
	# These tests cover the free-sample rules of one market stage, so the
	# auction board is switched off here (auctions: test_market_loop.gd).
	flea = reg.get_market(&"flea_market").duplicate() as MarketDefinition
	flea.auction_lot_count = 0


func before_each() -> void:
	profile = reg.new_profile()


func _session(seed_value: int = 1, market: MarketDefinition = null) -> RunSession:
	return RunSession.new(reg, profile, market if market != null else flea, seed_value)


## Cheats only for tests: peek at the hidden truth to play perfectly or badly.
func _truth(s: RunSession) -> GameEnums.Identity:
	return (s.get("_current") as SpecimenInstance).hidden_identity()


func _right(s: RunSession) -> GameEnums.Classification:
	return GameEnums.Classification.ROCK if _truth(s) == GameEnums.Identity.REAL else GameEnums.Classification.FAKE


func _wrong(s: RunSession) -> GameEnums.Classification:
	return GameEnums.Classification.FAKE if _truth(s) == GameEnums.Identity.REAL else GameEnums.Classification.ROCK


func test_market_starts_with_configured_resources() -> void:
	var s := _session()
	assert_eq(s.run.cash, 100)
	assert_eq(s.run.allowance, 30)
	assert_eq(s.market_profit(), 0)
	assert_false(s.has_specimen())
	assert_false(s.is_over())
	assert_eq(profile.best_stats["runs_started"], 1)


func test_free_sample_uses_allowance_and_puts_specimen_on_table() -> void:
	var s := _session()
	watch_signals(s)
	var r := s.acquire_free_sample()
	assert_true(r.ok)
	assert_eq(s.run.allowance, 29)
	assert_eq(s.run.cash, 100, "free samples cost no cash")
	assert_true(s.has_specimen())
	assert_signal_emitted(s, "specimen_acquired")
	assert_eq(s.current_view().state, GameEnums.SpecimenState.AVAILABLE)


func test_one_specimen_at_a_time() -> void:
	var s := _session()
	s.acquire_free_sample()
	var again := s.acquire_free_sample()
	assert_false(again.ok)
	assert_eq(again.error_code, &"specimen_on_table")
	assert_eq(s.run.allowance, 29)


func test_examine_and_classify_through_session() -> void:
	var s := _session()
	watch_signals(s)
	s.acquire_free_sample()
	assert_true(s.examine(&"screwdriver").ok)
	assert_signal_emitted(s, "examination_completed")
	assert_eq(s.run.allowance, 28)
	assert_eq(s.run.cash, 100, "D16: tools cost no cash per use")
	# Hardness always; the coating check only if this scratch damaged it.
	var damaged := s.current_view().condition < 1.0
	assert_eq(s.current_view().clues.size(), 2 if damaged else 1)
	var r := s.classify(_right(s))
	assert_true(r.ok)
	assert_signal_emitted(s, "specimen_classified")
	assert_false(s.has_specimen())
	assert_not_null(s.last_reveal)
	assert_true(s.last_reveal.is_correct())


func test_tool_views_are_safe_and_reflect_ownership() -> void:
	var s := _session()
	var views := s.tool_views()
	assert_eq(views.size(), reg.tools.size())
	for v in views:
		assert_eq(v.owned, profile.owns_tool(String(v.tool_id)))
		assert_false(v.usable_now, "nothing on the table yet")
	assert_eq(views[0].generation, 1, "starting tools listed first")
	s.acquire_free_sample()
	for v in s.tool_views():
		assert_eq(v.usable_now, v.owned)


func test_free_sample_limit() -> void:
	var limited := flea.duplicate() as MarketDefinition
	limited.free_sample_limit = 2
	var s := _session(1, limited)
	s.acquire_free_sample()
	s.classify(_right(s))
	s.acquire_free_sample()
	s.classify(_right(s))
	assert_true(s.is_over(), "no free samples left and nothing on the table: market ends")


func test_market_fails_when_allowance_runs_out_below_target() -> void:
	var s := _session(3)
	watch_signals(s)
	while not s.is_over():
		assert_true(s.acquire_free_sample().ok)
		assert_true(s.classify(_wrong(s)).ok)
	assert_signal_emitted(s, "market_ended")
	assert_false(s.summary.succeeded())
	assert_lt(s.summary.profit, s.summary.target)
	assert_eq(s.run.allowance, 20, "free sample cap (10) ended it first")
	assert_false(s.acquire_free_sample().ok)
	assert_eq(s.acquire_free_sample().error_code, &"market_over")


func test_allowance_exhaustion_ends_market() -> void:
	# Raise the sample cap so allowance, not the cap, is what runs out.
	var roomy := flea.duplicate() as MarketDefinition
	roomy.free_sample_limit = 100
	roomy.allowance_price_base = 100000 # and buying more time is out of reach
	var s := _session(4, roomy)
	while not s.is_over():
		s.acquire_free_sample()
		while s.run.allowance > 0 and s.examine(_pick_usable_tool(s)).ok:
			pass
		s.classify(_wrong(s))
	assert_eq(s.run.allowance, 0)
	assert_string_contains(s.summary.reason, "Allowance")


func _pick_usable_tool(s: RunSession) -> StringName:
	for v in s.tool_views():
		if v.usable_now:
			return v.tool_id
	return &"none"


func test_specimen_on_table_can_still_be_classified_with_zero_allowance() -> void:
	var tight := flea.duplicate() as MarketDefinition
	tight.allowance = 1
	var s := _session(5, tight)
	s.acquire_free_sample()
	assert_eq(s.run.allowance, 0)
	assert_false(s.is_over(), "market waits for the decision")
	assert_true(s.classify(_right(s)).ok)
	assert_false(s.is_over(), "cash can still buy time, so the market stays open")
	assert_true(s.buy_allowance().ok)
	assert_eq(s.run.allowance, 1)
	assert_true(s.acquire_free_sample().ok)


func test_buying_allowance_costs_more_each_time_and_counts_as_a_cost() -> void:
	var s := _session(5)
	var cash := s.run.cash
	assert_eq(s.allowance_price(), 5)
	assert_true(s.buy_allowance().ok)
	assert_eq(s.allowance_price(), 8)
	assert_true(s.buy_allowance().ok)
	assert_eq(s.run.cash, cash - 13)
	assert_eq(s.run.allowance, 32)
	assert_eq(s.market_profit(), -13)
	s.run.cash = 5
	assert_eq(s.buy_allowance().error_code, &"insufficient_cash")


func test_market_ends_when_out_of_allowance_and_cash() -> void:
	var tight := flea.duplicate() as MarketDefinition
	tight.allowance = 1
	var s := _session(5, tight)
	s.run.cash = 3
	s.acquire_free_sample()
	assert_true(s.classify(_wrong(s)).ok)
	assert_true(s.is_over(), "no allowance and no cash to buy any: the market closes")


func test_tool_copies_stack_and_carry_over() -> void:
	var s := _session(5)
	var before := s.profile.uses_left("nail")
	assert_eq(before, 8, "starter copy")
	var cash := s.run.cash
	assert_true(s.buy_tool_copy(&"nail").ok)
	assert_eq(s.profile.uses_left("nail"), 16)
	assert_eq(s.run.cash, cash - 6)
	assert_eq(s.market_profit(), -6, "tool purchases are a market cost")
	s.acquire_free_sample()
	assert_true(s.examine(&"nail").ok)
	assert_eq(s.profile.uses_left("nail"), 15, "wear lands on the profile")
	assert_eq(s.buy_tool_copy(&"magnet").error_code, &"tool_not_owned")
	s.run.cash = -40
	assert_eq(s.buy_tool_copy(&"nail").error_code, &"insufficient_cash")
	s.classify(_right(s))
	var next := RunSession.new(reg, s.profile, flea, 77)
	assert_eq(next.run.uses_left(&"nail"), 15, "stock carries into the next run")


func test_perfect_play_reaches_target_and_can_leave() -> void:
	var s := _session(6)
	watch_signals(s)
	assert_false(s.can_leave().ok)
	while not s.target_reached_once and not s.is_over():
		s.acquire_free_sample()
		s.classify(_right(s))
	assert_true(s.target_reached_once, "perfect free-sample play reaches $300")
	assert_signal_emitted(s, "target_reached")
	assert_false(s.is_over(), "reaching the target does not end the market (D4)")
	var rp_before := profile.research_points
	assert_true(s.leave_market().ok)
	assert_true(s.summary.succeeded())
	assert_gte(profile.research_points, rp_before + reg.progression_rules.research_complete_market)
	assert_eq(profile.best_stats["best_stage"], 1)


func test_cannot_leave_with_specimen_on_table_or_below_target() -> void:
	var s := _session(7)
	while not s.target_reached_once:
		s.acquire_free_sample()
		s.classify(_right(s))
	s.acquire_free_sample()
	assert_eq(s.leave_market().error_code, &"specimen_on_table")
	s.classify(_right(s))
	# Drop below target with an expensive mistake, then leaving is refused (judged at exit).
	while s.market_profit() >= s.profit_target() and not s.is_over():
		s.acquire_free_sample()
		if _truth(s) == GameEnums.Identity.FAKE:
			s.classify(GameEnums.Classification.ROCK)
		else:
			s.classify(GameEnums.Classification.FAKE)
	if not s.is_over():
		assert_eq(s.leave_market().error_code, &"target_not_met")


func test_success_judged_at_exit_when_allowance_runs_out() -> void:
	var s := _session(8)
	while not s.is_over():
		s.acquire_free_sample()
		s.classify(_right(s))
	assert_eq(s.summary.succeeded(), s.summary.profit >= s.summary.target)
	assert_true(s.summary.succeeded())


func test_no_duplicate_market_completion() -> void:
	var s := _session(9)
	watch_signals(s)
	while not s.target_reached_once:
		s.acquire_free_sample()
		s.classify(_right(s))
	s.leave_market()
	var rp := profile.research_points
	assert_false(s.leave_market().ok)
	assert_eq(profile.research_points, rp)
	assert_signal_emit_count(s, "market_ended", 1)
	assert_false(s.classify(GameEnums.Classification.ROCK).ok)
	assert_false(s.examine(&"screwdriver").ok)


func test_summary_is_auditable() -> void:
	var s := _session(10)
	while not s.is_over():
		s.acquire_free_sample()
		s.examine(&"nail")
		s.classify(_right(s) if s.free_samples_used % 3 != 0 else _wrong(s))
	var sm := s.summary
	assert_eq(sm.sales + sm.scrap + sm.bonuses - (sm.tool_purchases + sm.allowance_purchases) - sm.acquisition_costs - sm.penalties, sm.profit)
	assert_eq(sm.profit, s.run.ledger.profit())
	assert_eq(sm.ledger_lines.size(), s.run.ledger.entries.size())
	assert_eq(sm.specimens_classified, s.free_samples_used)


func test_same_seed_same_market() -> void:
	var a := _session(42)
	var b := RunSession.new(reg, reg.new_profile(), flea, 42)
	for i in 5:
		a.acquire_free_sample()
		b.acquire_free_sample()
		assert_eq(a.current_view().public_name, b.current_view().public_name)
		a.examine(&"screwdriver")
		b.examine(&"screwdriver")
		assert_eq(a.current_view().clues, b.current_view().clues)
		a.classify(GameEnums.Classification.FAKE)
		b.classify(GameEnums.Classification.FAKE)
	assert_eq(a.run.cash, b.run.cash)


func test_signal_payloads_never_carry_hidden_data() -> void:
	var s := _session(11)
	var seen := []
	s.specimen_acquired.connect(func(v: SpecimenView) -> void: seen.append(v))
	s.examination_completed.connect(func(v: SpecimenView, _c: Array[Clue]) -> void: seen.append(v))
	s.acquire_free_sample()
	s.examine(&"screwdriver")
	assert_eq(seen.size(), 2)
	for v: Object in seen:
		assert_true(v is SpecimenView)

extends GutTest
## Phase 8: multi-stage runs (D3-D5), auctions (GDD §8.2) and run summaries
## (GDD §21 "Market tests").

var reg: ContentRegistry
var flea_run: RunDefinition
var profile: PlayerProfile


func before_all() -> void:
	reg = ContentRegistry.new()
	reg.load_from(ContentRegistry.DEFAULT_ROOT)
	flea_run = reg.get_run(&"flea_run")


func before_each() -> void:
	profile = reg.new_profile()


func _session(seed_value: int = 1, plan: Resource = null) -> RunSession:
	return RunSession.new(reg, profile, plan if plan != null else flea_run, seed_value)


func _right(s: RunSession) -> GameEnums.Classification:
	return GameEnums.Classification.ROCK if s._current.hidden_identity() == GameEnums.Identity.REAL else GameEnums.Classification.FAKE


func _wrong(s: RunSession) -> GameEnums.Classification:
	return GameEnums.Classification.FAKE if _right(s) == GameEnums.Classification.ROCK else GameEnums.Classification.ROCK


## Gets a specimen any legal way: free sample first, else the cheapest lot.
func _acquire(s: RunSession) -> bool:
	if s.acquire_free_sample().ok:
		return true
	var best := ""
	var price := 1 << 30
	for v in s.auction_views():
		if v.can_buy and v.price < price:
			best = v.lot_id
			price = v.price
	return best != "" and s.buy_lot(best).ok


## Cheating bot: always right, leaves as soon as the target is met.
func _clear_stage(s: RunSession) -> void:
	while not s.is_over():
		if s.can_leave().ok:
			s.leave_market()
			return
		assert_true(_acquire(s), "an action is available while the stage is open")
		s.classify(_right(s))


## Takes the first perk on offer (a cleared stage always offers some), then moves on.
func _next(s: RunSession) -> ActionResult:
	if not s.perk_offer.is_empty():
		s.choose_perk(s.perk_offer[0].id)
	return s.start_next_stage()


# --- Run structure ---------------------------------------------------------------

func test_flea_run_has_three_stages_with_rising_targets() -> void:
	assert_eq(reg.validate(), PackedStringArray())
	assert_eq(flea_run.stages.size(), 3)
	var targets := []
	for st in flea_run.stages:
		targets.append(st.target())
	assert_eq(targets, [350, 750, 1200])
	assert_true(flea_run.cumulative_targets, "D14: targets are run-profit milestones")


func test_run_starts_on_stage_one_with_configured_resources() -> void:
	var s := _session()
	assert_eq(s.stage_number(), 1)
	assert_eq(s.stage_count(), 3)
	assert_eq(s.run.cash, 100)
	assert_eq(s.run.allowance, 30)
	assert_eq(s.profit_target(), 350)
	assert_false(s.is_over())
	assert_false(s.is_run_over())
	assert_eq(s.auction_views().size(), 3)


func test_cleared_stage_moves_on_with_cash_carried_and_allowance_reset() -> void:
	var s := _session(3)
	watch_signals(s)
	_clear_stage(s)
	assert_true(s.summary.succeeded())
	assert_false(s.summary.ends_run)
	assert_false(s.is_run_over())
	var cash := s.run.cash
	assert_eq(s.examine(&"nail").error_code, &"market_over")
	assert_true(_next(s).ok)
	assert_signal_emit_count(s, "stage_started", 1, "stage 1 started in the constructor, before watching")
	assert_eq(s.stage_number(), 2)
	assert_eq(s.run.cash, cash, "D3: cash carries over")
	assert_eq(s.run.allowance, 30 + s.run.perk_mods.allowance_bonus, "allowance resets (plus any Research Grant)")
	assert_eq(s.free_samples_used, 0)
	assert_eq(s.market_profit(), 0, "stage profit starts from zero")
	var banked := s.run.stage_ledgers[0].profit()
	assert_eq(s.run_profit(), banked, "run profit keeps stage 1")
	assert_eq(s.stage_goal(), 750)
	assert_eq(s.profit_target(), maxi(0, 750 - banked), "D14: only what's missing to $750")
	assert_false(s.target_reached_once)
	assert_null(s.summary)
	assert_eq(s.run.stage_ledgers.size(), 1)


func test_next_stage_only_after_a_cleared_stage() -> void:
	var s := _session(4)
	assert_eq(s.start_next_stage().error_code, &"stage_running")
	_clear_stage(s)
	assert_eq(s.start_next_stage().error_code, &"perk_not_chosen", "GDD §12: pick a perk first")
	assert_true(_next(s).ok)
	assert_eq(s.start_next_stage().error_code, &"stage_running")


func test_failed_stage_ends_the_run() -> void:
	var s := _session(5)
	watch_signals(s)
	while not s.is_over():
		_acquire(s)
		s.classify(_wrong(s))
	assert_false(s.summary.succeeded())
	assert_true(s.summary.ends_run)
	assert_true(s.is_run_over())
	assert_signal_emitted(s, "run_ended")
	assert_false(s.run_summary.completed)
	assert_eq(s.run_summary.stages_cleared, 0)
	assert_eq(s.start_next_stage().error_code, &"run_over")
	assert_eq(s.run_summary.savings_banked, maxi(0, s.run_summary.total_profit))


## The shipped targets are a balance question (see BALANCING_NOTES); run
## mechanics are tested on an easy 3-stage plan.
func _easy_run() -> RunDefinition:
	var plan := flea_run.duplicate(true) as RunDefinition
	for st in plan.stages:
		st.profit_target = 150
	return plan


func test_full_run_completes_and_banks_profit() -> void:
	var s := _session(6, _easy_run())
	var research_before := profile.research_points
	for stage in 3:
		_clear_stage(s)
		assert_true(s.summary.succeeded(), "stage %d" % (stage + 1))
		if stage < 2:
			assert_true(_next(s).ok)
	assert_true(s.is_run_over())
	var r := s.run_summary
	assert_true(r.completed)
	assert_eq(r.stages_cleared, 3)
	assert_eq(r.stage_summaries.size(), 3)
	assert_eq(r.total_profit, r.cash_end - r.cash_start, "run profit = sum of stage ledgers = cash change")
	var stage_sum := 0
	for st in r.stage_summaries:
		stage_sum += st.profit
	assert_eq(stage_sum, r.total_profit)
	assert_eq(r.savings_banked, r.total_profit)
	assert_eq(profile.savings, r.total_profit)
	assert_eq(profile.best_stats["best_stage"], 3)
	assert_eq(profile.best_stats["runs_completed"], 1)
	assert_gte(profile.research_points - research_before, 3 * reg.progression_rules.research_complete_market)


func test_stage_summary_counts_only_its_own_stage() -> void:
	var s := _session(7, _easy_run())
	_clear_stage(s)
	var first := s.summary.specimens_classified
	_next(s)
	_clear_stage(s)
	assert_eq(s.summary.specimens_classified + first, s.run.correct_classifications)
	assert_eq(s.summary.ledger_lines.size(), s.run.ledger.entries.size())


# --- Auctions ----------------------------------------------------------------------

func test_buying_a_lot_costs_cash_and_two_allowance() -> void:
	var s := _session(8)
	watch_signals(s)
	var lot := s.auction_views()[0]
	var cash := s.run.cash
	var r := s.buy_lot(lot.lot_id)
	assert_true(r.ok, r.message)
	assert_eq(s.run.cash, cash - lot.price)
	assert_eq(s.run.allowance, 28)
	assert_eq(s.market_profit(), -lot.price)
	assert_eq(s.run.ledger.entries[0].type, GameEnums.LedgerType.ACQUISITION)
	assert_eq(s.current_view().acquired_from, GameEnums.AcquisitionSource.AUCTION)
	assert_eq(s.current_view().public_name, lot.public_name)
	assert_signal_emitted(s, "auction_board_changed")
	assert_eq(s.auction_views().size(), 3, "a fresh lot replaces the bought one")
	assert_null(s.auctions.get_lot(lot.lot_id))


func test_auction_rules_block_invalid_purchases() -> void:
	var s := _session(9)
	var lots := s.auction_views()
	assert_eq(s.buy_lot("nope").error_code, &"unknown_lot")
	s.acquire_free_sample()
	assert_eq(s.buy_lot(lots[0].lot_id).error_code, &"specimen_on_table")
	s.classify(_right(s))
	s.run.cash = 0
	assert_eq(s.buy_lot(s.auction_views()[0].lot_id).error_code, &"insufficient_cash")
	s.run.cash = 100000
	s.run.allowance = 1
	assert_eq(s.buy_lot(s.auction_views()[0].lot_id).error_code, &"insufficient_allowance")
	assert_false(s.auction_views()[0].can_buy)


func test_lot_prices_follow_the_market_factors() -> void:
	var s := _session(10)
	var m := s.market
	for i in 60:
		for lot in s.auctions.lots:
			var ratio := float(lot.price) / lot.instance.hidden_rolled_value()
			assert_between(ratio, m.auction_price_min_factor - 0.02, m.auction_price_max_factor + 0.02)
		s.run.cash = 100000
		s.run.allowance = 20
		var r := s.buy_lot(s.auctions.lots[0].lot_id)
		assert_true(r.ok)
		s.classify(GameEnums.Classification.FAKE)


func test_lot_views_never_carry_hidden_data() -> void:
	var s := _session(11)
	var forbidden := ["instance", "identity", "material", "definition", "rolled_value", "value", "rarity"]
	for v in s.auction_views():
		for p: Dictionary in v.get_property_list():
			assert_false(forbidden.has(p["name"]), "AuctionLotView exposes %s" % p["name"])


func test_sellers_claim_the_real_thing_for_reals_and_fakes_alike() -> void:
	var s := _session(12)
	var real_names := {}
	for sp: SpecimenDefinition in reg.specimens.values():
		if sp.get_identity() == GameEnums.Identity.REAL:
			real_names[sp.display_name] = sp.appearance.id
	var seen_identity := {}
	for i in 80:
		for lot in s.auctions.lots:
			assert_true(real_names.has(lot.claimed_name), "claim names a real specimen: %s" % lot.claimed_name)
			assert_eq(real_names[lot.claimed_name], lot.instance.appearance().id, "claim matches the look")
			assert_false(lot.seller_note.is_empty())
			assert_false(lot.seller_note.contains("{claim}"))
			seen_identity[lot.instance.hidden_identity()] = true
		s.run.cash = 100000
		s.run.allowance = 20
		s.buy_lot(s.auctions.lots[0].lot_id)
		s.classify(GameEnums.Classification.FAKE)
	assert_eq(seen_identity.size(), 2, "the board offers both reals and fakes")


func test_stage_stays_open_while_a_lot_is_affordable() -> void:
	var s := _session(13)
	for i in s.market.free_sample_limit:
		s.acquire_free_sample()
		s.classify(_right(s))
	assert_false(s.can_acquire_free_sample().ok)
	if s.market_profit() < s.profit_target() and s.run.allowance >= 2 and s.run.cash >= s.auctions.cheapest_price():
		assert_false(s.is_over(), "auctions are still possible")


func test_auction_net_is_reported() -> void:
	var m := reg.get_market(&"flea_market").duplicate() as MarketDefinition
	m.allowance = 2
	m.free_sample_limit = 0
	m.allowance_price_base = 100000 # no buying more time in this test
	var s := _session(14, m)
	var lot := s.auction_views()[0]
	assert_true(s.buy_lot(lot.lot_id).ok)
	var real := s._current.hidden_identity() == GameEnums.Identity.REAL
	var value := s._current.hidden_rolled_value()
	var scrap := s._current.hidden_definition().scrap_value
	s.classify(_right(s))
	assert_true(s.is_run_over(), "no allowance left: the one-stage run ends")
	assert_eq(s.run_summary.auctions_bought, 1)
	assert_eq(s.run_summary.auction_net, (value if real else scrap) - lot.price)


func test_same_seed_same_board_and_run() -> void:
	var a := _session(42)
	var b := RunSession.new(reg, reg.new_profile(), flea_run, 42)
	for i in 3:
		assert_eq(a.auction_views()[i].price, b.auction_views()[i].price)
		assert_eq(a.auction_views()[i].seller_note, b.auction_views()[i].seller_note)
	a.buy_lot(a.auction_views()[1].lot_id)
	b.buy_lot(b.auction_views()[1].lot_id)
	a.examine(&"screwdriver")
	b.examine(&"screwdriver")
	assert_eq(a.current_view().clues, b.current_view().clues)


func test_buying_auctions_never_changes_free_samples() -> void:
	# Auctions use their own random stream (D-tech): buying lots never shifts
	# which free samples appear.
	var a := _session(50)
	var b := _session(50)
	b.run.cash = 100000
	b.buy_lot(b.auction_views()[0].lot_id)
	b.classify(GameEnums.Classification.FAKE)
	for i in 4:
		a.acquire_free_sample()
		b.acquire_free_sample()
		assert_eq(a._current.hidden_definition().id, b._current.hidden_definition().id)
		a.classify(GameEnums.Classification.FAKE)
		b.classify(GameEnums.Classification.FAKE)


# --- Closing early, cumulative targets ----------------------------------------------

func test_close_market_below_target_fails_the_run() -> void:
	var s := _session(60)
	s.acquire_free_sample()
	assert_eq(s.close_market().error_code, &"specimen_on_table")
	s.classify(_right(s))
	assert_true(s.close_market().ok)
	assert_true(s.is_over())
	assert_false(s.summary.succeeded())
	assert_true(s.is_run_over())
	assert_eq(s.close_market().error_code, &"market_over")


func test_close_market_at_target_counts_as_cleared() -> void:
	var s := _session(61, _easy_run())
	while s.market_profit() < s.profit_target():
		_acquire(s)
		s.classify(_right(s))
	assert_true(s.close_market().ok)
	assert_true(s.summary.succeeded())
	assert_false(s.is_run_over())


func test_cumulative_targets_count_earlier_profit() -> void:
	var s := _session(62)
	assert_eq(s.profit_target(), 350)
	_clear_stage(s)
	var banked := s.summary.profit
	_next(s)
	assert_eq(s.profit_target(), maxi(0, 750 - banked), "stage 2 needs only what's missing to $750")


func test_per_stage_targets_still_supported() -> void:
	var plan := flea_run.duplicate(true) as RunDefinition
	plan.cumulative_targets = false
	var s := _session(62, plan)
	_clear_stage(s)
	_next(s)
	assert_eq(s.profit_target(), 750, "each stage needs its own target")


func test_simulation_uses_the_real_game_and_never_the_save() -> void:
	var runner := SimRunner.new(reg, flea_run)
	var bots := SimBot.roster()
	assert_gte(bots.size(), 7)
	var stats := runner.batch(bots["hasty"], 20, 7)
	assert_eq(stats.runs, 20)
	assert_gt(stats.specimens, 0)
	assert_eq(stats.correct + stats.false_cert + stats.false_rej, stats.classified())
	assert_eq(runner.batch(bots["hasty"], 20, 7).total_profit, stats.total_profit, "seeded: reproducible")
	var per := runner.campaign(bots["hasty"], 3, 2, "spread")
	assert_eq(per.size(), 2)
	assert_eq(per[1].runs, 3)

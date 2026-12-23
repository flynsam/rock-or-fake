extends GutTest
## Market twists, customer orders, hot streaks, Double Down and the Daily Dig.

var reg: ContentRegistry


func before_all() -> void:
	reg = ContentRegistry.new()
	reg.load_from(ContentRegistry.DEFAULT_ROOT)


func _session(seed_value: int = 1, chips_from: int = 1) -> RunSession:
	var plan := reg.get_run(&"flea_run").duplicate() as RunDefinition
	plan.chips_from_stage = chips_from
	return RunSession.new(reg, reg.new_profile(), plan, seed_value)


## Test-only peek at the hidden truth.
func _real(s: RunSession) -> bool:
	return (s.get("_current") as SpecimenInstance).hidden_identity() == GameEnums.Identity.REAL


func _call(s: RunSession, right: bool, double_down: bool = false) -> RevealResult:
	assert_true(s.acquire_free_sample().ok)
	var say_rock := _real(s) == right
	assert_true(s.classify(GameEnums.Classification.ROCK if say_rock else GameEnums.Classification.FAKE, double_down).ok)
	return s.last_reveal


## Puts specimens on the table until one is of the wanted kind.
func _table(s: RunSession, real: bool) -> void:
	for i in 60:
		s.run.allowance = 30
		s.free_samples_used = 0
		assert_true(s.acquire_free_sample().ok)
		if _real(s) == real:
			return
		s.classify(GameEnums.Classification.FAKE)
	fail_test("no such specimen turned up")


func test_shipped_twists_and_customers_are_valid() -> void:
	assert_eq(reg.validate().size(), 0, "content is valid")
	assert_eq(reg.twist_list().size(), 6)
	assert_eq(reg.customer_list().size(), 6)
	for t in reg.twist_list():
		assert_false(t.effects.is_empty(), "%s does something" % t.id)
		assert_false(t.upside.is_empty())
		assert_false(t.catch_text.is_empty(), "%s has a catch" % t.id)


func test_first_market_has_no_twist_and_later_ones_do() -> void:
	for seed_value in 20:
		var s := _session(seed_value)
		assert_null(s.twist)
		var last: MarketTwist = null
		for stage in [1, 2]:
			s.stage_index = stage
			s.call("_roll_surprises")
			assert_not_null(s.twist)
			assert_ne(s.twist, last, "never the same twist twice in a row")
			last = s.twist


func test_twist_effects_reach_the_modifiers_and_leave_again() -> void:
	var s := _session()
	var plain := s.allowance_price()
	s.twist = reg.twist_list().filter(func(t: MarketTwist) -> bool: return t.id == &"geology_club")[0]
	s.call("_refresh_modifiers")
	assert_eq(s.allowance_price(), plain * 2, "the club's catch: allowance costs double")
	s.twist = null
	s.call("_refresh_modifiers")
	assert_eq(s.allowance_price(), plain)


func test_same_seed_gives_same_surprises() -> void:
	for seed_value in 10:
		var a := _session(seed_value)
		var b := _session(seed_value)
		assert_eq(a.order.customer_id, b.order.customer_id)
		assert_eq(a.order.appearance_id, b.order.appearance_id)


func test_early_customers_only_in_the_first_market() -> void:
	for seed_value in 60:
		assert_lte(_session(seed_value).order.bonus, 20, "big orders start in market 2")


func test_order_pays_once_for_a_real_match() -> void:
	var s := _session()
	watch_signals(s)
	_table(s, true)
	var view := s.current_view()
	s.order.appearance_id = view.appearance_id
	s.order.min_condition = 1.0
	s.order.filled = false
	var before := s.run.cash
	s.classify(GameEnums.Classification.ROCK)
	assert_eq(s.last_reveal.order_bonus, s.order.bonus)
	assert_eq(s.run.cash - before, s.last_reveal.cash_delta + s.order.bonus, "bonus comes on top of the sale")
	assert_true(s.order.filled)
	assert_signal_emitted(s, "order_filled")
	assert_false(s.order.matches(view.appearance_id, 1.0), "only paid once")


func test_order_ignores_fakes_damage_and_rejects() -> void:
	var s := _session()
	_table(s, false)
	s.order.appearance_id = s.current_view().appearance_id
	s.order.min_condition = 0.0
	s.order.filled = false
	s.classify(GameEnums.Classification.ROCK)
	assert_eq(s.last_reveal.order_bonus, 0, "a certified fake fills nothing")
	_table(s, true)
	s.order.appearance_id = s.current_view().appearance_id
	s.order.filled = false
	s.classify(GameEnums.Classification.FAKE)
	assert_eq(s.last_reveal.order_bonus, 0, "nor does a rejected real one")
	s.order.min_condition = 1.0
	assert_false(s.order.matches(s.order.appearance_id, 0.9), "too damaged")


func test_streak_earns_a_chip_and_a_mistake_resets_it() -> void:
	var s := _session()
	var per := reg.progression_rules.streak_per_chip
	for i in per:
		s.run.allowance = 30
		s.free_samples_used = 0
		var r := _call(s, true)
		assert_eq(r.streak, i + 1)
		assert_eq(r.chip_earned, i == per - 1)
	assert_eq(s.run.chips, 1)
	_call(s, false)
	assert_eq(s.run.streak, 0)
	assert_eq(s.run.chips, 1, "earned chips are kept")
	assert_eq(s.run.best_streak, per)
	assert_eq(s.profile.best_stats["best_streak"], per)
	assert_eq(s.run.call_log.size(), per + 1)


func test_chips_are_capped_and_wait_for_their_market() -> void:
	var s := _session(1, 2)
	for i in 10:
		s.run.allowance = 30
		s.free_samples_used = 0
		_call(s, true)
	assert_eq(s.run.chips, 0, "chips start in market 2")
	s = _session()
	for i in reg.progression_rules.streak_per_chip * (s.max_chips() + 1):
		s.run.allowance = 30
		s.free_samples_used = 0
		_call(s, true)
	assert_eq(s.run.chips, s.max_chips())


func test_double_down_doubles_sale_and_fine() -> void:
	for real: bool in [true, false]:
		var plain := _session(5)
		var doubled := _session(5)
		doubled.run.chips = 1
		_table(plain, real)
		_table(doubled, real)
		plain.order = null
		doubled.order = null
		plain.classify(GameEnums.Classification.ROCK)
		doubled.classify(GameEnums.Classification.ROCK, true)
		assert_true(doubled.last_reveal.doubled)
		assert_almost_eq(doubled.last_reveal.cash_delta, plain.last_reveal.cash_delta * 2, 1)
		assert_eq(doubled.run.chips, 0)


func test_double_down_needs_a_chip_and_is_free_on_a_reject() -> void:
	var s := _session()
	s.acquire_free_sample()
	assert_false(s.classify(GameEnums.Classification.ROCK, true).ok)
	assert_true(s.has_specimen(), "a refused command changes nothing")
	s.run.chips = 1
	assert_true(s.classify(GameEnums.Classification.FAKE, true).ok)
	assert_eq(s.run.chips, 1, "rejecting never burns the chip")


func test_daily_dig_is_one_scored_try_a_day() -> void:
	var p := reg.new_profile()
	assert_true(DailyDig.begin(p, 100))
	DailyDig.finish(p, 100, 220)
	assert_false(DailyDig.begin(p, 100), "the second go is practice")
	assert_eq(p.best_stats["daily_score"], 220)
	assert_true(DailyDig.begin(p, 101))
	assert_eq(DailyDig.day_streak(p, 101), 2)
	assert_eq(DailyDig.day_streak(p, 102), 2, "still alive the next day")
	assert_eq(DailyDig.day_streak(p, 103), 0, "a missed day ends it")
	DailyDig.finish(p, 101, -40)
	assert_eq(p.best_stats["daily_score"], 0)
	assert_eq(p.best_stats["daily_best"], 220)


func test_daily_dig_is_the_same_for_everyone() -> void:
	var plan := reg.get_run(DailyDig.RUN_ID)
	var a := RunSession.new(reg, reg.new_profile(), plan, DailyDig.seed_for(20000))
	var b := RunSession.new(reg, reg.new_profile(), plan, DailyDig.seed_for(20000))
	assert_eq(a.twist, b.twist)
	assert_not_null(a.twist)
	assert_eq(a.order.request, b.order.request)
	# Testing one rock in between must not change which rocks come next.
	for i in 4:
		a.acquire_free_sample()
		b.acquire_free_sample()
		a.examine(&"hammer")
		assert_eq(a.current_view().public_name, b.current_view().public_name)
		a.classify(GameEnums.Classification.FAKE)
		b.classify(GameEnums.Classification.FAKE)
	assert_ne(DailyDig.seed_for(1), DailyDig.seed_for(2))


func test_daily_leaves_permanent_progress_alone() -> void:
	var p := SaveManager.profile
	var backup := p.best_stats.duplicate(true)
	var research := p.research_points
	var stock := p.tool_stock.duplicate()
	var s := GameManager.start_daily(12345)
	assert_true(GameManager.daily_scored)
	assert_ne(s.profile, p)
	s.acquire_free_sample()
	s.examine(&"nail")
	s.classify(GameEnums.Classification.FAKE)
	s.close_market()
	assert_eq(p.research_points, research)
	assert_eq(p.tool_stock, stock)
	assert_eq(int(p.best_stats["daily_day"]), 12345)
	assert_eq(p.best_stats["runs_started"], backup["runs_started"])
	p.best_stats = backup
	SaveManager.save_profile()
	GameManager.return_to_menu()


func test_share_text_has_no_spoilers() -> void:
	var r := RunSummary.new()
	r.total_profit = -12
	r.call_log = [CallMark.create(GameEnums.Outcome.CORRECT_ROCK, false), CallMark.create(GameEnums.Outcome.CORRECT_ROCK, true),
		CallMark.create(GameEnums.Outcome.FALSE_CERTIFY, true), CallMark.create(GameEnums.Outcome.FALSE_CERTIFY, false), CallMark.create(GameEnums.Outcome.FALSE_REJECT, false)]
	assert_eq(DailyDig.share_text(r, 0), "Rock or Fake · Daily Dig 1970-01-01\n🟩💎💥🟥🟨\n-$12 profit")


func test_proof_reward_needs_a_test_and_a_real_catch() -> void:
	var s := _session()
	_table(s, false)
	s.classify(GameEnums.Classification.FAKE)
	assert_eq(s.last_reveal.proof_reward, 0, "a lucky guess earns scrap only")
	_table(s, false)
	assert_true(s.examine(&"nail").ok)
	var before := s.run.cash
	s.classify(GameEnums.Classification.FAKE)
	assert_eq(s.last_reveal.proof_reward, reg.progression_rules.proof_reward_for(s.run.streak))
	assert_eq(s.run.cash - before, s.last_reveal.cash_delta + s.last_reveal.proof_reward)
	_table(s, true)
	assert_true(s.examine(&"nail").ok)
	s.classify(GameEnums.Classification.FAKE)
	assert_eq(s.last_reveal.proof_reward, 0, "nothing for turning in a real one")


func test_proof_reward_grows_with_the_streak_up_to_a_limit() -> void:
	var r := ProgressionRules.new()
	assert_eq(r.proof_reward_for(4), 0, "off by default")
	r.proof_reward = 10
	r.proof_reward_per_streak = 5
	r.proof_reward_max = 22
	assert_eq([1, 2, 3, 4, 9].map(func(n: int) -> int: return r.proof_reward_for(n)), [10, 15, 20, 22, 22])

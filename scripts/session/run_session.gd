class_name RunSession
extends RefCounted
## The single command API for a run (architecture §2.1). UI scenes and the
## simulation bots both drive the game ONLY through this class.
## Commands return ActionResult; state changes are announced by signals whose
## payloads are player-safe view objects.
##
## A run is a sequence of market stages (D5). Cash carries between stages (D3);
## allowance, free samples, auction board and the stage ledger reset per stage.
## Reaching a stage's target unlocks Leave (D4). A stage that runs out of
## actions below its target fails the run (GDD §9.4).

signal cash_changed(cash: int)
signal allowance_changed(allowance: int)
signal profit_changed(profit: int, target: int)
signal specimen_acquired(view: SpecimenView)
signal examination_completed(view: SpecimenView, clues: Array[Clue])
## Emitted before examination_completed when a test damaged the specimen.
signal specimen_damaged(view: SpecimenView, event: DamageEvent)
signal specimen_classified(reveal: RevealResult)
signal auction_board_changed
signal target_reached
## A stage ended (success or failure). If summary.ends_run, run_ended follows.
signal market_ended(summary: MarketSummary)
signal stage_started(stage_number: int, stage_count: int)
signal run_ended(summary: RunSummary)
## Tool mastery or a tool unlock changed this run's tools (D15).
signal tools_changed
## A perk was chosen from the offer (GDD §12).
signal perk_chosen(view: PerkView)
## Suspicious Eyes gave the specimen on the table a free clue.
signal free_clue_given(view: SpecimenView, clues: Array[Clue])
## The hot streak or the number of Double Down chips changed.
signal streak_changed(streak: int, chips: int)
signal order_filled(order: CustomerOrder)

## How many perks a cleared market offers (GDD §12).
const PERK_OFFER_SIZE := 3

var run_definition: RunDefinition
## Market of the current stage.
var market: MarketDefinition
## 0-based index of the current stage.
var stage_index: int = 0
var run: RunState
var profile: PlayerProfile
var free_samples_used: int = 0
## True once the current stage's profit has reached its target (D4).
var target_reached_once: bool = false
## Summary of the current stage once it has ended (null while it runs).
var summary: MarketSummary
var stage_summaries: Array[MarketSummary] = []
var run_summary: RunSummary
var last_reveal: RevealResult
var auctions: AuctionHouse
## Perks offered after the last cleared market; empty once one is chosen.
var perk_offer: Array[PerkDefinition] = []
## What is unusual about the current market, or null.
var twist: MarketTwist
## Who is looking for what in the current market, or null.
var order: CustomerOrder

var _content: ContentRegistry
var _streams: RngStreams
var _engine: EvidenceEngine
var _generator: SpecimenGenerator
var _economy: EconomyService
var _exams: ExaminationService
var _classifier: ClassificationService
var _workshop: WorkshopService
var _current: SpecimenInstance
var _stage_start: Dictionary = {}
var _research_at_start: int = 0
var _reputation_at_start: int = 0


## `plan` is a RunDefinition, or a MarketDefinition for a one-stage run.
func _init(content: ContentRegistry, player_profile: PlayerProfile, plan: Resource, seed_value: int) -> void:
	_content = content
	profile = player_profile
	run_definition = plan as RunDefinition if plan is RunDefinition else RunDefinition.single(plan as MarketDefinition)
	assert(not run_definition.stages.is_empty(), "run has no stages")
	_streams = RngStreams.new(seed_value)
	_economy = EconomyService.new()
	_engine = EvidenceEngine.new(content.materials)
	_generator = SpecimenGenerator.new(_streams)
	_exams = ExaminationService.new(content.tools, _engine, _economy, _streams.stream(RngStreams.OBSERVATION),
		DamageSystem.new(_streams.stream(RngStreams.DAMAGE)), _streams.stream(RngStreams.UPGRADES))
	_classifier = ClassificationService.new(_economy, content.progression_rules, content.reveal_lines,
		_streams.stream(RngStreams.PERKS))
	_workshop = WorkshopService.new(content.tools)
	var first := run_definition.stages[0].market
	run = RunState.new(seed_value, first.starting_cash, first.allowance, profile.owned_tools)
	run.tool_levels = profile.tool_levels.duplicate(true)
	# D16: wear is permanent, so the run works on the profile's own stock.
	run.tool_stock = profile.tool_stock
	run.track_durability = true
	_research_at_start = profile.research_points
	_reputation_at_start = profile.reputation
	profile.best_stats["runs_started"] = int(profile.best_stats.get("runs_started", 0)) + 1
	_begin_stage(0)


# --- Queries (player-safe) ---------------------------------------------------

## True when the CURRENT stage has ended.
func is_over() -> bool:
	return summary != null


func is_run_over() -> bool:
	return run_summary != null


func stage_number() -> int:
	return stage_index + 1


func stage_count() -> int:
	return run_definition.stages.size()


func stage_label() -> String:
	return run_definition.stages[stage_index].label()


## The profit THIS stage must make. With cumulative targets, earlier stages'
## profit counts towards the milestone (never below 0).
func profit_target() -> int:
	var t := run_definition.stages[stage_index].target()
	if run_definition.cumulative_targets:
		var before := 0
		for led in run.stage_ledgers:
			before += led.profit()
		t = maxi(0, t - before)
	return t


func market_profit() -> int:
	return run.ledger.profit()


## True when stage targets are run-profit milestones (D14).
func uses_milestones() -> bool:
	return run_definition.cumulative_targets


## Profit made over the whole run so far, this stage included.
func run_profit() -> int:
	var total := run.ledger.profit()
	for led in run.stage_ledgers:
		total += led.profit()
	return total


## The milestone of the current stage as written in the run data
## (total run profit with milestones, stage profit otherwise).
func stage_goal() -> int:
	return run_definition.stages[stage_index].target()


func has_specimen() -> bool:
	return _current != null


func current_view() -> SpecimenView:
	return SpecimenView.from_instance(_current) if _current != null else null


func tool_views() -> Array[ToolView]:
	var out: Array[ToolView] = []
	var ids: Array = _content.tools.keys()
	ids.sort_custom(func(a: StringName, b: StringName) -> bool:
		var ta := _content.get_tool(a)
		var tb := _content.get_tool(b)
		return ta.generation < tb.generation or (ta.generation == tb.generation and ta.display_name < tb.display_name))
	for tool_id: StringName in ids:
		out.append(ToolView.build(_exams.effective_tool(run, tool_id), run.owns_tool(tool_id),
			_exams.validate(run, _current, tool_id), run.uses_left(tool_id)))
	return out


## What the field guide says this tool should show on the current look.
func guide_entries(tool_id: StringName) -> Array[FieldGuide.Entry]:
	if _current == null:
		return [] as Array[FieldGuide.Entry]
	return FieldGuide.entries(_content, profile, _exams.effective_tool(run, tool_id), current_view().appearance_id)


func auction_views() -> Array[AuctionLotView]:
	var out: Array[AuctionLotView] = []
	for lot in auctions.lots:
		out.append(AuctionLotView.build(lot, market.auction_allowance_cost, can_buy_lot(lot.lot_id)))
	return out


func can_acquire_free_sample() -> ActionResult:
	if is_over():
		return ActionResult.failure(&"market_over", "the market has closed")
	if _current != null:
		return ActionResult.failure(&"specimen_on_table", "classify the specimen on the table first")
	if free_samples_used >= market.free_sample_limit:
		return ActionResult.failure(&"free_sample_limit", "no free samples left in this market")
	if run.allowance < market.free_sample_allowance_cost:
		return ActionResult.failure(&"insufficient_allowance", "not enough allowance")
	return ActionResult.success()


func can_buy_lot(lot_id: String) -> ActionResult:
	if is_over():
		return ActionResult.failure(&"market_over", "the market has closed")
	var lot := auctions.get_lot(lot_id)
	if lot == null:
		return ActionResult.failure(&"unknown_lot", "that lot is gone")
	if _current != null:
		return ActionResult.failure(&"specimen_on_table", "classify the specimen on the table first")
	if run.allowance < market.auction_allowance_cost:
		return ActionResult.failure(&"insufficient_allowance", "need %d allowance" % market.auction_allowance_cost)
	if run.cash < lot.price:
		return ActionResult.failure(&"insufficient_cash", "need $%d, have $%d" % [lot.price, run.cash])
	return ActionResult.success({"lot": lot})


func can_leave() -> ActionResult:
	if is_over():
		return ActionResult.failure(&"market_over", "the market has closed")
	if _current != null:
		return ActionResult.failure(&"specimen_on_table", "classify the specimen on the table first")
	if market_profit() < profit_target():
		return ActionResult.failure(&"target_not_met", "reach the profit target first")
	return ActionResult.success()


## Closing early is always possible with an empty table. Below the target it
## fails the stage (and the run), so a player is never stuck when the only
## remaining options are lots they don't want to buy.
func can_close_market() -> ActionResult:
	if is_over():
		return ActionResult.failure(&"market_over", "the market has closed")
	if _current != null:
		return ActionResult.failure(&"specimen_on_table", "classify the specimen on the table first")
	return ActionResult.success()


func can_start_next_stage() -> ActionResult:
	if run_summary != null:
		return ActionResult.failure(&"run_over", "the run is over")
	if summary == null:
		return ActionResult.failure(&"stage_running", "finish this market first")
	if not summary.succeeded():
		return ActionResult.failure(&"stage_failed", "the run ended")
	if not perk_offer.is_empty():
		return ActionResult.failure(&"perk_not_chosen", "choose a perk first")
	return ActionResult.success()


## Is any way left to get a specimen in this stage, counting allowance that
## could still be bought with cash?
func has_acquisition_option() -> bool:
	if can_acquire_free_sample().ok:
		return true
	for lot in auctions.lots:
		if can_buy_lot(lot.lot_id).ok:
			return true
	if is_over() or _current != null:
		return false
	if free_samples_used < market.free_sample_limit:
		var need := market.free_sample_allowance_cost - run.allowance
		if need > 0 and allowance_cost_for(need) <= run.cash:
			return true
	for lot in auctions.lots:
		var need := market.auction_allowance_cost - run.allowance
		if need > 0 and allowance_cost_for(need) + lot.price <= run.cash:
			return true
	return false


# --- Buying time and tools (D16) ---------------------------------------------------

## Price of the next 1 allowance in this market.
func allowance_price() -> int:
	return allowance_cost_for(1)


## Total price of the next `amount` allowance points.
func allowance_cost_for(amount: int) -> int:
	var total := 0
	for i in amount:
		var price := market.allowance_price_base + market.allowance_price_step * (run.allowance_bought + i)
		total += maxi(1, roundi(price * run.perk_mods.allowance_price_multiplier))
	return total


func can_buy_allowance() -> ActionResult:
	if is_over():
		return ActionResult.failure(&"market_over", "the market has closed")
	var price := allowance_price()
	if run.cash < price:
		return ActionResult.failure(&"insufficient_cash", "need $%d, have $%d" % [price, run.cash])
	return ActionResult.success({"price": price})


## Pay cash for 1 more allowance ("more time at the stall").
func buy_allowance() -> ActionResult:
	var check := can_buy_allowance()
	if not check.ok:
		return check
	var price: int = check.data["price"]
	var paid := _economy.pay_cost(run, GameEnums.LedgerType.ALLOWANCE_PURCHASE, price, "", "Extra time at the stall")
	assert(paid.ok)
	run.allowance += 1
	run.allowance_bought += 1
	cash_changed.emit(run.cash)
	allowance_changed.emit(run.allowance)
	profit_changed.emit(market_profit(), profit_target())
	tools_changed.emit()
	return ActionResult.success({"price": price, "allowance": run.allowance})


func can_buy_tool_copy(tool_id: StringName) -> ActionResult:
	var tool := _content.get_tool(tool_id)
	if tool == null:
		return ActionResult.failure(&"unknown_tool", "no tool '%s'" % tool_id)
	if is_over():
		return ActionResult.failure(&"market_over", "buy tools during a market, or with Savings in the Workshop")
	if not run.owns_tool(tool_id):
		return ActionResult.failure(&"tool_not_owned", "unlock the %s with research first" % tool.display_name)
	if run.cash < tool.copy_price:
		return ActionResult.failure(&"insufficient_cash", "need $%d, have $%d" % [tool.copy_price, run.cash])
	return ActionResult.success({"price": tool.copy_price, "uses": _exams.effective_tool(run, tool_id).uses_per_copy})


## Buy one more copy of a tool with run cash; its uses join the stock for good.
func buy_tool_copy(tool_id: StringName) -> ActionResult:
	var check := can_buy_tool_copy(tool_id)
	if not check.ok:
		return check
	var tool := _content.get_tool(tool_id)
	var paid := _economy.pay_cost(run, GameEnums.LedgerType.TOOL_PURCHASE, int(check.data["price"]), "",
		"New %s" % tool.display_name)
	assert(paid.ok)
	profile.add_uses(String(tool_id), int(check.data["uses"]))
	cash_changed.emit(run.cash)
	profit_changed.emit(market_profit(), profit_target())
	tools_changed.emit()
	return check


# --- Commands ------------------------------------------------------------------

func acquire_free_sample() -> ActionResult:
	var check := can_acquire_free_sample()
	if not check.ok:
		return check
	var inst := _generator.generate_free_sample(market)
	if inst == null:
		return ActionResult.failure(&"no_specimens", "this market has nothing to offer")
	run.spend_allowance(market.free_sample_allowance_cost)
	free_samples_used += 1
	run.free_samples_taken += 1
	inst.set_acquisition(GameEnums.AcquisitionSource.FREE_SAMPLE, 0)
	inst.transition_to(GameEnums.SpecimenState.AVAILABLE)
	return _put_on_table(inst)


func buy_lot(lot_id: String) -> ActionResult:
	var check := can_buy_lot(lot_id)
	if not check.ok:
		return check
	var lot := auctions.take(lot_id)
	var inst := lot.instance
	var paid := _economy.pay_cost(run, GameEnums.LedgerType.ACQUISITION, lot.price, inst.specimen_id(),
		"Auction: %s" % lot.claimed_name)
	assert(paid.ok, "validated auction payment failed")
	run.spend_allowance(market.auction_allowance_cost)
	run.auction_specimen_ids.append(inst.specimen_id())
	inst.set_acquisition(GameEnums.AcquisitionSource.AUCTION, lot.price)
	inst.transition_to(GameEnums.SpecimenState.AVAILABLE)
	cash_changed.emit(run.cash)
	profit_changed.emit(market_profit(), profit_target())
	auction_board_changed.emit()
	return _put_on_table(inst)


func examine(tool_id: StringName) -> ActionResult:
	if is_over():
		return ActionResult.failure(&"market_over", "the market has closed")
	var result := _exams.examine(run, _current, tool_id)
	if not result.ok:
		return result
	cash_changed.emit(run.cash)
	allowance_changed.emit(run.allowance)
	profit_changed.emit(market_profit(), profit_target())
	var clues: Array[Clue] = []
	clues.assign(result.data["clues"])
	var event: DamageEvent = result.data["damage"]
	if event.damaged:
		specimen_damaged.emit(current_view(), event)
	examination_completed.emit(current_view(), clues)
	return result


## `double_down` puts a chip on a CERTIFY: the sale doubles, and so does the
## fine. Ignored for REJECT (the chip stays in hand).
func classify(decision: GameEnums.Classification, double_down: bool = false) -> ActionResult:
	if is_over():
		return ActionResult.failure(&"market_over", "the market has closed")
	var use_chip := double_down and decision == GameEnums.Classification.ROCK
	if use_chip:
		var check := can_double_down()
		if not check.ok:
			return check
	var tested := _current != null and not current_view().clues.is_empty()
	var result := _classifier.classify(run, profile, market, _current, decision,
		double_down_multiplier() if use_chip else 1.0)
	if not result.ok:
		return result
	if use_chip:
		run.chips -= 1
	_current = null
	last_reveal = result.data["reveal"]
	_after_call(last_reveal, tested)
	cash_changed.emit(run.cash)
	profit_changed.emit(market_profit(), profit_target())
	specimen_classified.emit(last_reveal)
	if not target_reached_once and market_profit() >= profit_target():
		target_reached_once = true
		target_reached.emit()
	_check_auto_end()
	return result


## The Workshop rules this session uses (views and checks for the UI).
func workshop() -> WorkshopService:
	return _workshop


## D15: tool mastery can be bought at any time, also mid-market; the new level
## applies to the very next test.
func buy_upgrade(tool_id: StringName, attribute_id: StringName) -> ActionResult:
	var r := _workshop.buy(profile, tool_id, attribute_id)
	if r.ok:
		_sync_tools()
	return r


## D15: unlock a new tool with research; it can be used right away.
func unlock_tool(tool_id: StringName) -> ActionResult:
	var r := _workshop.unlock(profile, tool_id)
	if r.ok:
		_sync_tools()
	return r


func _sync_tools() -> void:
	for t in profile.owned_tools:
		if not run.owned_tools.has(t):
			run.owned_tools.append(t)
	run.tool_levels = profile.tool_levels.duplicate(true)
	tools_changed.emit()


## Can a Double Down chip be put on the specimen on the table?
func can_double_down() -> ActionResult:
	if is_over() or _current == null:
		return ActionResult.failure(&"no_specimen", "nothing on the table")
	if run.chips <= 0:
		return ActionResult.failure(&"no_chips", "call %d in a row right to earn a chip" % _content.progression_rules.streak_per_chip)
	return ActionResult.success()


## Do hot streaks earn chips in the current market?
func chips_active() -> bool:
	return run_definition.chips_from_stage > 0 and stage_number() >= run_definition.chips_from_stage


## Right calls still needed for the next chip.
func calls_to_next_chip() -> int:
	var per := _content.progression_rules.streak_per_chip
	return per - run.streak % per


func max_chips() -> int:
	return _content.progression_rules.max_chips


## Reward for exposing the next fake with a test, if the call is right.
func next_proof_reward() -> int:
	return _content.progression_rules.proof_reward_for(run.streak + 1)


func double_down_multiplier() -> float:
	return _content.progression_rules.double_down_multiplier


## Hot streak, call log and customer order, after a call has settled.
func _after_call(reveal: RevealResult, tested: bool) -> void:
	run.call_log.append(CallMark.create(reveal.outcome, reveal.doubled))
	if reveal.is_correct():
		run.streak += 1
		run.best_streak = maxi(run.best_streak, run.streak)
		profile.best_stats["best_streak"] = maxi(int(profile.best_stats.get("best_streak", 0)), run.streak)
		if chips_active() and run.streak % _content.progression_rules.streak_per_chip == 0 \
				and run.chips < _content.progression_rules.max_chips:
			run.chips += 1
			reveal.chip_earned = true
	else:
		run.streak = 0
	reveal.streak = run.streak
	if tested and reveal.outcome == GameEnums.Outcome.CORRECT_FAKE and _content.progression_rules.proof_reward > 0:
		reveal.proof_reward = _economy.pay_out(run, GameEnums.LedgerType.BONUS, _content.progression_rules.proof_reward_for(run.streak),
			reveal.specimen_id, "Proof reward")
	if order != null and reveal.outcome == GameEnums.Outcome.CORRECT_ROCK and order.matches(reveal.appearance_id, reveal.condition):
		order.filled = true
		profile.best_stats["orders_filled"] = int(profile.best_stats.get("orders_filled", 0)) + 1
		reveal.order_bonus = _economy.pay_out(run, GameEnums.LedgerType.BONUS, order.bonus, reveal.specimen_id,
			"Order for %s" % order.customer_name)
		reveal.order_thanks = "%s: \"%s\"" % [order.customer_name, order.thanks]
		order_filled.emit(order)
	streak_changed.emit(run.streak, run.chips)


func perk_offer_views() -> Array[PerkView]:
	var out: Array[PerkView] = []
	for p in perk_offer:
		out.append(PerkView.from_definition(p))
	return out


func active_perk_views() -> Array[PerkView]:
	var out: Array[PerkView] = []
	for id in run.perk_ids:
		var p := _content.get_perk(id)
		if p != null:
			out.append(PerkView.from_definition(p))
	return out


## Keep one of the offered perks for the rest of the run (GDD §12).
func choose_perk(perk_id: StringName) -> ActionResult:
	var chosen: PerkDefinition = null
	for p in perk_offer:
		if p.id == perk_id:
			chosen = p
	if chosen == null:
		return ActionResult.failure(&"not_offered", "that perk is not on offer")
	run.perk_ids.append(chosen.id)
	_refresh_modifiers()
	perk_offer.clear()
	var view := PerkView.from_definition(chosen)
	perk_chosen.emit(view)
	tools_changed.emit()
	return ActionResult.success({"perk": view})


## Perks of the run plus the twist of the current market.
func _refresh_modifiers() -> void:
	var active: Array[PerkDefinition] = []
	for id in run.perk_ids:
		active.append(_content.get_perk(id))
	var extra: Array[PerkEffect] = []
	if twist != null:
		extra = twist.effects
	run.perk_mods = PerkModifiers.from_perks(active, extra)


## Rolls this market's twist (never the same one twice in a row) and customer.
func _roll_surprises() -> void:
	var rng := _streams.stream(RngStreams.EVENTS)
	var previous := twist
	twist = null
	if run_definition.twist_from_stage > 0 and stage_number() >= run_definition.twist_from_stage:
		var pool := _content.twist_list()
		if pool.size() > 1:
			pool.erase(previous)
		if not pool.is_empty():
			twist = pool[rng.randi_range(0, pool.size() - 1)]
	order = CustomerOrder.roll(_content.customer_list(), stage_number(), market, rng) if run_definition.customer_orders else null
	if twist != null or previous != null:
		_refresh_modifiers()


func leave_market() -> ActionResult:
	var check := can_leave()
	if not check.ok:
		return check
	_end("You packed up your table and banked the profit.")
	return ActionResult.success({"summary": summary})


func close_market() -> ActionResult:
	var check := can_close_market()
	if not check.ok:
		return check
	if market_profit() >= profit_target():
		_end("You packed up your table and banked the profit.")
	else:
		_end("You closed up shop below the target.")
	return ActionResult.success({"summary": summary})


func start_next_stage() -> ActionResult:
	var check := can_start_next_stage()
	if not check.ok:
		return check
	_begin_stage(stage_index + 1)
	return ActionResult.success()


# --- Stage flow ------------------------------------------------------------------

func _begin_stage(index: int) -> void:
	stage_index = index
	market = run_definition.stages[index].market
	_roll_surprises()
	if index > 0:
		run.stage_ledgers.append(run.ledger)
		run.ledger = Ledger.new()
		run.allowance = market.allowance + run.perk_mods.allowance_bonus
	run.allowance_bought = 0
	summary = null
	free_samples_used = 0
	target_reached_once = false
	last_reveal = null
	_current = null
	_stage_start = {
		"correct": run.correct_classifications,
		"false_cert": run.false_certifications,
		"false_rej": run.false_rejections,
		"tests": run.tests_performed,
		"research": run.research_earned,
		"reputation": run.reputation_delta,
		"damaged": run.specimens_damaged,
		"destroyed": run.specimens_destroyed,
		"damage_lost": run.damage_value_lost,
		"discovered": run.discovered_materials.size(),
	}
	auctions = AuctionHouse.new(market, _generator, _streams.stream(RngStreams.AUCTION), _content.seller_notes,
		run.perk_mods.auction_price_multiplier)
	stage_started.emit(stage_number(), stage_count())
	allowance_changed.emit(run.allowance)
	profit_changed.emit(market_profit(), profit_target())
	auction_board_changed.emit()


func _put_on_table(inst: SpecimenInstance) -> ActionResult:
	_current = inst
	last_reveal = null
	run.specimens_acquired += 1
	allowance_changed.emit(run.allowance)
	auction_board_changed.emit()
	var view := current_view()
	specimen_acquired.emit(view)
	var every := run.perk_mods.free_clue_every
	if every > 0 and run.specimens_acquired % every == 0:
		var clues := _exams.free_clue(run, inst, _streams.stream(RngStreams.PERKS))
		if not clues.is_empty():
			view = current_view()
			free_clue_given.emit(view, clues)
	return ActionResult.success({"view": view})


## A stage ends by itself when nothing is on the table and no specimen can be
## acquired any more (GDD §9.4): success if the target is met, else failure.
func _check_auto_end() -> void:
	if is_over() or _current != null or has_acquisition_option():
		return
	var no_allowance := run.allowance < market.free_sample_allowance_cost
	var reason := "Allowance used up." if no_allowance else "No free samples left and no affordable auction lots."
	_end(reason)


func _end(reason: String) -> void:
	var s := MarketSummary.new()
	s.market_name = stage_label()
	s.stage_number = stage_number()
	s.stage_count = stage_count()
	s.profit = market_profit()
	s.target = profit_target()
	s.result = MarketSummary.Result.SUCCESS if s.profit >= s.target else MarketSummary.Result.FAILED
	s.reason = reason
	if s.succeeded():
		var rules := _content.progression_rules
		var bonus := rules.research_complete_market
		if s.profit >= roundi(s.target * 1.5):
			bonus += rules.research_beat_target_50
		profile.add_research_points(bonus)
		run.research_earned += bonus
		profile.best_stats["best_stage"] = maxi(int(profile.best_stats.get("best_stage", 0)), stage_number())
	var ledger := run.ledger
	s.sales = ledger.total(GameEnums.LedgerType.SALE)
	s.scrap = ledger.total(GameEnums.LedgerType.SCRAP)
	s.bonuses = ledger.total(GameEnums.LedgerType.BONUS)
	s.tool_purchases = ledger.total(GameEnums.LedgerType.TOOL_PURCHASE)
	s.allowance_purchases = ledger.total(GameEnums.LedgerType.ALLOWANCE_PURCHASE)
	s.acquisition_costs = ledger.total(GameEnums.LedgerType.ACQUISITION)
	s.penalties = ledger.total(GameEnums.LedgerType.PENALTY)
	s.cash_end = run.cash
	s.correct = run.correct_classifications - int(_stage_start["correct"])
	s.false_certifications = run.false_certifications - int(_stage_start["false_cert"])
	s.false_rejections = run.false_rejections - int(_stage_start["false_rej"])
	s.specimens_classified = s.correct + s.false_certifications + s.false_rejections
	s.tests_performed = run.tests_performed - int(_stage_start["tests"])
	s.specimens_damaged = run.specimens_damaged - int(_stage_start["damaged"])
	s.specimens_destroyed = run.specimens_destroyed - int(_stage_start["destroyed"])
	s.damage_value_lost = run.damage_value_lost - int(_stage_start["damage_lost"])
	s.research_earned = run.research_earned - int(_stage_start["research"])
	s.reputation_delta = run.reputation_delta - int(_stage_start["reputation"])
	for i in range(int(_stage_start["discovered"]), run.discovered_materials.size()):
		var mat_id := run.discovered_materials[i]
		var mat: MaterialDefinition = _content.materials.get(StringName(mat_id))
		s.discovered_materials.append(mat.display_name if mat != null else mat_id)
	for e in ledger.entries:
		s.ledger_lines.append("%s  %s$%d  %s" % [GameEnums.ledger_type_name(e.type), "+" if e.is_income() else "-", e.amount, e.note])
	s.ends_run = not s.succeeded() or stage_index == stage_count() - 1
	if not s.ends_run:
		perk_offer = PerkDeck.draw(_content.perk_list(), run.perk_ids, PERK_OFFER_SIZE, _streams.stream(RngStreams.PERKS))
	summary = s
	stage_summaries.append(s)
	market_ended.emit(s)
	if s.ends_run:
		_end_run(s)


func _end_run(last: MarketSummary) -> void:
	var r := RunSummary.new()
	r.run_name = run_definition.display_name
	r.completed = last.succeeded()
	r.reason = "Every market cleared. What a business!" if r.completed else last.reason
	r.stages_total = stage_count()
	r.stages_cleared = 0
	for st in stage_summaries:
		if st.succeeded():
			r.stages_cleared += 1
	r.cash_start = run.starting_cash
	r.cash_end = run.cash
	for led in run.all_ledgers():
		r.total_profit += led.profit()
	# U3 / P7-1: positive run profit becomes Savings (never the starting cash).
	r.savings_banked = maxi(0, r.total_profit)
	profile.add_savings(r.savings_banked)
	r.savings_total = profile.savings
	if r.completed:
		profile.best_stats["runs_completed"] = int(profile.best_stats.get("runs_completed", 0)) + 1
	r.research_earned = run.research_earned
	for v in active_perk_views():
		r.perks.append(v.display_name)
	r.lucky_doubles = run.lucky_doubles
	r.reputation_delta = run.reputation_delta
	r.best_streak = run.best_streak
	r.call_log = run.call_log.duplicate()
	r.specimens_acquired = run.specimens_acquired
	r.free_samples = run.free_samples_taken
	r.auctions_bought = run.auction_specimen_ids.size()
	for led in run.all_ledgers():
		for e in led.entries:
			if run.auction_specimen_ids.has(e.specimen_id):
				r.auction_net += e.signed_amount()
	r.tests_performed = run.tests_performed
	r.correct = run.correct_classifications
	r.false_certifications = run.false_certifications
	r.false_rejections = run.false_rejections
	r.specimens_damaged = run.specimens_damaged
	r.specimens_destroyed = run.specimens_destroyed
	r.damage_value_lost = run.damage_value_lost
	r.stage_summaries = stage_summaries.duplicate()
	run_summary = r
	run_ended.emit(r)


# --- Simulation access ------------------------------------------------------------

## For simulation bots ONLY: the Bayesian P(REAL) a perfect reasoner would hold
## given the clues shown so far (never the hidden truth). Null-safe.
func sim_probability_real() -> float:
	if _current == null:
		return 0.5
	return _engine.probability_real(_current.hidden_evidence())


## For bots: P(REAL) of an unopened auction lot (its pool prior; public in
## principle, since it is just the market's mix).
func sim_lot_probability_real(lot_id: String) -> float:
	var lot := auctions.get_lot(lot_id)
	return _engine.probability_real(lot.instance.hidden_evidence()) if lot != null else 0.0


## For bots: expected information of a tool on the current specimen.
func sim_tool_information(tool_id: StringName) -> float:
	if _current == null:
		return 0.0
	var tool := _exams.effective_tool(run, tool_id)
	var post := _engine.posterior(_current.hidden_evidence())
	var best := 0.0
	for m in tool.measurements:
		if m.requires_damage:
			continue
		best = maxf(best, _engine.expected_information(m, post))
	return best

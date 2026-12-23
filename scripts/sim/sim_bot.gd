class_name SimBot
extends RefCounted
## A scripted player for the headless simulation (GDD §22). Bots play ONLY
## through RunSession commands. To decide, they read the Bayesian P(REAL)
## implied by the clues they have seen (RunSession.sim_*), i.e. they reason
## perfectly from visible evidence; they never read the hidden truth.

var bot_name: String = "bot"
var description: String = ""
## Max tests per specimen (0 = never examine).
var max_tests: int = 1
## Careful bots stop testing once this sure (max(p, 1-p)).
var confidence_stop: float = 1.01
## Keep this much allowance for acquiring the next specimen.
var allowance_reserve: int = 1
## Tool ids this bot is willing to use (empty = all owned).
var allowed_tools: Array[StringName] = []
## Prefer tools with lower damage chance among similarly informative ones.
var gentle: bool = false
var use_auctions: bool = true
## Buy auction lots before taking free samples.
var auctions_first: bool = false
## Never certify / always certify (Guesser variants); 0 = decide by odds.
var fixed_decision: int = 0
## D17: buy 1 allowance for a free sample when it costs at most this (0 = never).
var max_time_price: int = 0
## Perk ids to pick when offered, in order of preference (else the first offered).
var perk_preference: Array[StringName] = []
## Simulation only: always get the first preferred perk, even if not offered
## (measures a perk's strength rather than how often it shows up).
var force_perk: bool = false


## Picks the first preferred perk on offer, else the first one offered.
func choose_perk(s: RunSession) -> void:
	var offer := s.perk_offer_views()
	if offer.is_empty():
		return
	if force_perk and not perk_preference.is_empty():
		var forced := s._content.get_perk(perk_preference[0])
		if forced != null and not s.run.perk_ids.has(forced.id):
			s.perk_offer = [forced] as Array[PerkDefinition]
			s.choose_perk(forced.id)
			return
	for want in perk_preference:
		for v in offer:
			if v.perk_id == want:
				s.choose_perk(v.perk_id)
				return
	s.choose_perk(offer[0].perk_id)


func play_stage(s: RunSession) -> void:
	var guard := 0
	while not s.is_over() and guard < 500:
		guard += 1
		if s.can_leave().ok:
			s.leave_market()
			return
		if not _acquire(s):
			s.close_market() # only unwanted lots left
			return
		_examine(s)
		var decision := _decide(s)
		s.classify(decision, _wants_double(s, decision))


func _acquire(s: RunSession) -> bool:
	if auctions_first and _buy_best_lot(s):
		return true
	if s.acquire_free_sample().ok:
		return true
	if max_time_price > 0 and s.can_acquire_free_sample().error_code == &"insufficient_allowance" \
			and s.allowance_price() <= max_time_price and s.buy_allowance().ok:
		return s.acquire_free_sample().ok
	return use_auctions and _buy_best_lot(s)


## Public expected value of a lot: P(real) from the market mix x the claimed
## specimen's catalogue value, plus scrap otherwise, minus the price.
func _buy_best_lot(s: RunSession) -> bool:
	var best := ""
	var best_ev := 0.0
	for v in s.auction_views():
		if not v.can_buy:
			continue
		var p := s.sim_lot_probability_real(v.lot_id)
		var value := _catalogue_value(s, v.claimed_name)
		var ev := p * value + (1.0 - p) * 4.0 - v.price
		if ev > best_ev:
			best_ev = ev
			best = v.lot_id
	return best != "" and s.buy_lot(best).ok


func _catalogue_value(s: RunSession, claimed: String) -> float:
	for sp: SpecimenDefinition in s._content.specimens.values():
		if sp.display_name == claimed:
			return sp.base_value
	return 0.0


func _examine(s: RunSession) -> void:
	for i in max_tests:
		var p := s.sim_probability_real()
		if maxf(p, 1.0 - p) >= confidence_stop:
			return
		if s.run.allowance - 1 < allowance_reserve and max_time_price > 0 and s.allowance_price() <= max_time_price:
			s.buy_allowance()
		if s.run.allowance - 1 < allowance_reserve:
			return
		_restock(s)
		var tool := _pick_tool(s)
		if tool == &"" or not s.examine(tool).ok:
			return


## D16: if the bot's favourite tool for this specimen is worn out, buy a copy.
func _restock(s: RunSession) -> void:
	var best := &""
	var best_score := 0.0005
	var worn := false
	for v in s.tool_views():
		if not v.owned or (not allowed_tools.is_empty() and not allowed_tools.has(v.tool_id)):
			continue
		var is_worn := v.wear_per_use > 0 and v.uses_left < v.wear_per_use
		if not v.usable_now and not is_worn:
			continue
		var score := s.sim_tool_information(v.tool_id)
		if gentle:
			score *= 1.0 - 0.8 * v.damage_chance
		if score > best_score:
			best_score = score
			best = v.tool_id
			worn = is_worn
	if best != &"" and worn:
		s.buy_tool_copy(best)


func _human_decision(s: RunSession) -> GameEnums.Classification:
	for clue in s.current_view().clues:
		if human == 1:
			for word: String in ["light", "gouges", "paint", "glossy", "clear groove", "dents"]:
				if clue.contains(word):
					return GameEnums.Classification.FAKE
		elif not _in_guide(s, clue):
			return GameEnums.Classification.FAKE
	return GameEnums.Classification.ROCK


## Does the guide list this reading for the real mineral?
func _in_guide(s: RunSession, clue: String) -> bool:
	for v in s.tool_views():
		for e in s.guide_entries(v.tool_id):
			if e.is_real:
				for group: Dictionary in [e.readings, e.inside]:
					for id: StringName in group:
						if (group[id] as PackedStringArray).has(clue):
							return true
	return false


## People try tools without knowing which is best; guide readers skip a tool
## that a known fake would pass just as well.
func _pick_human(s: RunSession) -> StringName:
	var pool: Array[StringName] = []
	for v in s.tool_views():
		if not v.usable_now:
			continue
		if human == 2:
			var guide := s.guide_entries(v.tool_id)
			if guide.size() > 1 and guide.slice(1).all(func(e: FieldGuide.Entry) -> bool: return e.same_as(guide[0])):
				continue
		pool.append(v.tool_id)
	return pool[hash("%d %d" % [s.run.run_seed, s.run.allowance]) % pool.size()] if not pool.is_empty() else &""


func _pick_tool(s: RunSession) -> StringName:
	if human > 0:
		return _pick_human(s)
	var best := &""
	var best_score := 0.0005
	for v in s.tool_views():
		if not v.usable_now:
			continue
		if not allowed_tools.is_empty() and not allowed_tools.has(v.tool_id):
			continue
		var score := s.sim_tool_information(v.tool_id)
		if gentle:
			score *= 1.0 - 0.8 * v.damage_chance
		if score > best_score:
			best_score = score
			best = v.tool_id
	return best


## Puts a chip on a certify it is very sure about, or when chips would go to waste.
func _wants_double(s: RunSession, decision: GameEnums.Classification) -> bool:
	if decision != GameEnums.Classification.ROCK or not s.can_double_down().ok:
		return false
	if human > 0:
		return s.current_view().clues.size() >= 2 and s.current_view().condition > 0.6
	return s.sim_probability_real() * s.current_view().condition >= (0.75 if s.run.chips >= s.max_chips() else 0.88)


## Models of a person rather than a perfect reasoner:
## 1 = first-time player going by gut ("light", "soft" and "paint" sound fake),
## 2 = the same player comparing each clue with the field guide.
var human: int = 0


func _decide(s: RunSession) -> GameEnums.Classification:
	if human > 0:
		return _human_decision(s)
	if fixed_decision > 0:
		return GameEnums.Classification.ROCK
	if fixed_decision < 0:
		return GameEnums.Classification.FAKE
	var p := s.sim_probability_real()
	var c := maxf(s.current_view().condition, 0.01)
	var r := s.market.false_certify_penalty_rate
	# Certify when p*V*c > (1-p)*r*V  (scrap is small next to the penalty).
	return GameEnums.Classification.ROCK if p * c > (1.0 - p) * r else GameEnums.Classification.FAKE


static func roster() -> Dictionary[String, SimBot]:
	var out: Dictionary[String, SimBot] = {}
	var b := SimBot.new()
	b.bot_name = "guesser"; b.description = "never examines, decides on the market odds"; b.max_tests = 0
	out[b.bot_name] = b
	b = SimBot.new()
	b.bot_name = "hasty"; b.description = "1 test (most informative), then decides"; b.max_tests = 1
	out[b.bot_name] = b
	b = SimBot.new()
	b.bot_name = "careful"; b.description = "tests until 90% sure (max 4), keeps allowance for the next specimen"
	b.max_tests = 4; b.confidence_stop = 0.9
	out[b.bot_name] = b
	b = SimBot.new()
	b.bot_name = "time_buyer"; b.description = "careful, and pays up to $20 for allowance it runs short of"
	b.max_tests = 4; b.confidence_stop = 0.9; b.max_time_price = 20
	out[b.bot_name] = b
	b = SimBot.new()
	b.bot_name = "thorough"; b.description = "examines every specimen as much as possible"; b.max_tests = 8; b.allowance_reserve = 0
	out[b.bot_name] = b
	b = SimBot.new()
	b.bot_name = "destroyer"; b.description = "hammer and screwdriver only, up to 2 tests"; b.max_tests = 2
	b.allowed_tools = [&"hammer", &"screwdriver"]
	out[b.bot_name] = b
	b = SimBot.new()
	b.bot_name = "gentle"; b.description = "avoids damage where it can, up to 2 tests"; b.max_tests = 2; b.gentle = true
	out[b.bot_name] = b
	b = SimBot.new()
	b.bot_name = "free_only"; b.description = "hasty, never buys auctions"; b.max_tests = 1; b.use_auctions = false
	out[b.bot_name] = b
	b = SimBot.new()
	b.bot_name = "auction_lover"; b.description = "hasty, buys any +EV lot before free samples"; b.max_tests = 1; b.auctions_first = true
	out[b.bot_name] = b
	b = SimBot.new()
	b.bot_name = "newcomer"; b.description = "2 random tests, goes by gut feeling, no odds"; b.max_tests = 2; b.human = 1
	b.confidence_stop = 2.0; b.use_auctions = false
	out[b.bot_name] = b
	b = SimBot.new()
	b.bot_name = "guide_reader"; b.description = "2 random tests, compares each clue with the field guide"; b.max_tests = 2; b.human = 2
	b.confidence_stop = 2.0; b.use_auctions = false
	out[b.bot_name] = b
	return out

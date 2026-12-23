class_name ClassificationService
extends RefCounted
## ROCK / FAKE decisions, reveal and settlement (GDD §10, §11).
## Classification settles immediately (D8): CLASSIFIED -> SOLD in one step.
##
## Payouts (U4 penalty):
##   real  + ROCK  -> sale  = rolled value × condition
##   fake  + FAKE  -> scrap = scrap value × condition
##   fake  + ROCK  -> penalty = market rate (100%) × rolled claimed value
##   real  + FAKE  -> $0
## `stake` multiplies the sale and the penalty alike (Double Down chip).
## Permanent rewards (reputation, research, discoveries, collection) are
## written to the PlayerProfile at once, so they survive a failed run (§11.2).

var _economy: EconomyService
var _rules: ProgressionRules
var _lines: RevealLines
## Draws Lucky Pebble rolls (the run's PERKS stream). Null = no chance perks.
var _perk_rng: RandomNumberGenerator


func _init(economy: EconomyService, rules: ProgressionRules, lines: RevealLines, perk_rng: RandomNumberGenerator = null) -> void:
	_economy = economy
	_rules = rules
	_lines = lines
	_perk_rng = perk_rng


func classify(run: RunState, profile: PlayerProfile, market: MarketDefinition, instance: SpecimenInstance,
		decision: GameEnums.Classification, stake: float = 1.0) -> ActionResult:
	if instance == null:
		return ActionResult.failure(&"no_specimen", "nothing on the table")
	if decision == GameEnums.Classification.UNDECIDED:
		return ActionResult.failure(&"undecided", "choose ROCK or FAKE")
	if instance.is_finalized():
		return ActionResult.failure(&"already_classified", "this specimen has already been classified")
	if not instance.can_classify():
		return ActionResult.failure(&"cannot_classify", "specimen is %s" % GameEnums.state_name(instance.state()))
	var recorded := instance.record_classification(decision)
	if not recorded.ok:
		return recorded

	var definition := instance.hidden_definition()
	var material := instance.hidden_material()
	var is_real := instance.hidden_identity() == GameEnums.Identity.REAL
	var said_rock := decision == GameEnums.Classification.ROCK
	var id := instance.specimen_id()
	var cash_delta := 0
	var reputation_change := 0
	var research := 0
	var outcome: GameEnums.Outcome
	var mods := run.perk_mods
	var lucky := false

	if is_real and said_rock:
		outcome = GameEnums.Outcome.CORRECT_ROCK
		var sale := instance.hidden_rolled_value() * instance.condition() * mods.real_sale_multiplier * stake
		if mods.lucky_double_chance > 0.0 and _perk_rng != null and _perk_rng.randf() < mods.lucky_double_chance:
			lucky = true
			sale *= 2.0
			run.lucky_doubles += 1
		cash_delta = _economy.pay_out(run, GameEnums.LedgerType.SALE,
			roundi(sale), id, "Sold %s%s" % [definition.display_name, " (lucky!)" if lucky else ""])
		reputation_change = market.reputation_correct
	elif not is_real and not said_rock:
		outcome = GameEnums.Outcome.CORRECT_FAKE
		cash_delta = _economy.pay_out(run, GameEnums.LedgerType.SCRAP,
			roundi(definition.scrap_value * instance.condition() * mods.scrap_multiplier), id, "Scrapped %s" % definition.display_name)
		reputation_change = market.reputation_correct
	elif not is_real and said_rock:
		outcome = GameEnums.Outcome.FALSE_CERTIFY
		cash_delta = -_economy.apply_penalty(run,
			roundi(instance.hidden_rolled_value() * market.false_certify_penalty_rate * mods.penalty_multiplier * stake), id,
			"Refund + fine: %s was %s" % [definition.display_name, material.display_name])
		reputation_change = market.reputation_false_certify
	else:
		outcome = GameEnums.Outcome.FALSE_REJECT
		reputation_change = market.reputation_false_reject

	var correct := outcome == GameEnums.Outcome.CORRECT_ROCK or outcome == GameEnums.Outcome.CORRECT_FAKE
	if correct:
		research += _rules.research_correct
		if definition.rarity >= GameEnums.Rarity.RARE:
			research += _rules.research_rare
		profile.collection[String(definition.id)] = int(profile.collection.get(String(definition.id), 0)) + 1
		run.correct_classifications += 1
	elif outcome == GameEnums.Outcome.FALSE_CERTIFY:
		run.false_certifications += 1
	else:
		run.false_rejections += 1

	# Discovery: the first time a material is ever revealed, whatever the decision.
	var first_discovery := not profile.discovered_materials.has(String(material.id))
	if first_discovery:
		profile.discovered_materials.append(String(material.id))
		run.discovered_materials.append(String(material.id))
		research += _rules.research_new_material

	var rep_before := profile.reputation
	profile.change_reputation(reputation_change)
	var actual_rep_delta := profile.reputation - rep_before
	profile.add_research_points(research)
	run.reputation_delta += actual_rep_delta
	run.research_earned += research

	var lost_value := 0
	if instance.condition() < 1.0:
		run.specimens_damaged += 1
		if instance.is_destroyed():
			run.specimens_destroyed += 1
		if is_real:
			lost_value = instance.hidden_rolled_value() - roundi(instance.hidden_rolled_value() * instance.condition())
			run.damage_value_lost += lost_value

	var look := instance.appearance()
	if look != null and not run.seen_looks.has(look.id):
		run.seen_looks.append(look.id)

	var sold := instance.transition_to(GameEnums.SpecimenState.SOLD)
	assert(sold.ok, "classified specimen must settle")

	var reveal := RevealResult.new()
	reveal.specimen_id = id
	reveal.display_name = definition.display_name
	reveal.material_name = material.display_name
	reveal.identity = instance.hidden_identity()
	reveal.decision = decision
	reveal.outcome = outcome
	reveal.condition = instance.condition()
	reveal.value_lost_to_damage = lost_value
	reveal.cash_delta = cash_delta
	reveal.lucky = lucky
	reveal.doubled = stake > 1.0
	if look != null:
		reveal.appearance_id = look.id
		reveal.visual_variant = instance.appearance_variant()
	reveal.reputation_delta = actual_rep_delta
	reveal.research_delta = research
	reveal.first_discovery = first_discovery
	reveal.description = (material.reveal_flavor + " " + definition.description).strip_edges()
	reveal.flavor = _flavor_line(outcome, id, definition.display_name, material.display_name)
	return ActionResult.success({"reveal": reveal})


## Deterministic pick (no RNG needed for cosmetic text).
func _flavor_line(outcome: GameEnums.Outcome, seed_text: String, name: String, material: String) -> String:
	var lines := _lines.lines_for(outcome)
	if lines.is_empty():
		return ""
	var line := lines[absi(hash(seed_text)) % lines.size()]
	return line.format({"name": name, "material": material})

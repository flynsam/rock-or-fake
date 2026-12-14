class_name ExaminationService
extends RefCounted
## Validates and performs examinations (GDD §17.3 ExaminationManager):
## ownership, cash, allowance, specimen state and repeat rules, then
## generates observations through the EvidenceEngine and records history.
##
## Destructive tools roll damage through the DamageSystem BEFORE the readings
## are taken; measurements flagged `requires_damage` (screwdriver coating check,
## hammer fracture) are observed only when that use actually damaged the specimen
## (or an upgrade "peek" got them without damage).
##
## Every rule reads the tool's EffectiveTool (definition + the run's upgrade
## levels): costs, allowance saver, free tests, damage, peek and readings.
## Run perks (GDD §12) adjust it too: damage chance and destructive test cost
## (PerkModifiers.apply_to), steadier readings on looks classified earlier this
## run, and the occasional free clue.

## Name shown on clues given by the Suspicious Eyes perk.
const FREE_CLUE_SOURCE := "A hunch"

var _tools: Dictionary[StringName, ToolDefinition]
var _engine: EvidenceEngine
var _economy: EconomyService
var _rng: RandomNumberGenerator
var _damage: DamageSystem
var _upgrade_rng: RandomNumberGenerator
## "tool_id|levels" -> EffectiveTool, so measurements keep their identity
## (and the evidence engine's likelihood cache) for the whole run.
var _effective_cache: Dictionary[String, EffectiveTool] = {}
## "measurement id|cut" -> steadier copy (Grandpa's Notebook), kept for the run.
var _steadier_cache: Dictionary[String, ToolMeasurement] = {}


## damage_system / upgrade_rng may be null ONLY in unit tests that isolate the
## evidence engine; every real session passes both (RunSession does).
func _init(tools: Dictionary[StringName, ToolDefinition], engine: EvidenceEngine, economy: EconomyService,
		observation_rng: RandomNumberGenerator, damage_system: DamageSystem = null,
		upgrade_rng: RandomNumberGenerator = null) -> void:
	_tools = tools
	_engine = engine
	_economy = economy
	_rng = observation_rng
	_damage = damage_system
	_upgrade_rng = upgrade_rng


## The tool with this run's upgrade levels applied (null for unknown tools).
func effective_tool(run: RunState, tool_id: StringName) -> EffectiveTool:
	var tool: ToolDefinition = _tools.get(tool_id)
	if tool == null:
		return null
	var levels := run.levels_for(tool_id)
	var key := "%s|%s|%s" % [tool_id, str(levels), str(run.perk_ids)]
	if not _effective_cache.has(key):
		var eff := EffectiveTool.build(tool, levels)
		run.perk_mods.apply_to(eff)
		_effective_cache[key] = eff
	return _effective_cache[key]


## Checks every rule without changing anything. ok == the test may be run.
func validate(run: RunState, instance: SpecimenInstance, tool_id: StringName) -> ActionResult:
	var tool: ToolDefinition = _tools.get(tool_id)
	if tool == null:
		return ActionResult.failure(&"unknown_tool", "no tool '%s'" % tool_id)
	if not run.owns_tool(tool_id):
		return ActionResult.failure(&"tool_not_owned", "%s is locked" % tool.display_name)
	if instance == null:
		return ActionResult.failure(&"no_specimen", "nothing on the table")
	if instance.hidden_evidence() == null:
		return ActionResult.failure(&"no_evidence_context", "specimen was not generated for a market")
	if instance.is_destroyed():
		return ActionResult.failure(&"specimen_destroyed", "there is nothing left to examine")
	if not instance.can_examine():
		return ActionResult.failure(&"cannot_examine", "specimen is %s" % GameEnums.state_name(instance.state()))
	var previous := _last_record_for(instance, tool_id)
	if previous != null and is_equal_approx(previous.condition_after, instance.condition()):
		return ActionResult.failure(&"repeat_test", "%s already tested this specimen; it would show nothing new" % tool.display_name)
	var eff := effective_tool(run, tool_id)
	# D16: using a tool costs durability, never cash (works in debt).
	if run.track_durability and eff.wear_per_use > 0 and run.uses_left(tool_id) < eff.wear_per_use:
		return ActionResult.failure(&"worn_out", "%s is worn out: buy another copy" % tool.display_name)
	# The allowance must be there even if a saver upgrade might waive it.
	if run.allowance < eff.allowance_cost:
		return ActionResult.failure(&"insufficient_allowance", "need %d allowance, have %d" % [eff.allowance_cost, run.allowance])
	return ActionResult.success({"tool": eff})


## Runs a test. On success data = {"clues": Array[Clue], "wear": int,
## "allowance_cost": int, "damaged": bool, "damage": DamageEvent,
## "allowance_saved": bool, "no_wear": bool, "peeked": bool}. Nothing hidden is returned.
func examine(run: RunState, instance: SpecimenInstance, tool_id: StringName) -> ActionResult:
	var check := validate(run, instance, tool_id)
	if not check.ok:
		return check
	var tool: EffectiveTool = check.data["tool"]
	instance.transition_to(GameEnums.SpecimenState.EXAMINING)

	# Upgrade rolls: always draw all three so the stream never shifts.
	var no_wear := _chance(tool.no_wear_chance)
	var allowance_saved := _chance(tool.allowance_saver_chance)
	var peek_roll := _chance(tool.peek_chance)
	var wear := 0 if no_wear else tool.wear_per_use
	var allowance_cost := 0 if allowance_saved else tool.allowance_cost
	run.wear(tool.id, wear)
	var spent := run.spend_allowance(allowance_cost)
	assert(spent.ok, "validated allowance payment failed")
	run.tests_performed += 1

	var record := ExaminationRecord.new()
	record.sequence = instance.examination_history.size() + 1
	record.tool_id = tool.id
	record.tool_name = tool.display_name
	record.wear = wear
	record.allowance_cost = allowance_cost
	var event: DamageEvent
	if _damage != null:
		event = _damage.roll(tool.damage, instance)
	else:
		event = DamageEvent.new()
		event.condition_before = instance.condition()
		event.condition_after = instance.condition()
	record.damaged = event.damaged
	if event.rolled:
		instance.hidden_evidence().add_damage_roll(tool.damage, event)
	var peeked := peek_roll and not event.damaged
	var cut := _look_noise_cut(run, instance)
	for m in tool.measurements:
		if m.requires_damage and not (record.damaged or peeked):
			continue
		var o := _engine.observe(instance, tool.definition, _steadier(m, cut), _rng, record.sequence)
		if o == null:
			continue
		_engine.record(instance.hidden_evidence(), o)
		record.observations.append(o)
	record.condition_after = instance.condition()
	instance.examination_history.append(record)
	instance.transition_to(GameEnums.SpecimenState.AVAILABLE)

	return ActionResult.success({
		"clues": record.clues(),
		"wear": record.wear,
		"allowance_cost": record.allowance_cost,
		"damaged": record.damaged,
		"damage": event,
		"allowance_saved": allowance_saved and tool.allowance_cost > 0,
		"no_wear": no_wear and tool.wear_per_use > 0,
		"peeked": peeked and _has_damage_readings(tool),
	})


## Suspicious Eyes: one free reading from a random owned tool, without cost,
## allowance or damage (damage-gated readings are never chosen). Returns the
## clues shown (empty if nothing could be read).
func free_clue(run: RunState, instance: SpecimenInstance, rng: RandomNumberGenerator) -> Array[Clue]:
	var out: Array[Clue] = []
	if instance == null or instance.hidden_evidence() == null or instance.is_destroyed():
		return out
	var options: Array = []
	var ids: Array = _tools.keys()
	ids.sort()
	for tool_id: StringName in ids:
		if not run.owns_tool(tool_id):
			continue
		var eff := effective_tool(run, tool_id)
		for m in eff.measurements:
			if not m.requires_damage:
				options.append([eff, m])
	if options.is_empty():
		return out
	var pick: Array = options[rng.randi_range(0, options.size() - 1)]
	var eff: EffectiveTool = pick[0]
	var record := ExaminationRecord.new()
	record.sequence = instance.examination_history.size() + 1
	record.tool_id = &"perk_free_clue"
	record.tool_name = "%s (%s)" % [FREE_CLUE_SOURCE, eff.display_name]
	record.condition_after = instance.condition()
	var o := _engine.observe(instance, eff.definition, _steadier(pick[1], _look_noise_cut(run, instance)), _rng, record.sequence)
	if o == null:
		return out
	_engine.record(instance.hidden_evidence(), o)
	record.observations.append(o)
	instance.examination_history.append(record)
	return record.clues()


func _look_noise_cut(run: RunState, instance: SpecimenInstance) -> float:
	var cut := run.perk_mods.known_look_noise_cut
	if cut <= 0.0 or instance.appearance() == null or not run.seen_looks.has(instance.appearance().id):
		return 0.0
	return cut


func _steadier(m: ToolMeasurement, cut: float) -> ToolMeasurement:
	if cut <= 0.0 or m.noise_sd <= 0.0:
		return m
	var key := "%d|%s" % [m.get_instance_id(), cut]
	if not _steadier_cache.has(key):
		var copy := m.duplicate() as ToolMeasurement
		copy.noise_sd = m.noise_sd * (1.0 - cut)
		_steadier_cache[key] = copy
	return _steadier_cache[key]


func _chance(p: float) -> bool:
	if _upgrade_rng == null:
		assert(p <= 0.0, "upgrade chances need an upgrade RNG")
		return false
	return _upgrade_rng.randf() < p


func _has_damage_readings(tool: EffectiveTool) -> bool:
	for m in tool.measurements:
		if m.requires_damage:
			return true
	return false


func _last_record_for(instance: SpecimenInstance, tool_id: StringName) -> ExaminationRecord:
	for i in range(instance.examination_history.size() - 1, -1, -1):
		var r: ExaminationRecord = instance.examination_history[i]
		if r.tool_id == tool_id:
			return r
	return null

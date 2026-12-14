class_name EffectiveTool
extends RefCounted
## A tool's real stats for this run: its definition plus the upgrade levels the
## player owns (U1). Examination, damage and the evidence engine read this
## instead of the raw ToolDefinition. Built once per run; never mutates data.
##
## Reliability upgrades produce new ToolMeasurement objects with less noise or
## more detailed clue bins. The evidence engine derives likelihoods from them,
## so an upgraded tool is automatically, and honestly, more informative.

const MAX_ALLOWANCE_SAVER := 0.9

var definition: ToolDefinition
var levels: Dictionary[StringName, int] = {}
## D16: price of one more copy and how many uses it adds (mastery can raise it).
var copy_price: int
var uses_per_copy: int
## Durability one use costs (a perk can make it 0 for destructive tools).
var wear_per_use: int = 1
var allowance_cost: int
## Chance (0..1) that a test uses no allowance.
var allowance_saver_chance: float = 0.0
## Chance (0..1) that a use does not wear the tool.
var no_wear_chance: float = 0.0
## Chance (0..1) to get damage-only readings without damaging the specimen.
var peek_chance: float = 0.0
var damage: DamageProfile
var measurements: Array[ToolMeasurement] = []


static func build(tool: ToolDefinition, owned_levels: Dictionary[StringName, int] = {}) -> EffectiveTool:
	var e := EffectiveTool.new()
	e.definition = tool
	for attr in tool.upgrades:
		e.levels[attr.id] = clampi(int(owned_levels.get(attr.id, 0)), 0, attr.max_level)
	e._apply()
	return e


var id: StringName:
	get:
		return definition.id

var display_name: String:
	get:
		return definition.display_name


func level_of(attribute_id: StringName) -> int:
	return levels.get(attribute_id, 0)


func total_levels() -> int:
	var total := 0
	for v: int in levels.values():
		total += v
	return total


func is_destructive() -> bool:
	return damage != null and damage.is_destructive()


## Sum of one effect kind across all attributes at their current levels.
func effect_total(kind: UpgradeEffect.Kind, property_id: StringName = &"") -> float:
	var total := 0.0
	for attr in definition.upgrades:
		var level := level_of(attr.id)
		for eff in attr.effects:
			if eff.kind != kind:
				continue
			if property_id != &"" and eff.property != null and eff.property.id != property_id:
				continue
			total += eff.value_at(level)
	return total


func _active_effects(kind: UpgradeEffect.Kind) -> Array[UpgradeEffect]:
	var out: Array[UpgradeEffect] = []
	for attr in definition.upgrades:
		var level := level_of(attr.id)
		for eff in attr.effects:
			if eff.kind == kind and eff.is_active(level):
				out.append(eff)
	return out


func _apply() -> void:
	var t := definition
	allowance_cost = t.allowance_cost
	copy_price = t.copy_price
	uses_per_copy = maxi(1, roundi(t.uses_per_copy * (1.0 + maxf(0.0, effect_total(UpgradeEffect.Kind.EXTRA_USES)))))
	allowance_saver_chance = clampf(effect_total(UpgradeEffect.Kind.ALLOWANCE_SAVER), 0.0, MAX_ALLOWANCE_SAVER)
	no_wear_chance = clampf(effect_total(UpgradeEffect.Kind.NO_WEAR_CHANCE), 0.0, 0.9)
	peek_chance = clampf(effect_total(UpgradeEffect.Kind.PEEK_CHANCE), 0.0, 1.0)

	damage = DamageProfile.new()
	if t.damage != null:
		var chance_cut := clampf(effect_total(UpgradeEffect.Kind.DAMAGE_CHANCE_REDUCTION), 0.0, 1.0)
		var severity_cut := clampf(effect_total(UpgradeEffect.Kind.DAMAGE_SEVERITY_REDUCTION), 0.0, 1.0)
		damage.probability = t.damage.probability * (1.0 - chance_cut)
		damage.real_severity = t.damage.real_severity * (1.0 - severity_cut)
		damage.fake_severity = t.damage.fake_severity * (1.0 - severity_cut)
		damage.severity_variance = t.damage.severity_variance

	var finer := _active_effects(UpgradeEffect.Kind.FINER_READOUT)
	for m in t.measurements:
		measurements.append(_effective_measurement(m, finer))
	for eff in _active_effects(UpgradeEffect.Kind.NEW_READING):
		measurements.append(_effective_measurement(eff.measurement, finer))


func _effective_measurement(source: ToolMeasurement, finer: Array[UpgradeEffect]) -> ToolMeasurement:
	var prop_id := source.property_id()
	var bins := source.clue_bins
	var resolution := source.resolution
	# The most detailed active readout for this property wins.
	for eff in finer:
		if eff.property != null and eff.property.id == prop_id and eff.measurement.clue_bins.size() > bins.size():
			bins = eff.measurement.clue_bins
			if eff.measurement.resolution > 0.0:
				resolution = minf(resolution, eff.measurement.resolution) if resolution > 0.0 else eff.measurement.resolution
	var noise_cut := clampf(effect_total(UpgradeEffect.Kind.NOISE_REDUCTION, prop_id), 0.0, 1.0)
	if noise_cut == 0.0 and bins == source.clue_bins:
		return source # unchanged: share the definition's object (keeps engine caches warm)
	var m := ToolMeasurement.new()
	m.property = source.property
	m.resolution = resolution
	m.noise_sd = source.noise_sd * (1.0 - noise_cut)
	m.requires_damage = source.requires_damage
	m.clue_bins = bins
	return m

class_name DamageSystem
extends RefCounted
## Rolls tool damage (GDD §6.4, §7, §17.3). Damage never changes identity.
##
## chance   = tool probability x material fragility (clamped to [0, 1])
## severity = tool real/fake severity x material severity_multiplier
##            x a random spread of +/- severity_variance
## A specimen whose condition reaches 0 is destroyed.
## Non-destructive tools (probability 0) never roll and never damage.

var _rng: RandomNumberGenerator


func _init(damage_rng: RandomNumberGenerator) -> void:
	_rng = damage_rng


static func damage_chance(profile: DamageProfile, material: MaterialDefinition) -> float:
	if profile == null or not profile.is_destructive():
		return 0.0
	return clampf(profile.probability * material.fragility, 0.0, 1.0)


## Base severity before the random spread.
static func base_severity(profile: DamageProfile, material: MaterialDefinition) -> float:
	if profile == null:
		return 0.0
	var raw := profile.real_severity if material.identity == GameEnums.Identity.REAL else profile.fake_severity
	return clampf(raw * material.severity_multiplier, 0.0, 1.0)


## `profile` is the tool's EFFECTIVE damage profile (upgrades applied).
func roll(profile: DamageProfile, instance: SpecimenInstance) -> DamageEvent:
	var event := DamageEvent.new()
	event.condition_before = instance.condition()
	event.condition_after = instance.condition()
	var material := instance.hidden_material()
	var chance := damage_chance(profile, material)
	if chance <= 0.0 or instance.is_destroyed():
		return event
	event.rolled = true
	# Always draw both numbers so one roll never shifts the next.
	var hit := _rng.randf() < chance
	var spread := _rng.randf_range(-profile.severity_variance, profile.severity_variance)
	if not hit:
		return event
	var severity := clampf(base_severity(profile, material) * (1.0 + spread), 0.0, 1.0)
	instance.reduce_condition(severity)
	event.damaged = true
	event.condition_after = instance.condition()
	event.destroyed = instance.is_destroyed()
	return event

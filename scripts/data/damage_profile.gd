class_name DamageProfile
extends Resource
## Base damage behaviour of a tool. Material fragility (chance) and
## severity_multiplier are applied on top by DamageSystem.

@export_range(0.0, 1.0) var probability: float = 0.0
## Condition lost when a REAL specimen is damaged.
@export_range(0.0, 1.0) var real_severity: float = 0.0
## Condition lost when a FAKE specimen is damaged.
@export_range(0.0, 1.0) var fake_severity: float = 0.0
## Random spread of severity per hit: x (1 +/- variance), so no two hits are
## exactly alike (GDD §7 "do not apply the same damage outcome to every specimen").
@export_range(0.0, 1.0) var severity_variance: float = 0.3


func is_destructive() -> bool:
	return probability > 0.0


func validate(owner_label: String) -> PackedStringArray:
	var errors := PackedStringArray()
	for pair: Array in [["probability", probability], ["real_severity", real_severity], ["fake_severity", fake_severity], ["severity_variance", severity_variance]]:
		var v: float = pair[1]
		if v < 0.0 or v > 1.0:
			errors.append("%s: damage %s must be in [0, 1]" % [owner_label, pair[0]])
	return errors

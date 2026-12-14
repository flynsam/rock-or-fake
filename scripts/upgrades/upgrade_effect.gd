class_name UpgradeEffect
extends Resource
## One effect of a tool attribute (U1). Attributes are tool-specific, but they
## are built from these shared effect kinds so the engine stays generic.

enum Kind {
	## +chance that a test uses no allowance ("faster", U2).
	ALLOWANCE_SAVER,
	## +chance that a use does not wear the tool (D16; was "free test").
	NO_WEAR_CHANCE,
	## +fraction of uses per copy (D16; was "cheaper tests").
	EXTRA_USES,
	## -fraction of measurement noise (steadier, more reliable readings).
	NOISE_REDUCTION,
	## -fraction of the tool's damage chance.
	DAMAGE_CHANCE_REDUCTION,
	## -fraction of the tool's damage severity.
	DAMAGE_SEVERITY_REDUCTION,
	## chance to get the damage-only readings without damaging the specimen.
	PEEK_CHANCE,
	## replaces a measurement's clue bins with a more detailed set.
	FINER_READOUT,
	## adds a new measurement to the tool.
	NEW_READING,
}

@export var kind: Kind = Kind.ALLOWANCE_SAVER
## Per-level amount (scales_with_level) or flat amount once from_level is reached.
@export var amount: float = 0.0
@export var scales_with_level: bool = true
## Attribute level at which this effect starts (milestones use 3 or 5).
@export_range(1, 10) var from_level: int = 1
## NOISE_REDUCTION / FINER_READOUT: which property (null = every noisy reading).
@export var property: PropertyDefinition
## FINER_READOUT: replacement bins (property must match). NEW_READING: the added measurement.
@export var measurement: ToolMeasurement
## Player-facing text for milestones, e.g. "Hardness readout: 5 clues".
@export var milestone_text: String


func value_at(level: int) -> float:
	if level < from_level:
		return 0.0
	return amount * (level - from_level + 1) if scales_with_level else amount


func is_active(level: int) -> bool:
	return level >= from_level


func is_milestone() -> bool:
	return not milestone_text.is_empty()


static func kind_name(k: Kind) -> String:
	return Kind.keys()[k]


func validate(label: String) -> PackedStringArray:
	var errors := PackedStringArray()
	var l := "%s effect %s" % [label, kind_name(kind)]
	match kind:
		Kind.FINER_READOUT:
			if measurement == null or property == null:
				errors.append("%s: needs a property and a measurement" % l)
			elif measurement.property != property:
				errors.append("%s: measurement measures a different property" % l)
			else:
				errors.append_array(measurement.validate(l))
		Kind.NEW_READING:
			if measurement == null:
				errors.append("%s: needs a measurement" % l)
			else:
				errors.append_array(measurement.validate(l))
		_:
			if amount <= 0.0:
				errors.append("%s: amount must be > 0" % l)
	return errors

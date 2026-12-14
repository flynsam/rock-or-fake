class_name RevealLines
extends Resource
## Funny reveal lines per outcome (GDD §10.3). Placeholders: {name} = the
## specimen's revealed name, {material} = its real material.

@export var correct_rock: PackedStringArray = PackedStringArray()
@export var correct_fake: PackedStringArray = PackedStringArray()
@export var false_certify: PackedStringArray = PackedStringArray()
@export var false_reject: PackedStringArray = PackedStringArray()


func lines_for(outcome: GameEnums.Outcome) -> PackedStringArray:
	match outcome:
		GameEnums.Outcome.CORRECT_ROCK:
			return correct_rock
		GameEnums.Outcome.CORRECT_FAKE:
			return correct_fake
		GameEnums.Outcome.FALSE_CERTIFY:
			return false_certify
	return false_reject


func validate() -> PackedStringArray:
	var errors := PackedStringArray()
	for outcome: int in GameEnums.Outcome.values():
		if lines_for(outcome).is_empty():
			errors.append("reveal lines: no lines for %s" % GameEnums.outcome_name(outcome))
	return errors

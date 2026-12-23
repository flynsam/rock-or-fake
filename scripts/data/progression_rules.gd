class_name ProgressionRules
extends Resource
## Research point rewards (GDD §11.2). Prototype values, tune in data.

@export var research_correct: int = 1
@export var research_new_material: int = 5
@export var research_rare: int = 10
@export var research_complete_market: int = 15
@export var research_beat_target_50: int = 10
@export var research_full_run: int = 40
@export_group("Hot streak")
## Right calls in a row needed for one Double Down chip.
@export var streak_per_chip: int = 5
@export var max_chips: int = 2
## A chip on CERTIFY multiplies the sale AND the fine by this.
@export var double_down_multiplier: float = 2.0


func validate() -> PackedStringArray:
	var errors := PackedStringArray()
	for key: String in ["research_correct", "research_new_material", "research_rare", "research_complete_market",
			"research_beat_target_50", "research_full_run"]:
		if int(get(key)) < 0:
			errors.append("progression rules: %s must be >= 0" % key)
	if streak_per_chip < 1 or max_chips < 0 or double_down_multiplier < 1.0:
		errors.append("progression rules: invalid hot streak values")
	return errors

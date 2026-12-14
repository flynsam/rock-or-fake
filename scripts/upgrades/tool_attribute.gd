class_name ToolAttribute
extends Resource
## One upgradeable attribute of ONE tool (U1), e.g. the screwdriver's
## "Steady Grip". Levels are tool mastery, bought with research points in the
## Workshop at any time, also during a run (D15).

@export var id: StringName
@export var display_name: String
@export_multiline var description: String
@export_range(1, 10) var max_level: int = 5
## Research price of level 1; level L costs base_cost x cost_growth^(L-1).
@export var base_cost: int = 4
@export var cost_growth: float = 1.5
@export var effects: Array[UpgradeEffect] = []


## Price of buying `level` (1-based). 0 for levels outside 1..max_level.
func cost_for_level(level: int) -> int:
	if level < 1 or level > max_level:
		return 0
	return roundi(base_cost * pow(cost_growth, level - 1))


func total_cost() -> int:
	var total := 0
	for l in range(1, max_level + 1):
		total += cost_for_level(l)
	return total


func validate(tool_label: String) -> PackedStringArray:
	var errors := PackedStringArray()
	var label := "%s attribute '%s'" % [tool_label, id]
	if id == &"" or display_name.is_empty():
		errors.append("%s: id and display_name are required" % label)
	if base_cost <= 0 or cost_growth < 1.0:
		errors.append("%s: base_cost must be > 0 and cost_growth >= 1" % label)
	if effects.is_empty():
		errors.append("%s: no effects" % label)
	for e in effects:
		if e == null:
			errors.append("%s: null effect" % label)
			continue
		if e.from_level > max_level:
			errors.append("%s: effect starts at level %d, above max level %d" % [label, e.from_level, max_level])
		errors.append_array(e.validate(label))
	return errors

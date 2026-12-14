class_name PerkDefinition
extends Resource
## A temporary roguelite upgrade that lasts for the current run (GDD §12).
## Offered three at a time after a cleared market; the player keeps one.

@export var id: StringName
@export var display_name: String
@export_multiline var description: String
## The catch, shown in the offer (GDD §12.3: some perks have real downsides).
@export var downside: String
@export var rarity: GameEnums.Rarity = GameEnums.Rarity.COMMON
## Playstyle it supports (GDD §12.3), e.g. "Scientist", "Gambler".
@export var playstyle: String
@export var effects: Array[PerkEffect] = []


func validate() -> PackedStringArray:
	var errors := PackedStringArray()
	var label := "perk '%s'" % id
	if id == &"" or display_name.is_empty() or description.is_empty():
		errors.append("%s: id, display_name and description are required" % label)
	if effects.is_empty():
		errors.append("%s: no effects" % label)
	for e in effects:
		if e == null:
			errors.append("%s: null effect" % label)
		else:
			errors.append_array(e.validate(label))
	return errors

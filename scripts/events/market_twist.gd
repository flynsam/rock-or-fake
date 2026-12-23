class_name MarketTwist
extends Resource
## Something unusual about one market day (GDD §14 modifiers, §23.12 market
## events). A twist is a bundle of PerkEffects that lasts for one stage, so it
## goes through the same code as perks and the hidden odds stay honest.
## Every twist has an upside and a catch.

@export var id: StringName
@export var display_name: String
@export_multiline var description: String
@export var upside: String
@export var catch_text: String
@export var effects: Array[PerkEffect] = []


func validate() -> PackedStringArray:
	var errors := PackedStringArray()
	var label := "twist '%s'" % id
	if id == &"" or display_name.is_empty() or description.is_empty():
		errors.append("%s: id, display_name and description are required" % label)
	if upside.is_empty() or catch_text.is_empty():
		errors.append("%s: needs an upside and a catch" % label)
	if effects.is_empty():
		errors.append("%s: no effects" % label)
	for e in effects:
		if e == null:
			errors.append("%s: null effect" % label)
		else:
			errors.append_array(e.validate(label))
	return errors

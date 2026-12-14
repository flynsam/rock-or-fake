class_name SpecimenView
extends RefCounted
## Player-safe snapshot of a specimen (GDD §26). This is the ONLY specimen
## object UI code may receive before classification. It deliberately has no
## identity, material, definition id, hidden properties or exact value.

var specimen_id: String
var appearance_id: StringName
var public_name: String
var public_description: String
var visual_variant: String
var condition: float
var is_destroyed: bool
## Short wording for the condition, e.g. "Scuffed".
var condition_label: String
var acquired_from: GameEnums.AcquisitionSource
var state: GameEnums.SpecimenState
var can_examine: bool
var can_classify: bool
## Player-facing clue texts, in discovery order.
var clues: PackedStringArray = PackedStringArray()
## Display names of the tools used, in order (examination history).
var tests_performed: PackedStringArray = PackedStringArray()


static func from_instance(instance: SpecimenInstance) -> SpecimenView:
	var view := SpecimenView.new()
	var look := instance.appearance()
	view.specimen_id = instance.specimen_id()
	view.appearance_id = look.id
	view.public_name = look.public_name
	view.public_description = look.public_description
	view.visual_variant = instance.appearance_variant()
	view.condition = instance.condition()
	view.is_destroyed = instance.is_destroyed()
	view.condition_label = describe_condition(instance.condition())
	view.acquired_from = instance.acquired_from()
	view.state = instance.state()
	view.can_examine = instance.can_examine()
	view.can_classify = instance.can_classify()
	for record in instance.examination_history:
		view.tests_performed.append(record.tool_name)
		for clue in record.clues():
			view.clues.append(clue.text)
	return view


static func describe_condition(value: float) -> String:
	if value <= 0.0:
		return "Destroyed"
	if value >= 1.0:
		return "Pristine"
	if value >= 0.75:
		return "Scuffed"
	if value >= 0.5:
		return "Chipped"
	if value >= 0.25:
		return "Cracked"
	return "Badly damaged"


func to_dictionary() -> Dictionary:
	return {
		"specimen_id": specimen_id,
		"appearance_id": appearance_id,
		"public_name": public_name,
		"public_description": public_description,
		"visual_variant": visual_variant,
		"condition": condition,
		"is_destroyed": is_destroyed,
		"condition_label": condition_label,
		"acquired_from": GameEnums.source_name(acquired_from),
		"state": GameEnums.state_name(state),
		"can_examine": can_examine,
		"can_classify": can_classify,
		"clues": clues,
		"tests_performed": tests_performed,
	}

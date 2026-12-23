class_name CustomerDefinition
extends Resource
## A customer who wants one particular kind of rock (GDD §23.3 requests).
## The LOOK they want is rolled per market; the customer decides how picky
## they are about condition and what they pay on top of the sale.

@export var id: StringName
@export var display_name: String
## Placeholder: {look} = the public name of the wanted look, lower case.
@export_multiline var request: String
@export var thanks: String
## The specimen must be real, certified, and at least this intact (0..1].
@export_range(0.05, 1.0) var min_condition: float = 0.5
@export var bonus: int = 30
## First stage (1-based) this customer can show up in.
@export var min_stage: int = 1


func validate() -> PackedStringArray:
	var errors := PackedStringArray()
	var label := "customer '%s'" % id
	if id == &"" or display_name.is_empty() or thanks.is_empty():
		errors.append("%s: id, display_name and thanks are required" % label)
	if not request.contains("{look}"):
		errors.append("%s: request must say what they want with {look}" % label)
	if min_condition <= 0.0 or min_condition > 1.0:
		errors.append("%s: min_condition must be in (0, 1]" % label)
	if bonus <= 0 or min_stage < 1:
		errors.append("%s: bonus must be > 0 and min_stage >= 1" % label)
	return errors

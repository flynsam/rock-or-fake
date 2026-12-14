class_name MaterialDefinition
extends Resource
## What a specimen is actually made of. HIDDEN from the player until reveal.
## Identity (REAL/FAKE) lives here so a specimen's identity can never drift
## from its physics.

@export var id: StringName
@export var display_name: String
@export var identity: GameEnums.Identity = GameEnums.Identity.REAL
## Broad family, e.g. "silicate", "sulfide", "polymer", "glass".
@export var family: StringName
@export var properties: Array[PropertySpec] = []
@export_group("Damage")
## Multiplies a tool's damage probability for this material (1.0 = unchanged).
@export var fragility: float = 1.0
## Multiplies a tool's damage severity for this material (1.0 = unchanged).
@export var severity_multiplier: float = 1.0
@export_group("Presentation")
@export_multiline var reveal_flavor: String
@export var tags: PackedStringArray = PackedStringArray()


func get_spec(property_id: StringName) -> PropertySpec:
	for spec in properties:
		if spec != null and spec.property_id() == property_id:
			return spec
	return null


func has_property(property_id: StringName) -> bool:
	return get_spec(property_id) != null


func validate() -> PackedStringArray:
	var errors := PackedStringArray()
	var label := "material '%s'" % id
	if id == &"":
		errors.append("%s: id is empty" % label)
	if display_name.is_empty():
		errors.append("%s: display_name is empty" % label)
	if fragility < 0.0:
		errors.append("%s: fragility < 0" % label)
	if severity_multiplier < 0.0:
		errors.append("%s: severity_multiplier < 0" % label)
	var seen := {}
	for spec in properties:
		if spec == null:
			errors.append("%s: null property spec" % label)
			continue
		errors.append_array(spec.validate(label))
		if seen.has(spec.property_id()):
			errors.append("%s: property '%s' defined twice" % [label, spec.property_id()])
		seen[spec.property_id()] = true
	return errors

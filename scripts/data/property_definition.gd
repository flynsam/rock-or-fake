class_name PropertyDefinition
extends Resource
## A measurable physical property (hardness, density, fluorescence...).
## evidence_group links properties that carry correlated information (GDD §5.4).

@export var id: StringName
@export var display_name: String
@export var kind: GameEnums.PropertyKind = GameEnums.PropertyKind.NUMBER
@export var evidence_group: StringName
@export var unit: String
@export_group("Number range")
@export var min_value: float = 0.0
@export var max_value: float = 0.0
@export_group("Category values")
## Allowed values for CATEGORY properties. BOOL properties use "true"/"false" implicitly.
@export var categories: PackedStringArray = PackedStringArray()


func allowed_values() -> PackedStringArray:
	match kind:
		GameEnums.PropertyKind.BOOL:
			return PackedStringArray(["true", "false"])
		GameEnums.PropertyKind.CATEGORY:
			return categories
	return PackedStringArray()


func validate() -> PackedStringArray:
	var errors := PackedStringArray()
	var label := "property '%s'" % id
	if id == &"":
		errors.append("%s: id is empty" % label)
	if evidence_group == &"":
		errors.append("%s: evidence_group is empty" % label)
	match kind:
		GameEnums.PropertyKind.NUMBER:
			if max_value < min_value:
				errors.append("%s: max_value < min_value" % label)
		GameEnums.PropertyKind.CATEGORY:
			if categories.is_empty():
				errors.append("%s: CATEGORY property has no categories" % label)
	return errors

class_name PropertySpec
extends Resource
## How one property is distributed for a material.
## NUMBER: uniform in [number_min, number_max] (equal values = fixed).
## BOOL: fixed bool_value.
## CATEGORY: weighted choice (e.g. fluorescence "VARIABLE" in the GDD).
## Rolled ONCE per specimen instance at generation time and then fixed.

@export var property: PropertyDefinition
@export_group("Number")
@export var number_min: float = 0.0
@export var number_max: float = 0.0
@export_group("Bool")
@export var bool_value: bool = false
@export_group("Category")
@export var categories: PackedStringArray = PackedStringArray()
@export var weights: PackedFloat32Array = PackedFloat32Array()


func property_id() -> StringName:
	return property.id if property != null else &""


func roll(rng: RandomNumberGenerator) -> Variant:
	match property.kind:
		GameEnums.PropertyKind.NUMBER:
			if is_equal_approx(number_min, number_max):
				return number_min
			return snappedf(rng.randf_range(number_min, number_max), 0.01)
		GameEnums.PropertyKind.BOOL:
			return bool_value
		GameEnums.PropertyKind.CATEGORY:
			return categories[rng.rand_weighted(weights)]
	return null


## Returns true if value is something this spec could have rolled.
func can_produce(value: Variant) -> bool:
	match property.kind:
		GameEnums.PropertyKind.NUMBER:
			return (typeof(value) == TYPE_FLOAT or typeof(value) == TYPE_INT) \
				and float(value) >= number_min - 0.001 and float(value) <= number_max + 0.001
		GameEnums.PropertyKind.BOOL:
			return typeof(value) == TYPE_BOOL and value == bool_value
		GameEnums.PropertyKind.CATEGORY:
			var index := categories.find(str(value))
			return index >= 0 and weights[index] > 0.0
	return false


func validate(owner_label: String) -> PackedStringArray:
	var errors := PackedStringArray()
	if property == null:
		errors.append("%s: property spec has no property" % owner_label)
		return errors
	var label := "%s.%s" % [owner_label, property.id]
	match property.kind:
		GameEnums.PropertyKind.NUMBER:
			if number_max < number_min:
				errors.append("%s: number_max < number_min" % label)
			if number_min < property.min_value or number_max > property.max_value:
				errors.append("%s: range [%s, %s] is outside the property's valid range [%s, %s]"
					% [label, number_min, number_max, property.min_value, property.max_value])
		GameEnums.PropertyKind.CATEGORY:
			if categories.is_empty():
				errors.append("%s: no categories" % label)
			if categories.size() != weights.size():
				errors.append("%s: categories and weights differ in length" % label)
			var total := 0.0
			for w in weights:
				if w < 0.0:
					errors.append("%s: negative weight" % label)
				total += w
			if total <= 0.0:
				errors.append("%s: weights sum to zero" % label)
			for c in categories:
				if not property.categories.has(c):
					errors.append("%s: category '%s' is not allowed by the property" % [label, c])
	return errors

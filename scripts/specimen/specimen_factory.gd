class_name SpecimenFactory
extends RefCounted
## Creates SpecimenInstances from definitions: rolls hidden properties, value
## and appearance variant once, and assigns a unique id.
## Creates an instance from a GIVEN definition. Weighted selection from
## market pools is done by SpecimenGenerator, which owns one factory per run
## so instance ids stay unique across the whole run.

var id_prefix: String

var _rng: RandomNumberGenerator
var _next_serial: int = 1


func _init(rng: RandomNumberGenerator, prefix: String = "S") -> void:
	_rng = rng
	id_prefix = prefix


## rng: optional stream to roll with (e.g. the auction stream); defaults to the factory's own.
func create(definition: SpecimenDefinition, rng: RandomNumberGenerator = null) -> SpecimenInstance:
	assert(definition != null and definition.material != null, "SpecimenFactory.create: invalid definition")
	var roll_rng := rng if rng != null else _rng
	var rolled := {}
	for spec in definition.material.properties:
		rolled[spec.property_id()] = spec.roll(roll_rng)
	var variance := definition.value_variance
	var value := maxi(0, roundi(definition.base_value * (1.0 + roll_rng.randf_range(-variance, variance))))
	var variant := ""
	var variants := definition.appearance.visual_variants
	if not variants.is_empty():
		variant = variants[roll_rng.randi_range(0, variants.size() - 1)]
	var new_id := "%s-%05d" % [id_prefix, _next_serial]
	_next_serial += 1
	return SpecimenInstance.new(new_id, definition, rolled, value, variant)

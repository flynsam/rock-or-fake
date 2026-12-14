class_name SpecimenDefinition
extends Resource
## Static template for a specimen. Combines hidden physics (material) with
## public presentation (appearance) and economy values.

@export var id: StringName
## Shown ONLY after classification (reveal).
@export var display_name: String
@export var material: MaterialDefinition
@export var appearance: AppearanceDefinition
@export_group("Economy")
## For REAL specimens: normal market value. For FAKES: the value it is being
## passed off as (used for false-certification penalties).
@export var base_value: int = 0
## Per-instance value roll: base_value * (1 ± value_variance).
@export_range(0.0, 0.9) var value_variance: float = 0.15
## Paid when a FAKE is correctly rejected (scaled by condition later).
@export var scrap_value: int = 0
@export_group("Generation")
@export var rarity: GameEnums.Rarity = GameEnums.Rarity.COMMON
@export var generation_weight: float = 1.0
@export_group("Presentation")
@export_multiline var description: String
@export var tags: PackedStringArray = PackedStringArray()


## Identity is derived from the material and cannot be set independently.
func get_identity() -> GameEnums.Identity:
	return material.identity


func validate() -> PackedStringArray:
	var errors := PackedStringArray()
	var label := "specimen '%s'" % id
	if id == &"":
		errors.append("%s: id is empty" % label)
	if display_name.is_empty():
		errors.append("%s: display_name is empty" % label)
	if material == null:
		errors.append("%s: no material" % label)
	if appearance == null:
		errors.append("%s: no appearance" % label)
	if base_value < 0:
		errors.append("%s: base_value < 0" % label)
	if scrap_value < 0:
		errors.append("%s: scrap_value < 0" % label)
	if generation_weight <= 0.0:
		errors.append("%s: generation_weight must be > 0" % label)
	if value_variance < 0.0 or value_variance >= 1.0:
		errors.append("%s: value_variance must be in [0, 1)" % label)
	return errors

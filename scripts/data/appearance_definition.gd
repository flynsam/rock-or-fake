class_name AppearanceDefinition
extends Resource
## PUBLIC look of a specimen, shared by a real material and its imitations.
## Everything the player sees before reveal comes from here, so the sprite
## or name can never give away identity (see DESIGN_DECISIONS.md, leak fix).

@export var id: StringName
@export var public_name: String
@export_multiline var public_description: String
## Visual variant keys (sprite names). Rolled per instance from this shared pool.
@export var visual_variants: PackedStringArray = PackedStringArray()


func validate() -> PackedStringArray:
	var errors := PackedStringArray()
	var label := "appearance '%s'" % id
	if id == &"":
		errors.append("%s: id is empty" % label)
	if public_name.is_empty():
		errors.append("%s: public_name is empty" % label)
	if visual_variants.is_empty():
		errors.append("%s: no visual variants" % label)
	return errors

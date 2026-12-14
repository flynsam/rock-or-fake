class_name ToolDefinition
extends Resource
## An examination tool. All numbers are data so balancing never touches code.

@export var id: StringName
@export var display_name: String
@export_range(1, 4) var generation: int = 1
@export_multiline var description: String
@export_group("Costs")
## Research points to unlock the tool permanently (D15). Ignored when starts_owned is true.
@export var research_cost: int = 0
## D16: tools cost nothing per use. A copy is bought with cash (or Savings
## between runs) and lasts `uses_per_copy` uses; copies stack.
@export var copy_price: int = 10
@export var uses_per_copy: int = 10
@export var allowance_cost: int = 1
## Owned in a fresh profile (D1: all Gen-1 tools).
@export var starts_owned: bool = false
@export_group("Behaviour")
@export var measurements: Array[ToolMeasurement] = []
@export var damage: DamageProfile
@export_group("Upgrades")
## The tool's own upgrade tree (U1): 3-4 tool-specific attributes.
@export var upgrades: Array[ToolAttribute] = []
@export_group("Unlock")
## Minimum permanent reputation before the tool can be bought.
@export var required_reputation: int = 0


func is_destructive() -> bool:
	return damage != null and damage.is_destructive()


func get_attribute(attribute_id: StringName) -> ToolAttribute:
	for a in upgrades:
		if a != null and a.id == attribute_id:
			return a
	return null


## Every measurement this tool can ever use, including upgrade readouts.
func all_measurements() -> Array[ToolMeasurement]:
	var out: Array[ToolMeasurement] = []
	out.append_array(measurements)
	for a in upgrades:
		if a == null:
			continue
		for e in a.effects:
			if e != null and e.measurement != null:
				out.append(e.measurement)
	return out


func measured_property_ids() -> Array[StringName]:
	var ids: Array[StringName] = []
	for m in measurements:
		if m != null and m.property != null:
			ids.append(m.property.id)
	return ids


func validate() -> PackedStringArray:
	var errors := PackedStringArray()
	var label := "tool '%s'" % id
	if id == &"":
		errors.append("%s: id is empty" % label)
	if display_name.is_empty():
		errors.append("%s: display_name is empty" % label)
	if generation < 1 or generation > 4:
		errors.append("%s: generation must be 1-4" % label)
	if research_cost < 0 or copy_price <= 0 or uses_per_copy <= 0 or allowance_cost < 0:
		errors.append("%s: research cost and allowance must be >= 0, copy price and uses per copy > 0" % label)
	if not starts_owned and research_cost <= 0:
		errors.append("%s: a tool that is not owned at the start needs a research_cost > 0" % label)
	if measurements.is_empty():
		errors.append("%s: no measurements" % label)
	if damage == null:
		errors.append("%s: no damage profile (use probability 0 for safe tools)" % label)
	else:
		errors.append_array(damage.validate(label))
	var has_always_on := false
	for m in measurements:
		if m == null:
			errors.append("%s: null measurement" % label)
			continue
		errors.append_array(m.validate(label))
		if not m.requires_damage:
			has_always_on = true
		if m.requires_damage and not is_destructive():
			errors.append("%s: measurement requires damage but the tool can never damage" % label)
	var seen_attrs := {}
	for a in upgrades:
		if a == null:
			errors.append("%s: null upgrade attribute" % label)
			continue
		if seen_attrs.has(a.id):
			errors.append("%s: duplicate upgrade attribute '%s'" % [label, a.id])
		seen_attrs[a.id] = true
		errors.append_array(a.validate(label))
		for e in a.effects:
			if e != null and e.measurement != null and e.measurement.requires_damage and not is_destructive():
				errors.append("%s: upgrade reading requires damage but the tool can never damage" % label)
	if not measurements.is_empty() and not has_always_on:
		errors.append("%s: every measurement requires damage; a test could reveal nothing" % label)
	return errors

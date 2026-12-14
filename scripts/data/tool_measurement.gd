class_name ToolMeasurement
extends Resource
## One property a tool can measure, and how coarsely.

@export var property: PropertyDefinition
## NUMBER only: observed values are rounded to this step (0 = exact).
@export var resolution: float = 0.0
## NUMBER only: standard deviation of measurement noise (0 = none).
@export var noise_sd: float = 0.0
## If true, this property is only observed when the test damages the specimen
## (e.g. hammer fracture reveals internal structure).
@export var requires_damage: bool = false
@export var clue_bins: Array[ClueBin] = []


func property_id() -> StringName:
	return property.id if property != null else &""


## Returns the bin that a given observed value falls into (null if none).
func bin_for(observed: Variant) -> ClueBin:
	if property == null or clue_bins.is_empty():
		return null
	if property.kind == GameEnums.PropertyKind.NUMBER:
		var value := float(observed)
		for i in clue_bins.size():
			if i == clue_bins.size() - 1 or value <= clue_bins[i].max_value:
				return clue_bins[i]
		return null
	var key := str(observed).to_lower() if property.kind == GameEnums.PropertyKind.BOOL else str(observed)
	for b in clue_bins:
		if b.match_value == key:
			return b
	return null


func validate(owner_label: String) -> PackedStringArray:
	var errors := PackedStringArray()
	if property == null:
		errors.append("%s: measurement has no property" % owner_label)
		return errors
	var label := "%s.%s" % [owner_label, property.id]
	if clue_bins.is_empty():
		errors.append("%s: no clue bins" % label)
		return errors
	var seen_ids := {}
	for b in clue_bins:
		if b == null:
			errors.append("%s: null clue bin" % label)
			return errors
		if b.clue_id == &"" or b.text.strip_edges().is_empty():
			errors.append("%s: clue bin missing id or text" % label)
		if seen_ids.has(b.clue_id):
			errors.append("%s: duplicate clue id '%s'" % [label, b.clue_id])
		seen_ids[b.clue_id] = true
	if property.kind == GameEnums.PropertyKind.NUMBER:
		if resolution < 0.0 or noise_sd < 0.0:
			errors.append("%s: resolution and noise_sd must be >= 0" % label)
		for i in range(1, clue_bins.size() - 1):
			if clue_bins[i].max_value <= clue_bins[i - 1].max_value:
				errors.append("%s: NUMBER bins must have ascending max_value" % label)
	else:
		# Every possible value must map to exactly one clue.
		for value in property.allowed_values():
			var count := 0
			for b in clue_bins:
				if b.match_value == value:
					count += 1
			if count != 1:
				errors.append("%s: value '%s' must match exactly one clue bin (found %d)" % [label, value, count])
	return errors

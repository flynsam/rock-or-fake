class_name FieldGuide
extends RefCounted
## What the player's pocket guide says a tool SHOULD show for a public look:
## the real mineral always, imitations only once the player has unmasked that
## material. Reference knowledge only: it is built from the look and the
## profile, never from the specimen on the table, so it can't leak its truth.
## Readings are the tool's usual ones; the real test is noisy and can differ.

## Readings rarer than this are left out ("usually").
const COMMON := 0.2


class Entry:
	extends RefCounted
	var material_name: String
	var is_real: bool
	## Clue texts by property id; damage-only readings are kept apart.
	var readings: Dictionary[StringName, PackedStringArray] = {}
	var inside: Dictionary[StringName, PackedStringArray] = {}


	func same_as(other: Entry) -> bool:
		return readings == other.readings and inside == other.inside


	func text() -> String:
		var parts := PackedStringArray()
		for id in readings:
			parts.append(FieldGuide.either(readings[id]))
		for id in inside:
			parts.append("If it chips: " + FieldGuide.either(inside[id]))
		return " ".join(parts)


## The real mineral first, then the known imitations by name.
static func entries(content: ContentRegistry, profile: PlayerProfile, tool: EffectiveTool, look_id: StringName) -> Array[Entry]:
	var real: Array[Entry] = []
	var fakes: Array[Entry] = []
	var seen := {}
	var ids: Array = content.specimens.keys()
	ids.sort()
	for id: StringName in ids:
		var def := content.get_specimen(id)
		var mat := def.material
		if def.appearance.id != look_id or seen.has(mat.id):
			continue
		seen[mat.id] = true
		var is_real := mat.identity == GameEnums.Identity.REAL
		if is_real:
			real.append(_entry(mat, tool))
		elif profile.discovered_materials.has(String(mat.id)):
			fakes.append(_entry(mat, tool))
	real.append_array(fakes)
	return real


## "A" or "A (or: B)" from the likely readings, most likely first.
static func either(texts: PackedStringArray) -> String:
	return texts[0] if texts.size() == 1 else "%s (or: %s)" % [texts[0], " ".join(texts.slice(1))]


static func _entry(mat: MaterialDefinition, tool: EffectiveTool) -> Entry:
	var e := Entry.new()
	e.material_name = mat.display_name
	e.is_real = mat.identity == GameEnums.Identity.REAL
	for m in tool.measurements:
		var spec := mat.get_spec(m.property_id())
		if spec == null:
			continue
		var likely := _likely(m, spec)
		if not likely.is_empty():
			(e.inside if m.requires_damage else e.readings)[m.property_id()] = likely
	return e


static func _likely(m: ToolMeasurement, spec: PropertySpec) -> PackedStringArray:
	var share := {}
	match m.property.kind:
		GameEnums.PropertyKind.NUMBER:
			for i in 21:
				var v := lerpf(spec.number_min, spec.number_max, i / 20.0)
				_add(share, m.bin_for(snappedf(v, m.resolution) if m.resolution > 0.0 else v), 1.0 / 21.0)
		GameEnums.PropertyKind.BOOL:
			_add(share, m.bin_for(spec.bool_value), 1.0)
		GameEnums.PropertyKind.CATEGORY:
			var total := 0.0
			for w in spec.weights:
				total += w
			for i in spec.categories.size():
				_add(share, m.bin_for(spec.categories[i]), spec.weights[i] / total)
	var texts: Array = share.keys().filter(func(t: String) -> bool: return share[t] >= COMMON)
	texts.sort_custom(func(a: String, b: String) -> bool: return share[a] > share[b] + 0.0001)
	return PackedStringArray(texts)


static func _add(share: Dictionary, bin: ClueBin, amount: float) -> void:
	if bin != null:
		share[bin.text] = float(share.get(bin.text, 0.0)) + amount

class_name ContentRegistry
extends RefCounted
## Loads, indexes and validates all static content definitions.
## Never crashes on bad data: problems are collected as error strings.

const DEFAULT_ROOT := "res://resources"
## Words a clue must never contain: clues describe observations, not verdicts.
const FORBIDDEN_CLUE_WORDS: PackedStringArray = ["real", "fake", "genuine", "counterfeit", "authentic", "imitation"]

var properties: Dictionary[StringName, PropertyDefinition] = {}
var materials: Dictionary[StringName, MaterialDefinition] = {}
var appearances: Dictionary[StringName, AppearanceDefinition] = {}
var specimens: Dictionary[StringName, SpecimenDefinition] = {}
var tools: Dictionary[StringName, ToolDefinition] = {}
var markets: Dictionary[StringName, MarketDefinition] = {}
var runs: Dictionary[StringName, RunDefinition] = {}
var perks: Dictionary[StringName, PerkDefinition] = {}
var twists: Dictionary[StringName, MarketTwist] = {}
var customers: Dictionary[StringName, CustomerDefinition] = {}

## Single rule resources (res://resources/rules/).
var progression_rules: ProgressionRules
var reveal_lines: RevealLines
var seller_notes: SellerNotes

## Problems found while reading files (missing folders, wrong types, duplicates).
var load_errors: PackedStringArray = PackedStringArray()


func load_from(root: String = DEFAULT_ROOT) -> void:
	_load_folder(root.path_join("properties"), PropertyDefinition, properties)
	_load_folder(root.path_join("materials"), MaterialDefinition, materials)
	_load_folder(root.path_join("appearances"), AppearanceDefinition, appearances)
	_load_folder(root.path_join("specimens"), SpecimenDefinition, specimens)
	_load_folder(root.path_join("tools"), ToolDefinition, tools)
	_load_folder(root.path_join("markets"), MarketDefinition, markets)
	_load_folder(root.path_join("runs"), RunDefinition, runs)
	_load_folder(root.path_join("perks"), PerkDefinition, perks)
	_load_folder(root.path_join("twists"), MarketTwist, twists)
	_load_folder(root.path_join("orders"), CustomerDefinition, customers)
	progression_rules = _load_single(root.path_join("rules/progression_rules.tres"), ProgressionRules)
	reveal_lines = _load_single(root.path_join("rules/reveal_lines.tres"), RevealLines)
	seller_notes = _load_single(root.path_join("rules/seller_notes.tres"), SellerNotes)


## Adds a definition built in code (used by tests). Returns false on duplicate/unknown type.
func register(definition: Resource) -> bool:
	var target: Variant = _target_for(definition)
	if target == null:
		load_errors.append("register: unsupported resource type")
		return false
	var def_id: StringName = definition.get("id")
	if target.has(def_id):
		load_errors.append("duplicate id '%s'" % def_id)
		return false
	target[def_id] = definition
	return true


func get_specimen(def_id: StringName) -> SpecimenDefinition:
	return specimens.get(def_id)


func get_tool(def_id: StringName) -> ToolDefinition:
	return tools.get(def_id)


func get_market(def_id: StringName) -> MarketDefinition:
	return markets.get(def_id)


func get_run(def_id: StringName) -> RunDefinition:
	return runs.get(def_id)


func get_perk(def_id: StringName) -> PerkDefinition:
	return perks.get(def_id)


func perk_list() -> Array[PerkDefinition]:
	var out: Array[PerkDefinition] = []
	for p: PerkDefinition in perks.values():
		out.append(p)
	return out


## Public claim for an appearance: the most common REAL specimen with that look
## in the pool (sellers always claim the real thing, real or not).
static func claimed_name(appearance_id: StringName, pool: Array[WeightedEntry]) -> String:
	var best: SpecimenDefinition = null
	var best_w := -1.0
	for e in pool:
		if e == null or e.specimen == null or e.specimen.appearance == null:
			continue
		if e.specimen.appearance.id != appearance_id or e.specimen.get_identity() != GameEnums.Identity.REAL:
			continue
		if e.effective_weight() > best_w:
			best_w = e.effective_weight()
			best = e.specimen
	return best.display_name if best != null else "Mystery rock"


## Sorted by id, so a seed always means the same day.
func twist_list() -> Array[MarketTwist]:
	var out: Array[MarketTwist] = []
	var ids: Array = twists.keys()
	ids.sort_custom(func(a: StringName, b: StringName) -> bool: return String(a) < String(b))
	for id: StringName in ids:
		out.append(twists[id])
	return out


func customer_list() -> Array[CustomerDefinition]:
	var out: Array[CustomerDefinition] = []
	var ids: Array = customers.keys()
	ids.sort_custom(func(a: StringName, b: StringName) -> bool: return String(a) < String(b))
	for id: StringName in ids:
		out.append(customers[id])
	return out


func starting_tool_ids() -> Array[String]:
	var ids: Array[String] = []
	for t: ToolDefinition in tools.values():
		if t.starts_owned:
			ids.append(String(t.id))
	ids.sort()
	return ids


## D16: one copy of each starter tool ("tool_id" -> uses).
func starting_stock() -> Dictionary:
	var out := {}
	for id in starting_tool_ids():
		out[id] = tools[StringName(id)].uses_per_copy
	return out


## A fresh profile: starter tools, starter copies, default markets.
func new_profile() -> PlayerProfile:
	return PlayerProfile.create_default(starting_tool_ids(), default_market_ids(), starting_stock())


func default_run_ids() -> Array[String]:
	var ids: Array[String] = []
	for r: RunDefinition in runs.values():
		if r.unlocked_by_default:
			ids.append(String(r.id))
	ids.sort()
	return ids


func default_market_ids() -> Array[String]:
	var ids: Array[String] = []
	for m: MarketDefinition in markets.values():
		if m.unlocked_by_default:
			ids.append(String(m.id))
	ids.sort()
	return ids


## Returns every problem with the loaded content. Empty array = content is valid.
func validate() -> PackedStringArray:
	var errors := PackedStringArray()
	errors.append_array(load_errors)
	for p: PropertyDefinition in properties.values():
		errors.append_array(p.validate())
	for m: MaterialDefinition in materials.values():
		errors.append_array(m.validate())
		for spec in m.properties:
			if spec != null and spec.property != null and not properties.has(spec.property.id):
				errors.append("material '%s': property '%s' is not registered" % [m.id, spec.property.id])
	for a: AppearanceDefinition in appearances.values():
		errors.append_array(a.validate())
	for s: SpecimenDefinition in specimens.values():
		errors.append_array(s.validate())
		if s.material != null and not materials.has(s.material.id):
			errors.append("specimen '%s': material '%s' is not registered" % [s.id, s.material.id])
		if s.appearance != null and not appearances.has(s.appearance.id):
			errors.append("specimen '%s': appearance '%s' is not registered" % [s.id, s.appearance.id])
	for t: ToolDefinition in tools.values():
		errors.append_array(t.validate())
		errors.append_array(_validate_tool_coverage(t))
		errors.append_array(_validate_clue_wording(t))
	for mk: MarketDefinition in markets.values():
		errors.append_array(mk.validate())
		for pool: Array[WeightedEntry] in [mk.free_pool, mk.auction_pool]:
			for entry in pool:
				if entry != null and entry.specimen != null and not specimens.has(entry.specimen.id):
					errors.append("market '%s': specimen '%s' is not registered" % [mk.id, entry.specimen.id])
	for pk: PerkDefinition in perks.values():
		errors.append_array(pk.validate())
	for tw: MarketTwist in twists.values():
		errors.append_array(tw.validate())
	for cu: CustomerDefinition in customers.values():
		errors.append_array(cu.validate())
	for r: RunDefinition in runs.values():
		errors.append_array(r.validate())
		if r.twist_from_stage > 0 and twists.is_empty():
			errors.append("run '%s': uses twists but none exist" % r.id)
		if r.customer_orders and customers.is_empty():
			errors.append("run '%s': uses customer orders but no customers exist" % r.id)
		for st in r.stages:
			if st != null and st.market != null and not markets.has(st.market.id):
				errors.append("run '%s': market '%s' is not registered" % [r.id, st.market.id])
	errors.append_array(_validate_appearance_groups())
	if seller_notes == null:
		errors.append("missing rules/seller_notes.tres")
	else:
		errors.append_array(seller_notes.validate())
	if not runs.is_empty() and default_run_ids().is_empty():
		errors.append("no run has unlocked_by_default = true")
	if progression_rules == null:
		errors.append("missing rules/progression_rules.tres")
	else:
		errors.append_array(progression_rules.validate())
	if reveal_lines == null:
		errors.append("missing rules/reveal_lines.tres")
	else:
		errors.append_array(reveal_lines.validate())
	if not tools.is_empty() and starting_tool_ids().is_empty():
		errors.append("no tool has starts_owned = true; a new player could not examine anything")
	if not markets.is_empty() and default_market_ids().is_empty():
		errors.append("no market has unlocked_by_default = true")
	return errors


## Every material must define every property a tool can measure, otherwise the
## tool would have nothing real to observe (GDD §5.2 rule 6: no fabricated clues).
func _validate_tool_coverage(t: ToolDefinition) -> PackedStringArray:
	var errors := PackedStringArray()
	var prop_ids: Array[StringName] = []
	for meas in t.all_measurements():
		if meas != null and meas.property != null and not prop_ids.has(meas.property.id):
			prop_ids.append(meas.property.id)
	for prop_id in prop_ids:
		if not properties.has(prop_id):
			errors.append("tool '%s': measures unregistered property '%s'" % [t.id, prop_id])
		for m: MaterialDefinition in materials.values():
			if not m.has_property(prop_id):
				errors.append("tool '%s' measures '%s' but material '%s' does not define it" % [t.id, prop_id, m.id])
	return errors


func _validate_clue_wording(t: ToolDefinition) -> PackedStringArray:
	var errors := PackedStringArray()
	for m in t.all_measurements():
		if m == null:
			continue
		for b in m.clue_bins:
			if b == null:
				continue
			var words := b.text.to_lower().replace(".", " ").replace(",", " ").split(" ", false)
			for w in FORBIDDEN_CLUE_WORDS:
				if words.has(w):
					errors.append("tool '%s' clue '%s' states a verdict ('%s')" % [t.id, b.clue_id, w])
			var lowered := b.text.to_lower()
			for mat: MaterialDefinition in materials.values():
				if not mat.display_name.is_empty() and lowered.contains(mat.display_name.to_lower()):
					errors.append("tool '%s' clue '%s' names a material ('%s')" % [t.id, b.clue_id, mat.display_name])
	return errors


## Each public appearance must be shared by at least one REAL and one FAKE
## specimen; otherwise the appearance alone would reveal the identity.
func _validate_appearance_groups() -> PackedStringArray:
	var errors := PackedStringArray()
	var seen := {}
	for s: SpecimenDefinition in specimens.values():
		if s.appearance == null or s.material == null:
			continue
		var key := s.appearance.id
		if not seen.has(key):
			seen[key] = {GameEnums.Identity.REAL: 0, GameEnums.Identity.FAKE: 0}
		seen[key][s.get_identity()] += 1
	for key: StringName in seen:
		var counts: Dictionary = seen[key]
		if counts[GameEnums.Identity.REAL] == 0 or counts[GameEnums.Identity.FAKE] == 0:
			errors.append("appearance '%s' needs at least one REAL and one FAKE specimen (would leak identity)" % key)
	return errors


func _load_folder(dir_path: String, script_type: Script, into: Dictionary) -> void:
	if not DirAccess.dir_exists_absolute(dir_path):
		load_errors.append("content folder missing: %s" % dir_path)
		return
	for file_name in ResourceLoader.list_directory(dir_path):
		if file_name.ends_with("/"):
			continue
		if not (file_name.ends_with(".tres") or file_name.ends_with(".res")):
			continue
		var path := dir_path.path_join(file_name)
		var res := ResourceLoader.load(path)
		if res == null:
			load_errors.append("could not load %s" % path)
			continue
		if res.get_script() != script_type:
			load_errors.append("%s is not a %s" % [path, script_type.get_global_name()])
			continue
		var def_id: StringName = res.get("id")
		if def_id == &"":
			load_errors.append("%s has an empty id" % path)
			continue
		if file_name.get_basename() != String(def_id):
			load_errors.append("%s: file name must match id '%s'" % [path, def_id])
		if into.has(def_id):
			load_errors.append("duplicate id '%s' in %s" % [def_id, dir_path])
			continue
		into[def_id] = res


func _load_single(path: String, script_type: Script) -> Resource:
	if not ResourceLoader.exists(path):
		return null
	var res := ResourceLoader.load(path)
	if res == null or res.get_script() != script_type:
		load_errors.append("%s is not a %s" % [path, script_type.get_global_name()])
		return null
	return res


func _target_for(definition: Resource) -> Variant:
	if definition is PropertyDefinition:
		return properties
	if definition is MaterialDefinition:
		return materials
	if definition is AppearanceDefinition:
		return appearances
	if definition is SpecimenDefinition:
		return specimens
	if definition is ToolDefinition:
		return tools
	if definition is MarketDefinition:
		return markets
	if definition is MarketTwist:
		return twists
	if definition is CustomerDefinition:
		return customers
	if definition is RunDefinition:
		return runs
	if definition is PerkDefinition:
		return perks
	return null

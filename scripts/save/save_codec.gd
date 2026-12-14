class_name SaveCodec
extends RefCounted
## Converts PlayerProfile <-> versioned JSON. Pure logic, no file access.
## Malformed or partial data never crashes: each field is validated and
## replaced by its default (with a warning) when missing or wrong.

## v2 (Phase 7): savings + tool_levels (U1, U3).
## v3 (D16): tool_stock (uses left per tool).
## v4 (Phase 12b): one mastery path per tool. Old upgrade levels are dropped and
## the research spent on them is refunded.
const CURRENT_VERSION := 4
## Research prices of the v3 upgrade trees: 4 x 1.5^(L-1), except these
## one-level unlocks that cost 12.
const LEGACY_FLAT_ATTRIBUTES: Array[String] = ["trained_eye", "jewellers_loupe"]


class DecodeResult:
	extends RefCounted
	var profile: PlayerProfile
	var warnings: PackedStringArray = PackedStringArray()
	## true when the data was readable JSON object of a supported version.
	var parsed_ok: bool = false
	## true when the save was written by a NEWER game version. Callers must not overwrite it.
	var is_newer_version: bool = false


static func encode(profile: PlayerProfile) -> Dictionary:
	return {
		"save_version": CURRENT_VERSION,
		"owned_tools": profile.owned_tools.duplicate(),
		"research_points": profile.research_points,
		"purchased_research": profile.purchased_research.duplicate(),
		"reputation": profile.reputation,
		"unlocked_markets": profile.unlocked_markets.duplicate(),
		"discovered_materials": profile.discovered_materials.duplicate(),
		"collection": profile.collection.duplicate(true),
		"settings": profile.settings.duplicate(true),
		"best_stats": profile.best_stats.duplicate(true),
		"savings": profile.savings,
		"tool_levels": profile.tool_levels.duplicate(true),
		"tool_stock": profile.tool_stock.duplicate(true),
	}


static func to_json(profile: PlayerProfile) -> String:
	return JSON.stringify(encode(profile), "\t")


static func decode_json(text: String, defaults: PlayerProfile) -> DecodeResult:
	var json := JSON.new()
	if json.parse(text) != OK:
		var failed := DecodeResult.new()
		failed.profile = defaults.clone()
		failed.warnings.append("save is not valid JSON (line %d: %s)" % [json.get_error_line(), json.get_error_message()])
		return failed
	return decode(json.data, defaults)


static func decode(data: Variant, defaults: PlayerProfile) -> DecodeResult:
	var result := DecodeResult.new()
	result.profile = defaults.clone()
	if typeof(data) != TYPE_DICTIONARY:
		result.warnings.append("save root is not an object")
		return result
	var dict: Dictionary = data
	var version := 0
	if dict.has("save_version") and _is_number(dict["save_version"]):
		version = int(dict["save_version"])
	else:
		result.warnings.append("save_version missing or invalid; treating as version 1")
		version = 1
	if version > CURRENT_VERSION:
		result.is_newer_version = true
		result.warnings.append("save version %d is newer than supported version %d" % [version, CURRENT_VERSION])
		return result
	if version < 1:
		result.warnings.append("save version %d is not supported; treating as version 1" % version)
		version = 1
	dict = _migrate(dict, version)

	var p := result.profile
	var w := result.warnings
	p.owned_tools = _read_string_array(dict, "owned_tools", defaults.owned_tools, w)
	p.research_points = _read_int(dict, "research_points", defaults.research_points, 0, w)
	p.purchased_research = _read_string_array(dict, "purchased_research", defaults.purchased_research, w)
	p.reputation = _read_int(dict, "reputation", defaults.reputation, 0, w)
	p.unlocked_markets = _read_string_array(dict, "unlocked_markets", defaults.unlocked_markets, w)
	p.discovered_materials = _read_string_array(dict, "discovered_materials", defaults.discovered_materials, w)
	p.collection = _read_count_map(dict, "collection", w)
	p.settings = _read_settings(dict, w)
	p.best_stats = _read_best_stats(dict, w)
	p.savings = _read_int(dict, "savings", defaults.savings, 0, w)
	p.tool_levels = _read_tool_levels(dict, w)
	p.tool_stock = _read_tool_stock(dict, defaults.tool_stock, w)
	result.parsed_ok = true
	return result


## Upgrades older save layouts step by step. Add a branch per new version.
static func _migrate(dict: Dictionary, from_version: int) -> Dictionary:
	var migrated := dict.duplicate(true)
	var v := from_version
	while v < CURRENT_VERSION:
		if v == 1:
			# v1 -> v2: no savings or tool upgrades existed yet.
			if not migrated.has("savings"):
				migrated["savings"] = 0
			if not migrated.has("tool_levels"):
				migrated["tool_levels"] = {}
		elif v == 2:
			# v2 -> v3 (D16): tools had no durability yet. Leaving tool_stock out
			# makes the reader hand out the starter copies of a new profile.
			pass
		elif v == 3:
			# v3 -> v4: refund every old upgrade level, then start mastery fresh.
			migrated["research_points"] = maxi(0, _legacy_int(migrated.get("research_points", 0))) + legacy_refund(migrated.get("tool_levels", {}))
			migrated["tool_levels"] = {}
		v += 1
	migrated["save_version"] = CURRENT_VERSION
	return migrated


## Research a v3 save had spent on its tool_levels ("tool/attribute" -> level).
static func legacy_refund(levels: Variant) -> int:
	if typeof(levels) != TYPE_DICTIONARY:
		return 0
	var total := 0
	for key: Variant in levels:
		var level := clampi(_legacy_int(levels[key]), 0, 10)
		var attr := str(key).get_slice("/", 1)
		for l in range(1, level + 1):
			total += 12 if LEGACY_FLAT_ATTRIBUTES.has(attr) else roundi(4.0 * pow(1.5, l - 1))
	return total


static func _legacy_int(value: Variant) -> int:
	return int(value) if _is_number(value) and not is_nan(float(value)) and not is_inf(float(value)) else 0


static func _is_number(value: Variant) -> bool:
	return typeof(value) == TYPE_INT or typeof(value) == TYPE_FLOAT


static func _read_int(dict: Dictionary, key: String, fallback: int, minimum: int, w: PackedStringArray) -> int:
	if not dict.has(key):
		w.append("'%s' missing; using default" % key)
		return fallback
	var value: Variant = dict[key]
	if not _is_number(value) or is_nan(float(value)) or is_inf(float(value)):
		w.append("'%s' is not a number; using default" % key)
		return fallback
	var number := int(value)
	if number < minimum:
		w.append("'%s' below %d; clamped" % [key, minimum])
		number = minimum
	return number


static func _read_string_array(dict: Dictionary, key: String, fallback: Array[String], w: PackedStringArray) -> Array[String]:
	var out: Array[String] = []
	if not dict.has(key):
		w.append("'%s' missing; using default" % key)
		return fallback.duplicate()
	if typeof(dict[key]) != TYPE_ARRAY:
		w.append("'%s' is not a list; using default" % key)
		return fallback.duplicate()
	for item: Variant in dict[key]:
		if typeof(item) != TYPE_STRING or String(item).is_empty():
			w.append("'%s' contains an invalid entry; skipped" % key)
			continue
		if not out.has(item):
			out.append(item)
	return out


static func _read_count_map(dict: Dictionary, key: String, w: PackedStringArray) -> Dictionary:
	var out := {}
	if not dict.has(key):
		w.append("'%s' missing; using default" % key)
		return out
	if typeof(dict[key]) != TYPE_DICTIONARY:
		w.append("'%s' is not an object; using default" % key)
		return out
	var source: Dictionary = dict[key]
	for k: Variant in source:
		var v: Variant = source[k]
		if typeof(k) != TYPE_STRING or not _is_number(v) or int(v) < 0:
			w.append("'%s' has an invalid entry; skipped" % key)
			continue
		out[k] = int(v)
	return out


## "tool/attribute" -> level 1..10. Bad entries are dropped with a warning.
## Levels for tools or attributes that no longer exist are kept (harmless) so a
## content rename can be migrated later without losing progress.
static func _read_tool_levels(dict: Dictionary, w: PackedStringArray) -> Dictionary:
	var out := {}
	if not dict.has("tool_levels"):
		w.append("'tool_levels' missing; using default")
		return out
	if typeof(dict["tool_levels"]) != TYPE_DICTIONARY:
		w.append("'tool_levels' is not an object; using default")
		return out
	var source: Dictionary = dict["tool_levels"]
	for k: Variant in source:
		var v: Variant = source[k]
		if typeof(k) != TYPE_STRING or String(k).count("/") != 1 or not _is_number(v) or int(v) < 1 or int(v) > 10:
			w.append("'tool_levels' has an invalid entry; skipped")
			continue
		out[k] = int(v)
	return out


static func _read_settings(dict: Dictionary, w: PackedStringArray) -> Dictionary:
	var out := PlayerProfile.DEFAULT_SETTINGS.duplicate()
	if not dict.has("settings") or typeof(dict["settings"]) != TYPE_DICTIONARY:
		w.append("'settings' missing or invalid; using defaults")
		return out
	var source: Dictionary = dict["settings"]
	if source.has("master_volume") and _is_number(source["master_volume"]):
		out["master_volume"] = clampf(float(source["master_volume"]), 0.0, 1.0)
	if source.has("fullscreen") and typeof(source["fullscreen"]) == TYPE_BOOL:
		out["fullscreen"] = source["fullscreen"]
	return out


static func _read_best_stats(dict: Dictionary, w: PackedStringArray) -> Dictionary:
	var out := PlayerProfile.DEFAULT_BEST_STATS.duplicate()
	if not dict.has("best_stats") or typeof(dict["best_stats"]) != TYPE_DICTIONARY:
		w.append("'best_stats' missing or invalid; using defaults")
		return out
	var source: Dictionary = dict["best_stats"]
	for key: String in out.keys():
		if source.has(key) and _is_number(source[key]) and int(source[key]) >= 0:
			out[key] = int(source[key])
	return out


## D16: missing stock (older saves) = the starter copies; bad entries dropped.
static func _read_tool_stock(dict: Dictionary, fallback: Dictionary, w: PackedStringArray) -> Dictionary:
	if not dict.has("tool_stock"):
		return fallback.duplicate()
	if typeof(dict["tool_stock"]) != TYPE_DICTIONARY:
		w.append("'tool_stock' is not an object; using default")
		return fallback.duplicate()
	var out := {}
	var raw: Dictionary = dict["tool_stock"]
	for key: Variant in raw:
		var value: Variant = raw[key]
		if typeof(key) != TYPE_STRING or not _is_number(value) or int(value) < 0:
			w.append("tool_stock entry '%s' is invalid; dropped" % str(key))
			continue
		if int(value) > 0:
			out[key] = int(value)
	return out

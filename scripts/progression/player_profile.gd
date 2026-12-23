class_name PlayerProfile
extends RefCounted
## Permanent progression that survives failed runs and restarts (GDD §19).
## Run-scoped values (cash, allowance, perks...) must NEVER live here.

const DEFAULT_SETTINGS: Dictionary = {"master_volume": 1.0, "fullscreen": false}
const DEFAULT_BEST_STATS: Dictionary = {"runs_started": 0, "runs_completed": 0, "best_stage": 0,
	"best_streak": 0, "orders_filled": 0,
	"daily_day": 0, "daily_score": 0, "daily_best": 0, "daily_streak": 0}

var owned_tools: Array[String] = []
var research_points: int = 0
var purchased_research: Array[String] = []
## Permanent career reputation, floored at 0 (D6).
var reputation: int = 0
var unlocked_markets: Array[String] = []
## Material ids the player has seen revealed (first-discovery bonus only once).
var discovered_materials: Array[String] = []
## Specimen definition id -> times correctly identified.
var collection: Dictionary = {}
var settings: Dictionary = DEFAULT_SETTINGS.duplicate()
var best_stats: Dictionary = DEFAULT_BEST_STATS.duplicate()
## Cash banked from finished runs; buys tool copies in the Workshop (D16).
var savings: int = 0
## Tool upgrade levels: "tool_id/attribute_id" -> level (U1). Missing = 0.
var tool_levels: Dictionary = {}
## D16: uses left of each tool ("tool_id" -> uses); copies stack. Missing = 0.
var tool_stock: Dictionary = {}


## starting_stock: uses of the starter copies ("tool_id" -> uses), D16.
static func create_default(starting_tools: Array[String], starting_markets: Array[String],
		starting_stock: Dictionary = {}) -> PlayerProfile:
	var profile := PlayerProfile.new()
	profile.owned_tools = starting_tools.duplicate()
	profile.unlocked_markets = starting_markets.duplicate()
	profile.tool_stock = starting_stock.duplicate()
	return profile


func uses_left(tool_id: String) -> int:
	return int(tool_stock.get(tool_id, 0))


func add_uses(tool_id: String, amount: int) -> void:
	if amount > 0:
		tool_stock[tool_id] = uses_left(tool_id) + amount


func owns_tool(tool_id: String) -> bool:
	return owned_tools.has(tool_id)


func grant_tool(tool_id: String) -> void:
	if not owned_tools.has(tool_id):
		owned_tools.append(tool_id)


static func level_key(tool_id: String, attribute_id: String) -> String:
	return "%s/%s" % [tool_id, attribute_id]


func tool_level(tool_id: String, attribute_id: String) -> int:
	return int(tool_levels.get(level_key(tool_id, attribute_id), 0))


func set_tool_level(tool_id: String, attribute_id: String, level: int) -> void:
	var key := level_key(tool_id, attribute_id)
	if level <= 0:
		tool_levels.erase(key)
	else:
		tool_levels[key] = level


## All owned levels of one tool, keyed by attribute id (for EffectiveTool).
func levels_for(tool_id: String) -> Dictionary[StringName, int]:
	var out: Dictionary[StringName, int] = {}
	var prefix := tool_id + "/"
	for key: String in tool_levels:
		if key.begins_with(prefix):
			out[StringName(key.substr(prefix.length()))] = int(tool_levels[key])
	return out


func add_savings(amount: int) -> void:
	if amount > 0:
		savings += amount


func add_research_points(amount: int) -> void:
	if amount > 0:
		research_points += amount


func change_reputation(delta: int) -> void:
	reputation = maxi(0, reputation + delta)


func clone() -> PlayerProfile:
	var copy := PlayerProfile.new()
	copy.owned_tools = owned_tools.duplicate()
	copy.research_points = research_points
	copy.purchased_research = purchased_research.duplicate()
	copy.reputation = reputation
	copy.unlocked_markets = unlocked_markets.duplicate()
	copy.discovered_materials = discovered_materials.duplicate()
	copy.collection = collection.duplicate(true)
	copy.settings = settings.duplicate(true)
	copy.best_stats = best_stats.duplicate(true)
	copy.savings = savings
	copy.tool_levels = tool_levels.duplicate(true)
	copy.tool_stock = tool_stock.duplicate(true)
	return copy

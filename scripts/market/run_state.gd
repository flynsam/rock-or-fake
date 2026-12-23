class_name RunState
extends RefCounted
## Runtime state of the current run (GDD §17.4). Never holds permanent
## progression; tool ownership and levels are copied from the profile and
## re-synced when mastery is bought mid-run (D15).
## Perks arrive in Phase 10.

var run_seed: int
var cash: int
var allowance: int
var owned_tools: Array[String] = []
## Copy of the profile's tool mastery levels ("tool/attr" -> level).
var tool_levels: Dictionary = {}
## D16: uses left per tool ("tool_id" -> uses). RunSession shares the
## profile's dictionary so wear is permanent; with track_durability false
## (isolated unit tests) tools never wear out.
var tool_stock: Dictionary = {}
var track_durability: bool = false
## Allowance bought with cash in the current market (the price rises each time).
var allowance_bought: int = 0
## Perks chosen this run (GDD §12), in order, and their combined effect.
var perk_ids: Array[StringName] = []
var perk_mods: PerkModifiers = PerkModifiers.new()
## Looks (appearance ids) classified earlier this run: Grandpa's Notebook.
var seen_looks: Array[StringName] = []
## Real sales doubled by Lucky Pebble this run.
var lucky_doubles: int = 0
## Right calls in a row, carried across the run's markets.
var streak: int = 0
var best_streak: int = 0
## Double Down chips in hand.
var chips: int = 0
## One entry per call, in order, for the end screen and the shareable result.
var call_log: Array[CallMark] = []
## Ledger of the CURRENT stage (stage profit = this ledger). Earlier stages are archived.
var ledger := Ledger.new()
var stage_ledgers: Array[Ledger] = []
var starting_cash: int
var specimens_acquired: int = 0
var free_samples_taken: int = 0
## Specimen ids bought at auction (for auction profitability).
var auction_specimen_ids: Array[String] = []
var tests_performed: int = 0
var correct_classifications: int = 0
var false_certifications: int = 0
var false_rejections: int = 0
## Changes this run made to permanent values (for the summary).
var reputation_delta: int = 0
var research_earned: int = 0
var discovered_materials: Array[String] = []
## Damage bookkeeping, counted when a specimen is classified (so the hidden
## value is only used after the reveal).
var specimens_damaged: int = 0
var specimens_destroyed: int = 0
## Sale value lost to damage on REAL specimens (rolled value x condition lost).
var damage_value_lost: int = 0


func _init(seed_value: int, start_cash: int, starting_allowance: int, tools: Array[String]) -> void:
	run_seed = seed_value
	cash = start_cash
	starting_cash = start_cash
	allowance = starting_allowance
	owned_tools = tools.duplicate()


func levels_for(tool_id: StringName) -> Dictionary[StringName, int]:
	var out: Dictionary[StringName, int] = {}
	var prefix := String(tool_id) + "/"
	for key: String in tool_levels:
		if key.begins_with(prefix):
			out[StringName(key.substr(prefix.length()))] = int(tool_levels[key])
	return out


## Every ledger of the run, oldest first (archived stages + current).
func all_ledgers() -> Array[Ledger]:
	var out: Array[Ledger] = []
	out.append_array(stage_ledgers)
	out.append(ledger)
	return out


func uses_left(tool_id: StringName) -> int:
	return int(tool_stock.get(String(tool_id), 0))


func wear(tool_id: StringName, amount: int) -> void:
	if not track_durability or amount <= 0:
		return
	tool_stock[String(tool_id)] = maxi(0, uses_left(tool_id) - amount)


func owns_tool(tool_id: StringName) -> bool:
	return owned_tools.has(String(tool_id))


func spend_allowance(amount: int) -> ActionResult:
	if amount < 0:
		return ActionResult.failure(&"invalid_amount", "allowance cost must be >= 0")
	if allowance < amount:
		return ActionResult.failure(&"insufficient_allowance", "need %d allowance, have %d" % [amount, allowance])
	allowance -= amount
	return ActionResult.success()

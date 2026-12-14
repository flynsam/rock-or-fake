class_name MarketSummary
extends RefCounted
## End-of-market report (GDD §9.5 "auditable"). Player-safe: only revealed
## information.

enum Result { SUCCESS, FAILED }

var market_name: String
## 1-based stage number in the run and the number of stages.
var stage_number: int = 1
var stage_count: int = 1
## True when this stage ended the run (failure, or the last stage cleared).
var ends_run: bool = false
var result: Result
var reason: String
var profit: int
var target: int
var cash_end: int
var sales: int
var scrap: int
var bonuses: int
## D16: tool copies and extra allowance bought in this market.
var tool_purchases: int
var allowance_purchases: int
var acquisition_costs: int
var penalties: int
var specimens_classified: int
var correct: int
var false_certifications: int
var false_rejections: int
var tests_performed: int
var specimens_damaged: int
var specimens_destroyed: int
## Sale value lost to damage on real specimens.
var damage_value_lost: int
var research_earned: int
var reputation_delta: int
var discovered_materials: PackedStringArray = PackedStringArray()
## Human-readable ledger lines, in order.
var ledger_lines: PackedStringArray = PackedStringArray()


func succeeded() -> bool:
	return result == Result.SUCCESS

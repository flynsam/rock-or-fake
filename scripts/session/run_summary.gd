class_name RunSummary
extends RefCounted
## End-of-run report across all stages. Player-safe (revealed info only).

var run_name: String
var completed: bool
var reason: String
var stages_total: int
var stages_cleared: int
var total_profit: int
var cash_start: int
var cash_end: int
## U3 / P7-1: positive run profit banked as Savings, and the total afterwards.
var savings_banked: int
var savings_total: int
var research_earned: int
var reputation_delta: int
var specimens_acquired: int
var free_samples: int
var auctions_bought: int
## Net result of auction specimens: sales + scrap - prices - their tests - penalties.
var auction_net: int
var tests_performed: int
var correct: int
var false_certifications: int
var false_rejections: int
var specimens_damaged: int
var specimens_destroyed: int
var damage_value_lost: int
var stage_summaries: Array[MarketSummary] = []
## Names of the perks chosen this run, in order (GDD §12).
var perks: PackedStringArray = PackedStringArray()
## Real sales doubled by Lucky Pebble.
var lucky_doubles: int = 0
var best_streak: int = 0
var call_log: Array[CallMark] = []

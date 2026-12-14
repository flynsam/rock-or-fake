class_name SimStats
extends RefCounted
## Aggregated results of many simulated runs (GDD §22 metrics).

var runs: int = 0
var stage_reached: PackedInt32Array = PackedInt32Array()
var stage_cleared: PackedInt32Array = PackedInt32Array()
var runs_completed: int = 0
var total_profit: int = 0
var profits: PackedInt32Array = PackedInt32Array()
var cash_end_total: int = 0
var specimens: int = 0
var tests: int = 0
var correct: int = 0
var false_cert: int = 0
var false_rej: int = 0
var damaged: int = 0
var destroyed: int = 0
var damage_value_lost: int = 0
var auctions: int = 0
var auction_net: int = 0
var research_earned: int = 0


func add(r: RunSummary) -> void:
	if stage_reached.is_empty():
		stage_reached.resize(r.stages_total)
		stage_cleared.resize(r.stages_total)
		stage_reached.fill(0)
		stage_cleared.fill(0)
	runs += 1
	for i in r.stage_summaries.size():
		stage_reached[i] += 1
		if r.stage_summaries[i].succeeded():
			stage_cleared[i] += 1
	if r.completed:
		runs_completed += 1
	total_profit += r.total_profit
	profits.append(r.total_profit)
	cash_end_total += r.cash_end
	specimens += r.specimens_acquired
	tests += r.tests_performed
	correct += r.correct
	false_cert += r.false_certifications
	false_rej += r.false_rejections
	damaged += r.specimens_damaged
	destroyed += r.specimens_destroyed
	damage_value_lost += r.damage_value_lost
	auctions += r.auctions_bought
	auction_net += r.auction_net
	research_earned += r.research_earned


func pct(n: int, d: int) -> String:
	return "%d%%" % roundi(100.0 * n / maxi(d, 1))


func median_profit() -> int:
	if profits.is_empty():
		return 0
	var sorted := profits.duplicate()
	sorted.sort()
	return sorted[sorted.size() / 2]


func classified() -> int:
	return correct + false_cert + false_rej


func stage_clear_rate(i: int) -> float:
	return float(stage_cleared[i]) / maxi(runs, 1) if i < stage_cleared.size() else 0.0


## One markdown table row: bot | stage clears (of all runs) | full run | median profit | ...
func row(label: String) -> String:
	var stages := PackedStringArray()
	for i in stage_cleared.size():
		stages.append(pct(stage_cleared[i], runs))
	return "| %s | %s | %s | $%d | %.1f | %s | %s | %s | %.2f | $%d | %d | $%d | %d |" % [
		label, " / ".join(stages), pct(runs_completed, runs), median_profit(),
		float(specimens) / maxi(runs, 1), pct(correct, classified()), pct(false_cert, classified()),
		pct(false_rej, classified()), float(tests) / maxi(specimens, 1),
		damage_value_lost / maxi(runs, 1), auctions / maxi(runs, 1),
		(auction_net / maxi(auctions, 1)), research_earned / maxi(runs, 1)]


static func header() -> String:
	return "| Bot | Stage 1 / 2 / 3 cleared | Full run | Median run profit | Specimens/run | Correct | Fake certified | Real rejected | Tests/specimen | Value lost to damage/run | Auctions/run | Net per auction | Research/run |\n|---|---|---|---|---|---|---|---|---|---|---|---|---|"

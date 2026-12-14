class_name SimRunner
extends RefCounted
## Headless simulation (GDD §22): plays many seeded runs with bots through the
## real RunSession. Never touches the player's save: every run uses a scratch
## profile.

var content: ContentRegistry
var plan: RunDefinition


func _init(registry: ContentRegistry, run_plan: RunDefinition) -> void:
	content = registry
	plan = run_plan


func fresh_profile() -> PlayerProfile:
	return content.new_profile()


## Plays one full run (all stages) and returns its summary.
func play_run(bot: SimBot, profile: PlayerProfile, seed_value: int) -> RunSummary:
	var s := RunSession.new(content, profile, plan, seed_value)
	while not s.is_run_over():
		bot.play_stage(s)
		if not s.is_over():
			s.close_market()
		if s.is_run_over():
			break
		bot.choose_perk(s)
		if not s.start_next_stage().ok:
			break
	return s.run_summary


## Independent runs, each from a fresh profile (no upgrades).
func batch(bot: SimBot, runs: int, seed_base: int = 1000) -> SimStats:
	var stats := SimStats.new()
	for i in runs:
		stats.add(play_run(bot, fresh_profile(), seed_base + i))
	return stats


## Pacing: `players` independent careers of `runs_each` runs in a row; research
## is spent on tool mastery and unlocks between runs (D15) with `policy`
## ("spread" = cheapest purchase anywhere, "focus:<tool>" = that tool first,
## "none" = never spend). Returns one SimStats per run index.
func campaign(bot: SimBot, players: int, runs_each: int, policy: String, seed_base: int = 50000) -> Array[SimStats]:
	var per_run: Array[SimStats] = []
	for k in runs_each:
		per_run.append(SimStats.new())
	var shop := WorkshopService.new(content.tools)
	for pl in players:
		var profile := fresh_profile()
		for k in runs_each:
			per_run[k].add(play_run(bot, profile, seed_base + pl * 100 + k))
			spend(shop, profile, policy)
	return per_run


static func spend(shop: WorkshopService, profile: PlayerProfile, policy: String) -> void:
	if policy == "none":
		return
	var focus := policy.trim_prefix("focus:") if policy.begins_with("focus:") else ""
	while true:
		var unlock_tool := &""
		var best_tool := &""
		var best_attr := &""
		var best_cost := 1 << 30
		for tool_id: StringName in shop._tools:
			for v in shop.attribute_views(profile, tool_id):
				if not v.can_buy:
					continue
				var cost := v.next_cost
				if focus != "" and String(tool_id) != focus:
					cost += 100000 # other tools only once the focus tool is maxed/unaffordable
				if cost < best_cost:
					best_cost = cost
					best_tool = tool_id
					best_attr = v.attribute_id
		for tool_id in shop.locked_tool_ids(profile):
			if not shop.can_unlock(profile, tool_id).ok:
				continue
			var cost := shop._tools[tool_id].research_cost
			if focus != "" and String(tool_id) != focus:
				cost += 100000
			if cost < best_cost:
				best_cost = cost
				unlock_tool = tool_id
		if unlock_tool != &"":
			shop.unlock(profile, unlock_tool)
			continue
		if best_tool == &"":
			return
		shop.buy(profile, best_tool, best_attr)

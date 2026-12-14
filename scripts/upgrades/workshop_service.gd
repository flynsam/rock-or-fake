class_name WorkshopService
extends RefCounted
## Tool mastery (D15): buys tool attribute levels and unlocks new tools with
## research points. Usable at any time, also during a run; RunSession wraps it
## so an open run picks the change up at once. Pure logic on a PlayerProfile;
## the caller saves the profile afterwards.

var _tools: Dictionary[StringName, ToolDefinition]


func _init(tools: Dictionary[StringName, ToolDefinition]) -> void:
	_tools = tools


func can_buy(profile: PlayerProfile, tool_id: StringName, attribute_id: StringName) -> ActionResult:
	var tool: ToolDefinition = _tools.get(tool_id)
	if tool == null:
		return ActionResult.failure(&"unknown_tool", "no tool '%s'" % tool_id)
	if not profile.owns_tool(String(tool_id)):
		return ActionResult.failure(&"tool_not_owned", "you don't own the %s yet" % tool.display_name)
	var attr := tool.get_attribute(attribute_id)
	if attr == null:
		return ActionResult.failure(&"unknown_attribute", "%s has no '%s' upgrade" % [tool.display_name, attribute_id])
	var level := profile.tool_level(String(tool_id), String(attribute_id))
	if level >= attr.max_level:
		return ActionResult.failure(&"maxed", "already at max level")
	var cost := attr.cost_for_level(level + 1)
	if profile.research_points < cost:
		return ActionResult.failure(&"insufficient_research", "need %d research, have %d" % [cost, profile.research_points])
	return ActionResult.success({"cost": cost, "level": level + 1, "attribute": attr})


func buy(profile: PlayerProfile, tool_id: StringName, attribute_id: StringName) -> ActionResult:
	var check := can_buy(profile, tool_id, attribute_id)
	if not check.ok:
		return check
	var cost: int = check.data["cost"]
	profile.research_points -= cost
	profile.set_tool_level(String(tool_id), String(attribute_id), check.data["level"])
	return check


## D16: between runs, Savings buy tool copies (uses join the stock for good).
func can_buy_copy_with_savings(profile: PlayerProfile, tool_id: StringName) -> ActionResult:
	var tool: ToolDefinition = _tools.get(tool_id)
	if tool == null:
		return ActionResult.failure(&"unknown_tool", "no tool '%s'" % tool_id)
	if not profile.owns_tool(String(tool_id)):
		return ActionResult.failure(&"tool_not_owned", "unlock the %s with research first" % tool.display_name)
	if profile.savings < tool.copy_price:
		return ActionResult.failure(&"insufficient_savings", "need $%d Savings, have $%d" % [tool.copy_price, profile.savings])
	var uses := EffectiveTool.build(tool, profile.levels_for(String(tool_id))).uses_per_copy
	return ActionResult.success({"price": tool.copy_price, "uses": uses})


func buy_copy_with_savings(profile: PlayerProfile, tool_id: StringName) -> ActionResult:
	var check := can_buy_copy_with_savings(profile, tool_id)
	if not check.ok:
		return check
	profile.savings -= int(check.data["price"])
	profile.add_uses(String(tool_id), int(check.data["uses"]))
	return check


## Tools that exist but are not owned yet, cheapest first.
func locked_tool_ids(profile: PlayerProfile) -> Array[StringName]:
	var out: Array[StringName] = []
	for id: StringName in _tools:
		if not profile.owns_tool(String(id)):
			out.append(id)
	out.sort_custom(func(a: StringName, b: StringName) -> bool:
		return _tools[a].research_cost < _tools[b].research_cost or (_tools[a].research_cost == _tools[b].research_cost and a < b))
	return out


func can_unlock(profile: PlayerProfile, tool_id: StringName) -> ActionResult:
	var tool: ToolDefinition = _tools.get(tool_id)
	if tool == null:
		return ActionResult.failure(&"unknown_tool", "no tool '%s'" % tool_id)
	if profile.owns_tool(String(tool_id)):
		return ActionResult.failure(&"already_owned", "you already own the %s" % tool.display_name)
	if profile.reputation < tool.required_reputation:
		return ActionResult.failure(&"reputation_too_low", "needs reputation %d" % tool.required_reputation)
	if profile.research_points < tool.research_cost:
		return ActionResult.failure(&"insufficient_research", "need %d research, have %d" % [tool.research_cost, profile.research_points])
	return ActionResult.success({"cost": tool.research_cost, "tool": tool})


func unlock(profile: PlayerProfile, tool_id: StringName) -> ActionResult:
	var check := can_unlock(profile, tool_id)
	if not check.ok:
		return check
	profile.research_points -= int(check.data["cost"])
	profile.grant_tool(String(tool_id))
	return check


func attribute_views(profile: PlayerProfile, tool_id: StringName) -> Array[AttributeView]:
	var out: Array[AttributeView] = []
	var tool: ToolDefinition = _tools.get(tool_id)
	if tool == null:
		return out
	for attr in tool.upgrades:
		var v := AttributeView.new()
		v.tool_id = tool_id
		v.attribute_id = attr.id
		v.display_name = attr.display_name
		v.description = attr.description
		v.level = profile.tool_level(String(tool_id), String(attr.id))
		v.max_level = attr.max_level
		v.next_cost = attr.cost_for_level(v.level + 1)
		var check := can_buy(profile, tool_id, attr.id)
		v.can_buy = check.ok
		v.blocked_reason = "" if check.ok else check.message
		v.current_effect = describe(attr, v.level)
		v.next_effect = describe(attr, v.level + 1) if v.level < attr.max_level else ""
		for eff in attr.effects:
			if eff.is_milestone():
				v.milestones.append("%sL%d: %s" % ["✓ " if v.level >= eff.from_level else "", eff.from_level, eff.milestone_text])
		out.append(v)
	return out


## Plain-language summary of an attribute's numeric effects at a level.
static func describe(attr: ToolAttribute, level: int) -> String:
	if level <= 0:
		return "Not upgraded"
	var parts := PackedStringArray()
	for eff in attr.effects:
		if not eff.is_active(level):
			continue
		var pct := roundi(eff.value_at(level) * 100.0)
		var what := ""
		match eff.kind:
			UpgradeEffect.Kind.ALLOWANCE_SAVER:
				what = "%d%% chance a test uses no allowance" % pct
			UpgradeEffect.Kind.NO_WEAR_CHANCE:
				what = "%d%% chance a use doesn't wear the tool" % pct
			UpgradeEffect.Kind.EXTRA_USES:
				what = "+%d%% uses per copy" % pct
			UpgradeEffect.Kind.NOISE_REDUCTION:
				what = "%s readings %d%% steadier" % [eff.property.display_name if eff.property != null else "all", pct]
			UpgradeEffect.Kind.DAMAGE_CHANCE_REDUCTION:
				what = "%d%% less likely to damage" % pct
			UpgradeEffect.Kind.DAMAGE_SEVERITY_REDUCTION:
				what = "damage %d%% lighter" % pct
			UpgradeEffect.Kind.PEEK_CHANCE:
				what = "%d%% chance to see inside without damage" % pct
			UpgradeEffect.Kind.FINER_READOUT:
				if not _has_finer_readout_after(attr, eff, level):
					what = eff.milestone_text
			UpgradeEffect.Kind.NEW_READING:
				what = eff.milestone_text
		if not what.is_empty():
			parts.append(what)
	return ", ".join(parts) if not parts.is_empty() else "No effect yet"


## true when a later, active readout for the same property replaces this one.
static func _has_finer_readout_after(attr: ToolAttribute, eff: UpgradeEffect, level: int) -> bool:
	for other in attr.effects:
		if other != eff and other.kind == UpgradeEffect.Kind.FINER_READOUT and other.property == eff.property \
				and other.is_active(level) and other.from_level > eff.from_level:
			return true
	return false

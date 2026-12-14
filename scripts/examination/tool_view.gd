class_name ToolView
extends RefCounted
## Player-safe description of a tool for the tool panel (GDD §16.2).

var tool_id: StringName
var display_name: String
var description: String
var generation: int
## D16: uses left, and what one more copy costs and adds.
var uses_left: int
var copy_price: int
var uses_per_copy: int
## Durability one use costs (0 with Demolition Discount on destructive tools).
var wear_per_use: int = 1
var allowance_cost: int
var risks_damage: bool
## The tool's listed damage chance (0..1). The real chance also depends on how
## fragile the hidden material is, which the player can't see.
var damage_chance: float
## Upgrade effects (0..1) and total upgrade levels bought for this tool.
var allowance_saver_chance: float
var no_wear_chance: float
var peek_chance: float
var upgrade_level: int
## Display names of the properties this tool can reveal.
var examines: PackedStringArray = PackedStringArray()
var owned: bool
## Whether it can be used on the current specimen right now, and why not.
var usable_now: bool
var blocked_reason: String


static func build(tool: EffectiveTool, owned_value: bool, check: ActionResult, uses: int = 0) -> ToolView:
	var v := ToolView.new()
	v.tool_id = tool.id
	v.display_name = tool.display_name
	v.description = tool.definition.description
	v.generation = tool.definition.generation
	v.uses_left = uses
	v.copy_price = tool.copy_price
	v.uses_per_copy = tool.uses_per_copy
	v.wear_per_use = tool.wear_per_use
	v.allowance_cost = tool.allowance_cost
	v.risks_damage = tool.is_destructive()
	v.damage_chance = tool.damage.probability
	v.allowance_saver_chance = tool.allowance_saver_chance
	v.no_wear_chance = tool.no_wear_chance
	v.peek_chance = tool.peek_chance
	v.upgrade_level = tool.total_levels()
	for m in tool.measurements:
		if m.property != null and not v.examines.has(m.property.display_name):
			v.examines.append(m.property.display_name)
	v.owned = owned_value
	v.usable_now = check.ok
	v.blocked_reason = "" if check.ok else check.message
	return v

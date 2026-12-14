class_name AttributeView
extends RefCounted
## Player-facing state of one tool attribute in the Workshop.

var tool_id: StringName
var attribute_id: StringName
var display_name: String
var description: String
var level: int
var max_level: int
## Price of the next level (0 when maxed).
var next_cost: int
var can_buy: bool
var blocked_reason: String
## What the current and the next level do, e.g. "Hardness noise -30%".
var current_effect: String
var next_effect: String
## Milestones of this attribute: "L5: Hardness readout: 5 clues" (with reached flag).
var milestones: PackedStringArray = PackedStringArray()


func is_maxed() -> bool:
	return level >= max_level

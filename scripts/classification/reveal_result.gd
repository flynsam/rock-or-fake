class_name RevealResult
extends RefCounted
## Everything the player learns AFTER classifying (GDD §10, §26). This is the
## only object that carries identity to the UI, and it only exists once the
## decision is final.

var specimen_id: String
var display_name: String
var material_name: String
var identity: GameEnums.Identity
var decision: GameEnums.Classification
var outcome: GameEnums.Outcome
var condition: float
## For a real specimen: how much of its value the damage took (0 if undamaged
## or fake).
var value_lost_to_damage: int
## Net cash change from this classification (negative for a penalty).
var cash_delta: int
var reputation_delta: int
var research_delta: int
## Lucky Pebble doubled this sale.
var lucky: bool = false
var appearance_id: StringName
var visual_variant: String
## A Double Down chip was riding on this call.
var doubled: bool = false
## Right calls in a row after this one, and whether it earned a chip.
var streak: int = 0
var chip_earned: bool = false
## Customer order filled by this sale (0 = none); not part of cash_delta.
## Reward for exposing a fake with at least one test, on top of cash_delta.
var proof_reward: int = 0
var order_bonus: int = 0
var order_thanks: String = ""
var first_discovery: bool
var flavor: String
var description: String


func is_correct() -> bool:
	return outcome == GameEnums.Outcome.CORRECT_ROCK or outcome == GameEnums.Outcome.CORRECT_FAKE

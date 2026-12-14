class_name DamageEvent
extends RefCounted
## Result of one damage roll (GDD §17.3 DamageSystem "damage events for UI
## feedback"). Player-safe: condition is visible information; identity and
## material are not included.

## true when a destructive tool actually rolled for damage (hit or miss).
var rolled: bool = false
var damaged: bool = false
var condition_before: float = 1.0
var condition_after: float = 1.0
var destroyed: bool = false


func condition_lost() -> float:
	return condition_before - condition_after

class_name CallMark
extends RefCounted
## One finished call in a run: what happened, and whether a chip was on it.

var outcome: GameEnums.Outcome
var doubled: bool = false


static func create(result: GameEnums.Outcome, was_doubled: bool) -> CallMark:
	var m := CallMark.new()
	m.outcome = result
	m.doubled = was_doubled
	return m

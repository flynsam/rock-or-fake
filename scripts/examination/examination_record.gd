class_name ExaminationRecord
extends RefCounted
## One test performed on a specimen, in order (GDD §4.3 examination_history).

var sequence: int
var tool_id: StringName
var tool_name: String
## Durability this use took from the tool (D16).
var wear: int
var allowance_cost: int
var damaged: bool = false
## Specimen condition after the test; used to decide whether a repeat could
## show anything new (D9).
var condition_after: float
var observations: Array[Observation] = []


func clues() -> Array[Clue]:
	var out: Array[Clue] = []
	for o in observations:
		if o.is_hidden:
			continue
		var c := Clue.new()
		c.clue_id = o.clue_id
		c.text = o.clue_text
		c.tool_name = tool_name
		c.sequence = sequence
		out.append(c)
	return out

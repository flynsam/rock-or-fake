class_name RunDefinition
extends Resource
## A run: an ordered list of market stages (GDD §2.1, D5). Cash carries from
## stage to stage (D3); allowance and free samples reset per stage.

@export var id: StringName
@export var display_name: String
@export var unlocked_by_default: bool = false
@export var stages: Array[StageDefinition] = []
## false: each stage's target is that stage's own profit (D4/D5 as built).
## true: targets are run-profit milestones; a stage must bring the run's total
## profit up to its target (what earlier stages over-delivered counts).
@export var cumulative_targets: bool = false
@export_group("Surprises")
## First stage (1-based) that gets a random market twist; 0 = never.
@export var twist_from_stage: int = 0
## Every stage has one customer looking for something specific.
@export var customer_orders: bool = false
## First stage (1-based) where a hot streak earns Double Down chips; 0 = never.
@export var chips_from_stage: int = 0


## A one-stage run of a market (tests, sandbox).
static func single(market: MarketDefinition) -> RunDefinition:
	var run := RunDefinition.new()
	run.id = StringName("single_%s" % market.id)
	run.display_name = market.display_name
	var stage := StageDefinition.new()
	stage.market = market
	run.stages.append(stage)
	return run


func validate() -> PackedStringArray:
	var errors := PackedStringArray()
	var label := "run '%s'" % id
	if id == &"" or display_name.is_empty():
		errors.append("%s: id and display_name are required" % label)
	if stages.is_empty():
		errors.append("%s: no stages" % label)
	for i in stages.size():
		var s := stages[i]
		if s == null or s.market == null:
			errors.append("%s: stage %d has no market" % [label, i + 1])
		elif s.target() <= 0:
			errors.append("%s: stage %d has no profit target" % [label, i + 1])
	return errors

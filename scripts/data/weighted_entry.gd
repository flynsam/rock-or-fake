class_name WeightedEntry
extends Resource
## A specimen in a market pool. Effective weight = specimen.generation_weight * weight.

@export var specimen: SpecimenDefinition
@export var weight: float = 1.0


func effective_weight() -> float:
	if specimen == null:
		return 0.0
	return specimen.generation_weight * weight

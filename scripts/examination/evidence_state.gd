class_name EvidenceState
extends RefCounted
## Everything the hidden probability engine knows about one specimen:
## its prior over candidate materials and all observations so far.

## P(material) before any evidence, from the market pool it came from.
var prior: Dictionary[StringName, float] = {}
var observations: Array[Observation] = []
## Every damage roll of a destructive tool (hit or miss). The chance of a
## hit (fragility) and how much condition a hit removes (severity
## multiplier) depend on the material, and damage-gated readings only appear
## after a hit, so these outcomes are evidence the posterior must account
## for. Each roll is an independent draw, so all of them count.
var damage_rolls: Array[DamageRoll] = []


## What the player saw of one damage roll. `profile` is the tool's effective
## damage profile at the time (upgrades and perks applied).
class DamageRoll:
	var profile: DamageProfile
	var hit: bool
	var condition_before: float
	var condition_after: float

	func lost() -> float:
		return condition_before - condition_after


func _init(prior_value: Dictionary[StringName, float]) -> void:
	prior = prior_value.duplicate()


func add(observation: Observation) -> void:
	observations.append(observation)


func add_damage_roll(profile: DamageProfile, event: DamageEvent) -> void:
	var r := DamageRoll.new()
	r.profile = profile
	r.hit = event.damaged
	r.condition_before = event.condition_before
	r.condition_after = event.condition_after
	damage_rolls.append(r)


## Correlated-evidence rule (GDD §5.4, D9): per evidence group, only the most
## informative observation counts (ties: the earliest). Repeating a property
## with an equal or weaker tool adds nothing; a stronger tool replaces it.
func selected_observations() -> Array[Observation]:
	var best: Dictionary[StringName, Observation] = {}
	for o in observations:
		var current: Observation = best.get(o.evidence_group)
		if current == null or o.information > current.information + 1e-9:
			best[o.evidence_group] = o
	var out: Array[Observation] = []
	for o in observations:
		if best.get(o.evidence_group) == o:
			out.append(o)
	return out


func is_counted(observation: Observation) -> bool:
	return selected_observations().has(observation)

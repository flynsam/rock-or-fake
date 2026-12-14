class_name SpecimenInstance
extends RefCounted
## Runtime state of one generated specimen.
##
## INFORMATION INTEGRITY (GDD §26): identity, material, definition, rolled
## properties and rolled value are HIDDEN. They are reachable only through
## methods prefixed with `hidden_`. UI code must use SpecimenView instead;
## any `hidden_` call outside domain systems / reveal is a bug and easy to grep.

const STATE := GameEnums.SpecimenState

## Allowed lifecycle transitions (DESIGN_DECISIONS.md, state machine).
const ALLOWED_TRANSITIONS: Dictionary = {
	GameEnums.SpecimenState.GENERATED: [GameEnums.SpecimenState.LISTED, GameEnums.SpecimenState.AVAILABLE],
	GameEnums.SpecimenState.LISTED: [GameEnums.SpecimenState.AVAILABLE],
	GameEnums.SpecimenState.AVAILABLE: [GameEnums.SpecimenState.EXAMINING, GameEnums.SpecimenState.CLASSIFIED],
	GameEnums.SpecimenState.EXAMINING: [GameEnums.SpecimenState.AVAILABLE],
	GameEnums.SpecimenState.CLASSIFIED: [GameEnums.SpecimenState.SOLD],
	GameEnums.SpecimenState.SOLD: [],
}

## Tests performed on this specimen, in order (ExaminationRecord). Written
## only by ExaminationService. Records hold raw observations: UI must read
## clues through SpecimenView, not this array.
var examination_history: Array[ExaminationRecord] = []

var _id: String
var _definition: SpecimenDefinition
var _rolled_properties: Dictionary
var _rolled_value: int
var _appearance_variant: String
var _condition: float = 1.0
var _state: GameEnums.SpecimenState = GameEnums.SpecimenState.GENERATED
var _classification: GameEnums.Classification = GameEnums.Classification.UNDECIDED
var _acquired_from: GameEnums.AcquisitionSource = GameEnums.AcquisitionSource.NONE
var _acquisition_cost: int = 0
var _evidence: EvidenceState


func _init(specimen_id_value: String, definition: SpecimenDefinition, rolled_properties: Dictionary,
		rolled_value: int, appearance_variant: String) -> void:
	_id = specimen_id_value
	_definition = definition
	_rolled_properties = rolled_properties.duplicate(true)
	_rolled_value = rolled_value
	_appearance_variant = appearance_variant


# --- Public (safe to show) ---------------------------------------------------

func specimen_id() -> String:
	return _id


func appearance() -> AppearanceDefinition:
	return _definition.appearance


func appearance_variant() -> String:
	return _appearance_variant


func condition() -> float:
	return _condition


func damage_level() -> float:
	return 1.0 - _condition


func is_destroyed() -> bool:
	return _condition <= 0.0


func state() -> GameEnums.SpecimenState:
	return _state


func classification() -> GameEnums.Classification:
	return _classification


func acquired_from() -> GameEnums.AcquisitionSource:
	return _acquired_from


func acquisition_cost() -> int:
	return _acquisition_cost


func is_finalized() -> bool:
	return _state == GameEnums.SpecimenState.CLASSIFIED or _state == GameEnums.SpecimenState.SOLD


## Destroyed specimens can still be classified but not examined (D12).
func can_examine() -> bool:
	return _state == GameEnums.SpecimenState.AVAILABLE and not is_destroyed()


func can_classify() -> bool:
	return _state == GameEnums.SpecimenState.AVAILABLE


# --- Hidden (domain systems and post-classification reveal only) ------------

func hidden_identity() -> GameEnums.Identity:
	return _definition.get_identity()


func hidden_material() -> MaterialDefinition:
	return _definition.material


func hidden_definition() -> SpecimenDefinition:
	return _definition


func hidden_property(property_id: StringName) -> Variant:
	return _rolled_properties.get(property_id)


func hidden_property_ids() -> Array:
	return _rolled_properties.keys()


func hidden_rolled_value() -> int:
	return _rolled_value


## Internal evidence/probability state (null until generated for a market).
func hidden_evidence() -> EvidenceState:
	return _evidence


## Sets the prior over candidate materials. Called once, by the generator.
func attach_evidence(prior: Dictionary[StringName, float]) -> void:
	assert(_evidence == null, "evidence context is set once")
	_evidence = EvidenceState.new(prior)


# --- Mutations (validated) ---------------------------------------------------

func can_transition_to(target: GameEnums.SpecimenState) -> bool:
	var allowed: Array = ALLOWED_TRANSITIONS.get(_state, [])
	return allowed.has(target)


func transition_to(target: GameEnums.SpecimenState) -> ActionResult:
	if not can_transition_to(target):
		return ActionResult.failure(&"invalid_transition", "%s -> %s is not allowed" % [
			GameEnums.state_name(_state), GameEnums.state_name(target)])
	_state = target
	return ActionResult.success({"state": target})


## Records how the specimen was obtained. Only allowed before it reaches the table.
func set_acquisition(source: GameEnums.AcquisitionSource, cost: int) -> ActionResult:
	if _state != GameEnums.SpecimenState.GENERATED and _state != GameEnums.SpecimenState.LISTED:
		return ActionResult.failure(&"already_acquired", "acquisition can only be set before the specimen is available")
	if cost < 0:
		return ActionResult.failure(&"invalid_cost", "acquisition cost must be >= 0")
	_acquired_from = source
	_acquisition_cost = cost
	return ActionResult.success()


## Lowers condition, clamped to [0, 1]. Returns the condition actually lost.
## Identity is untouched by design (GDD §6.4, §7).
func reduce_condition(amount: float) -> float:
	if amount <= 0.0 or is_finalized():
		return 0.0
	var before := _condition
	_condition = clampf(_condition - amount, 0.0, 1.0)
	return before - _condition


## Stores the player's ROCK/FAKE decision and moves to CLASSIFIED.
## Settlement (money, reveal) is done by the economy system in Phase 4.
func record_classification(decision: GameEnums.Classification) -> ActionResult:
	if decision == GameEnums.Classification.UNDECIDED:
		return ActionResult.failure(&"undecided", "a classification must be ROCK or FAKE")
	if not can_classify():
		return ActionResult.failure(&"cannot_classify", "specimen is %s" % GameEnums.state_name(_state))
	var result := transition_to(GameEnums.SpecimenState.CLASSIFIED)
	if result.ok:
		_classification = decision
	return result

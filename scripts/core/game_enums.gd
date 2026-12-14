class_name GameEnums
extends RefCounted
## Shared enums for every system.
## Save files store enum values by NAME, never by integer, so reordering is safe.

enum Identity { REAL, FAKE }
enum Rarity { COMMON, UNCOMMON, RARE, LEGENDARY }
## Lifecycle. "Destroyed" is NOT a state: it is derived from condition == 0 (see DESIGN_DECISIONS.md).
enum SpecimenState { GENERATED, LISTED, AVAILABLE, EXAMINING, CLASSIFIED, SOLD }
enum Classification { UNDECIDED, ROCK, FAKE }
enum AcquisitionSource { NONE, FREE_SAMPLE, AUCTION }
enum PropertyKind { NUMBER, BOOL, CATEGORY }
## EXAM_COST is legacy (tests cost cash before D16); append new types only.
enum LedgerType { SALE, SCRAP, BONUS, EXAM_COST, ACQUISITION, PENALTY, TOOL_PURCHASE, ALLOWANCE_PURCHASE }
enum Outcome { CORRECT_ROCK, CORRECT_FAKE, FALSE_CERTIFY, FALSE_REJECT }


static func identity_name(value: Identity) -> String:
	return Identity.keys()[value]


static func rarity_name(value: Rarity) -> String:
	return Rarity.keys()[value]


static func state_name(value: SpecimenState) -> String:
	return SpecimenState.keys()[value]


static func classification_name(value: Classification) -> String:
	return Classification.keys()[value]


static func source_name(value: AcquisitionSource) -> String:
	return AcquisitionSource.keys()[value]


static func kind_name(value: PropertyKind) -> String:
	return PropertyKind.keys()[value]


static func outcome_name(value: Outcome) -> String:
	return Outcome.keys()[value]


static func ledger_type_name(value: LedgerType) -> String:
	return LedgerType.keys()[value]

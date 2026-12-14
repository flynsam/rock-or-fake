class_name Ledger
extends RefCounted
## Auditable list of every money movement in a market (GDD §9.5).
## Market profit is ALWAYS computed from the ledger:  P = S + A − Ct − Ca − P.

var entries: Array[LedgerEntry] = []


func record(type: GameEnums.LedgerType, amount: int, specimen_id: String = "", note: String = "") -> LedgerEntry:
	assert(amount >= 0, "ledger amounts are magnitudes; the type gives the sign")
	var entry := LedgerEntry.new()
	entry.type = type
	entry.amount = amount
	entry.specimen_id = specimen_id
	entry.note = note
	entry.sequence = entries.size() + 1
	entries.append(entry)
	return entry


func total(type: GameEnums.LedgerType) -> int:
	var sum := 0
	for e in entries:
		if e.type == type:
			sum += e.amount
	return sum


func profit() -> int:
	var sum := 0
	for e in entries:
		sum += e.signed_amount()
	return sum

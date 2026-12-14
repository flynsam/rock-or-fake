class_name LedgerEntry
extends RefCounted
## One money movement in a market. amount is always >= 0; the type says
## whether it is income (SALE, SCRAP, BONUS) or an expense (ACQUISITION,
## PENALTY, TOOL_PURCHASE, ALLOWANCE_PURCHASE, legacy EXAM_COST).

var type: GameEnums.LedgerType
var amount: int
var specimen_id: String
var note: String
var sequence: int


func is_income() -> bool:
	return type == GameEnums.LedgerType.SALE or type == GameEnums.LedgerType.SCRAP \
		or type == GameEnums.LedgerType.BONUS


func signed_amount() -> int:
	return amount if is_income() else -amount

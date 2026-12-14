class_name EconomyService
extends RefCounted
## All cash movements go through here so every one lands in the ledger
## (GDD §17.3 EconomyManager).


## Pays a cost from run cash. Spending requires enough cash (D11: only
## penalties may push cash below zero).
func pay_cost(run: RunState, type: GameEnums.LedgerType, amount: int, specimen_id: String, note: String) -> ActionResult:
	if amount < 0:
		return ActionResult.failure(&"invalid_amount", "cost must be >= 0")
	if run.cash < amount:
		return ActionResult.failure(&"insufficient_cash", "need $%d, have $%d" % [amount, run.cash])
	run.cash -= amount
	if amount > 0:
		run.ledger.record(type, amount, specimen_id, note)
	return ActionResult.success({"amount": amount})


## Income (SALE, SCRAP, BONUS). Zero amounts are not recorded.
func pay_out(run: RunState, type: GameEnums.LedgerType, amount: int, specimen_id: String, note: String) -> int:
	assert(type == GameEnums.LedgerType.SALE or type == GameEnums.LedgerType.SCRAP or type == GameEnums.LedgerType.BONUS)
	if amount <= 0:
		return 0
	run.cash += amount
	run.ledger.record(type, amount, specimen_id, note)
	return amount


## Penalties are always applied, even into debt (D11).
func apply_penalty(run: RunState, amount: int, specimen_id: String, note: String) -> int:
	if amount <= 0:
		return 0
	run.cash -= amount
	run.ledger.record(GameEnums.LedgerType.PENALTY, amount, specimen_id, note)
	return amount

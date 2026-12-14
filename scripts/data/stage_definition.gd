class_name StageDefinition
extends Resource
## One market stage of a run (D5). The market supplies pools, allowance and
## rules; the stage can raise the profit target.

@export var market: MarketDefinition
## 0 = use the market's own profit_target.
@export var profit_target: int = 0
@export var display_name: String


func target() -> int:
	return profit_target if profit_target > 0 else (market.profit_target if market != null else 0)


func label() -> String:
	if not display_name.is_empty():
		return display_name
	return market.display_name if market != null else "?"

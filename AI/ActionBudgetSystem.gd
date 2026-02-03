## Manages action point budget for AI turns.
## Tracks remaining actions and enforces spending limits.
class_name ActionBudgetSystem
extends RefCounted

## Total action budget for this turn
var total_budget: int = 0

## Remaining actions
var remaining: int = 0

## Track what actions have been used (to prevent double basic attack)
var has_used_basic_attack: bool = false
var movement_count: int = 0
var ability_count: int = 0


## Reset budget for a new turn
func reset(budget: int) -> void:
	total_budget = budget
	remaining = budget
	has_used_basic_attack = false
	movement_count = 0
	ability_count = 0


## Check if can afford an action
func can_afford(cost: int) -> bool:
	return remaining >= cost


## Check if still has remaining actions
func has_remaining() -> bool:
	return remaining > 0


## Consume action points
func consume(cost: int) -> bool:
	if not can_afford(cost):
		return false

	remaining -= cost
	return true


## Check if basic attack can be used (only once per turn)
func can_use_basic_attack() -> bool:
	return not has_used_basic_attack and remaining >= 1


## Mark basic attack as used
func use_basic_attack() -> void:
	has_used_basic_attack = true
	consume(1)


## Check if movement is available
func can_move() -> bool:
	return remaining >= 1


## Use movement action
func use_movement() -> void:
	movement_count += 1
	consume(1)


## Check if ability can be used
func can_use_ability() -> bool:
	return remaining >= 1


## Use ability action
func use_ability() -> void:
	ability_count += 1
	consume(1)


## Get remaining action count
func get_remaining() -> int:
	return remaining

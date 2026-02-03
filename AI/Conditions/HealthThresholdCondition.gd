## Condition: Check if actor's health is above/below a threshold.
## Useful for defensive abilities (use heal if HP < 50%).
class_name HealthThresholdCondition
extends Condition

## Health threshold as percentage (0.0 - 1.0)
@export var health_percent: float = 0.5

## Check if health is BELOW threshold (true) or ABOVE threshold (false)
@export var below_threshold: bool = true


func check(actor: Unit, ability: Ability, game_state: GameState) -> bool:
	var current_percent = float(actor.current_health) / float(actor.max_health)

	if below_threshold:
		return current_percent < health_percent
	else:
		return current_percent > health_percent


func get_description() -> String:
	var operator = "<" if below_threshold else ">"
	return "HP %s %.0f%%" % [operator, health_percent * 100.0]

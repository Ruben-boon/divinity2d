## Abstract base class for ability conditions.
## Conditions determine when an ability can be used.
class_name AbilityCondition
extends Resource


## Checks if the condition is met.
## @param actor: The unit trying to use the ability
## @param target: The target unit (null if no specific target yet)
## @param game_state: Current game state snapshot
## @return: True if condition is met, false otherwise
func is_met(actor: Unit, target: Unit, game_state: GameState) -> bool:
	push_error("AbilityCondition.is_met() must be implemented by subclass")
	return false

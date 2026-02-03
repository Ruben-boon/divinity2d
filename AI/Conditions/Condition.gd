## Base class for AI decision conditions ("use if" checks).
## Conditions determine when abilities should be used.
class_name Condition
extends Resource


## Check if the condition is met.
## Returns true if the condition passes, false otherwise.
func check(actor: Unit, ability: Ability, game_state: GameState) -> bool:
	# Override in subclasses
	return true


## Get a debug description of this condition
func get_description() -> String:
	return "Base Condition (always true)"

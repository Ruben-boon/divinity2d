## Abstract base class for ability effects.
## Effects are the actual impact of an ability (damage, heal, status, movement, etc.).
## Uses Component Pattern - abilities are composed of multiple effects.
class_name AbilityEffect
extends Resource


## Executes the effect from caster on target.
## @param caster: The unit casting the ability
## @param target: The unit being affected
## @param game_state: Current game state snapshot
## @param game_board: Optional reference to GameBoard (for movement effects)
func execute(caster: Unit, target: Unit, game_state: GameState, game_board = null) -> void:
	push_error("AbilityEffect.execute() must be implemented by subclass")


## Returns preview information for tooltips/UI.
## @param caster: The unit who would cast
## @param target: The unit who would be affected (null if no specific target yet)
## @param game_state: Current game state snapshot
## @return: Dictionary with preview info
func get_preview(caster: Unit, target: Unit, game_state: GameState) -> Dictionary:
	return {
		"effect_type": get_effect_type()
	}


## Returns the type name of this effect (for UI display).
func get_effect_type() -> String:
	return "Unknown Effect"

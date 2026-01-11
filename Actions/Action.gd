## Base class for all player and AI actions (Command Pattern).
## Enables extensible action system for movement, combat, abilities, items, etc.
class_name Action
extends RefCounted

## Action name for UI display.
@export var action_name: String = "Action"
## Action description for tooltips.
@export var description: String = ""
## Action icon for UI.
@export var icon: Texture


## Checks if this action can be executed by the actor.
## Override in subclasses to add specific validation.
func can_execute(actor: Unit, target: Variant, game_state: GameState) -> bool:
	return false


## Returns array of valid targets for this action.
## For movement: returns walkable cells
## For attack: returns attackable units
## For abilities: returns cells in range
## Override in subclasses.
func get_valid_targets(actor: Unit, game_state: GameState) -> Array:
	return []


## Executes the action.
## Override in subclasses to implement action behavior.
func execute(actor: Unit, target: Variant, game_board: GameBoard) -> void:
	push_warning("Action.execute() not implemented in ", get_script().resource_path)


## Returns preview information for UI display.
## Can show damage, healing, success chance, etc.
func get_preview_info(actor: Unit, target: Variant, game_state: GameState) -> Dictionary:
	return {
		"action_name": action_name,
		"valid": can_execute(actor, target, game_state)
	}


## Returns the priority for AI decision-making (0.0 to 1.0).
## Higher priority = AI more likely to choose this action.
## Override in subclasses or use utility AI.
func get_ai_priority(actor: Unit, target: Variant, game_state: GameState) -> float:
	return 0.0

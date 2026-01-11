## Wait action - end turn without doing anything.
class_name WaitAction
extends Action


func _init() -> void:
	action_name = "Wait"
	description = "End turn without acting"


## Wait can always be executed.
func can_execute(actor: Unit, target: Variant, game_state: GameState) -> bool:
	return true


## Wait has no targets (acts on self).
func get_valid_targets(actor: Unit, game_state: GameState) -> Array:
	return [actor.cell]  # Self-target


## Execute wait (do nothing).
func execute(actor: Unit, target: Variant, game_board: GameBoard) -> void:
	print("[Action] ", actor.unit_name, " waits")
	# Emit event for potential effects (e.g., "Meditation" ability that heals on wait)
	EventBus.emit_signal("action_selected", "wait")


## Preview shows no info.
func get_preview_info(actor: Unit, target: Variant, game_state: GameState) -> Dictionary:
	return {
		"action_name": action_name,
		"valid": true,
		"note": "Ends turn"
	}


## Low AI priority - only use when no better options.
func get_ai_priority(actor: Unit, target: Variant, game_state: GameState) -> float:
	return 0.1  # Last resort

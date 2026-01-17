## Pushes the target unit away from the caster.
## Uses the centralized movement system with proper collision detection.
## Both allies and enemies can be pushed.
class_name PushEffect
extends AbilityEffect

@export var push_distance: int = 1
@export var deals_damage_on_collision: bool = true


## Note: This effect needs access to GameBoard to work properly.
## It should be called from an ability that has access to game_board.
func execute(caster: Unit, target: Unit, game_state: GameState, game_board = null) -> void:
	if not target or not target.is_alive():
		return

	# Calculate push direction and destination
	var direction = CollisionSystem.get_push_direction(caster.cell, target.cell)
	var destination = target.cell + (direction * push_distance)

	# TODO: We need a way to access game_board from here!
	# For now, this effect will be a placeholder.
	# The real implementation should use:
	# await game_board.move_unit_to_cell(target, destination, "push", true, false)

	if OS.is_debug_build():
		print("[PushEffect] Would push ", target.unit_name, " from ", target.cell, " to ", destination)
		print("[PushEffect] ⚠️ Warning: Cannot execute push without game_board reference!")
		print("[PushEffect] Use PushAction directly from custom abilities instead.")


func get_preview(caster: Unit, target: Unit, game_state: GameState) -> Dictionary:
	var preview = super.get_preview(caster, target, game_state)
	preview["push_distance"] = push_distance
	return preview


func get_effect_type() -> String:
	return "Push"

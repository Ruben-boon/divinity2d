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

	# Calculate push destination away from the caster
	var destination = CollisionSystem.calculate_push_destination(caster.cell, target.cell, push_distance)

	# Centralized move handles collision damage, spatial-index sync, and events.
	if game_board and game_board.has_method("move_unit_to_cell"):
		await game_board.move_unit_to_cell(target, destination, "push", true, false)
	elif OS.is_debug_build():
		print("[PushEffect] ⚠️ No game_board reference - cannot push ", target.unit_name)


func get_preview(caster: Unit, target: Unit, game_state: GameState) -> Dictionary:
	var preview = super.get_preview(caster, target, game_state)
	preview["push_distance"] = push_distance
	return preview


func get_effect_type() -> String:
	return "Push"

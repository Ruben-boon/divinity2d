## Evaluates MOVE actions based on distance to nearest enemy.
## Prefers moving closer to enemies (aggressive positioning).
class_name DistanceToTargetEvaluator
extends AIEvaluator


func _init(p_weight: float = 1.0):
	evaluator_name = "Distance to Target"
	weight = p_weight


func evaluate(action: Dictionary, actor: Unit, context: AIContext) -> float:
	# Only evaluate MOVE actions
	if action.type != AIController.ActionType.MOVE:
		return 0.0

	# Find nearest enemy
	var nearest_enemy = context.game_state.find_nearest_unit(
		actor.cell,
		context.game_state.player_units
	)

	if not nearest_enemy:
		return 0.0

	# Calculate distance from move destination to target
	var move_cell = action.target_cell
	var distance = context.game_state.get_distance(move_cell, nearest_enemy.cell)

	# Closer = better score
	var max_distance = context.game_state.grid.size.x + context.game_state.grid.size.y
	return inverse_normalize(distance, 0, max_distance)

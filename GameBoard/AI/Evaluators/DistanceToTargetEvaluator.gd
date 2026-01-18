## Evaluates MOVE actions based on distance to nearest enemy.
## For melee units: prefers moving closer.
## For ranged units: prefers maintaining optimal attack range.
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

	# Check if this is a ranged unit
	var attack_range = actor.get("attack_range")
	var max_distance = context.game_state.grid.size.x + context.game_state.grid.size.y

	if attack_range and attack_range > 1:
		# Ranged unit: prefer cells at optimal attack range
		# Score is highest when distance equals attack_range
		var distance_from_optimal = abs(distance - attack_range)

		# Perfect range gets score of 1.0
		if distance == attack_range:
			return 1.0
		# Close to optimal range gets high score
		elif distance_from_optimal <= 2:
			return 0.8 - (distance_from_optimal * 0.2)
		# Getting closer to optimal range
		else:
			return inverse_normalize(distance_from_optimal, 0, max_distance) * 0.5
	else:
		# Melee unit: closer = better score
		return inverse_normalize(distance, 0, max_distance)

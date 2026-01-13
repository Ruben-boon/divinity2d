## Evaluates actions based on safety (avoiding dangerous positions).
## Penalizes positions near multiple enemies.
class_name SafetyEvaluator
extends AIEvaluator


func _init(p_weight: float = 1.0):
	evaluator_name = "Safety"
	weight = p_weight


func evaluate(action: Dictionary, actor: Unit, context: AIContext) -> float:
	var target_cell = action.target_cell

	# Count enemies in threat range (simplified: enemies within 3 cells)
	var threat_range = 3
	var enemies_nearby = 0
	var total_threat = 0.0

	for enemy in context.game_state.player_units:
		var distance = context.game_state.get_distance(target_cell, enemy.cell)

		# Within threat range?
		if distance <= threat_range:
			enemies_nearby += 1
			# Closer enemies are more threatening
			var proximity_threat = 1.0 - (float(distance) / float(threat_range))
			total_threat += proximity_threat

	# No enemies nearby = perfectly safe
	if enemies_nearby == 0:
		return 1.0

	# Normalize threat (0 = safe, 1 = very dangerous)
	# More than 3 enemies nearby is extremely dangerous
	var threat_score = clamp(total_threat / 3.0, 0.0, 1.0)

	# Invert: low threat = high score
	return 1.0 - threat_score

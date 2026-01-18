## Evaluates ATTACK actions based on distance to target.
## Prefers attacks at maximum range (for ranged units staying at safe distance).
class_name MaxRangeEvaluator
extends AIEvaluator


func _init(p_weight: float = 1.0):
	evaluator_name = "Max Range Preference"
	weight = p_weight


func evaluate(action: Dictionary, actor: Unit, context: AIContext) -> float:
	# Only evaluate ATTACK actions
	if action.type != AIController.ActionType.ATTACK:
		return 0.0

	var target = action.target_unit
	if not target:
		return 0.0

	# Calculate distance to target
	var distance = context.game_state.get_distance(actor.cell, target.cell)

	# Get actor's attack range (if available)
	var max_range = actor.get("attack_range")
	if not max_range:
		# If no attack_range property, assume melee (range 1)
		max_range = 1

	# Score: closer to max_range = higher score
	# Normalize distance from 0 to max_range
	var score = normalize(distance, 0, max_range)

	# Extra bonus if at exactly max range
	if distance == max_range:
		score += 0.2

	return clamp(score, 0.0, 1.0)

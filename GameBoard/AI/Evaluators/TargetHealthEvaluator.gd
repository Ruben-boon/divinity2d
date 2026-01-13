## Evaluates ATTACK actions based on target health.
## Prefers attacking low-HP enemies (finish them off).
class_name TargetHealthEvaluator
extends AIEvaluator


func _init(p_weight: float = 1.0):
	evaluator_name = "Target Health"
	weight = p_weight


func evaluate(action: Dictionary, actor: Unit, context: AIContext) -> float:
	# Only evaluate ATTACK actions
	if action.type != AIController.ActionType.ATTACK:
		return 0.0

	var target = action.target_unit
	if not target:
		return 0.0

	# Lower HP = higher score (finish off weak enemies)
	var health_ratio = float(target.current_health) / float(target.max_health)
	return inverse_normalize(health_ratio, 0.0, 1.0)

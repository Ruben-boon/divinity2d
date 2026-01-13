## Evaluates ATTACK actions based on potential damage output.
## Prefers attacks that deal more damage or can kill targets.
class_name DamageOutputEvaluator
extends AIEvaluator


func _init(p_weight: float = 1.0):
	evaluator_name = "Damage Output"
	weight = p_weight


func evaluate(action: Dictionary, actor: Unit, context: AIContext) -> float:
	# Only evaluate ATTACK actions
	if action.type != AIController.ActionType.ATTACK:
		return 0.0

	var target = action.target_unit
	if not target:
		return 0.0

	# If combat system is available, use it for predictions
	if context.combat_system and context.combat_system.has_method("predict_damage"):
		var prediction = context.combat_system.predict_damage(actor, target)

		# Score based on:
		# - Raw damage amount (normalized to target's max health)
		# - Kill potential (bonus for finishing targets)
		# - Hit chance (if available)

		var damage_score = normalize(prediction.get("damage", 0), 0, target.max_health)
		var kill_bonus = 0.3 if prediction.get("will_kill", false) else 0.0
		var hit_factor = prediction.get("hit_chance", 100.0) / 100.0

		return (damage_score + kill_bonus) * hit_factor

	# Simplified scoring when combat system not available
	# Prefer attacking lower HP targets (similar to TargetHealthEvaluator but for damage)
	var health_ratio = float(target.current_health) / float(target.max_health)

	# Bonus for potential kills (target below 30% health)
	var kill_bonus = 0.3 if health_ratio < 0.3 else 0.0

	return inverse_normalize(health_ratio, 0.0, 1.0) * 0.7 + kill_bonus

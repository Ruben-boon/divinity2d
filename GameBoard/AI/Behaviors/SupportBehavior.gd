## Support AI behavior - assists allies (simplified version).
## Focuses on safety and staying with the team.
## Note: Full support logic requires ability evaluators (future enhancement).
class_name SupportBehavior
extends AIBehavior


func _init():
	behavior_name = "Support"
	description = "Assists allies and stays safe (simplified - abilities coming soon)"

	# Simplified evaluators for Phase 3
	# Future: Add AllyHealthEvaluator, HealPriorityEvaluator, etc.
	evaluators = [
		SafetyEvaluator.new(1.5),            # High safety concern
		DistanceToTargetEvaluator.new(0.5),  # Low aggression
		TargetHealthEvaluator.new(0.8),      # Low targeting priority
		DamageOutputEvaluator.new(0.5)       # Low damage priority
	]

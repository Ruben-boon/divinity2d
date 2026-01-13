## Defensive AI behavior - focuses on safety and survival.
## High concern for safety, low aggression.
class_name DefensiveBehavior
extends AIBehavior


func _init():
	behavior_name = "Defensive"
	description = "Protects itself and avoids danger, only attacks when safe"

	# Add evaluators with weights (simplified for Phase 3)
	evaluators = [
		SafetyEvaluator.new(2.0),            # High priority: stay safe
		DistanceToTargetEvaluator.new(0.5),  # Low aggression
		TargetHealthEvaluator.new(1.0),      # Moderate targeting
		DamageOutputEvaluator.new(0.8)       # Lower damage priority
	]

## Aggressive AI behavior - focuses on dealing damage to enemies.
## High damage output, low concern for safety.
class_name AggressiveBehavior
extends AIBehavior


func _init():
	behavior_name = "Aggressive"
	description = "Focuses on dealing damage to enemies, prioritizes low HP targets"

	# Add evaluators with weights
	evaluators = [
		TargetHealthEvaluator.new(2.0),      # High priority: finish weak enemies
		DistanceToTargetEvaluator.new(1.5),  # Move closer to enemies
		DamageOutputEvaluator.new(2.0),      # Maximize damage
		SafetyEvaluator.new(0.5)             # Low concern for safety
	]

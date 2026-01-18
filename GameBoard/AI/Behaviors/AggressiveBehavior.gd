## Aggressive AI behavior - focuses on dealing damage to enemies.
## High damage output, low concern for safety.
class_name AggressiveBehavior
extends AIBehavior


func _init():
	behavior_name = "Aggressive"
	description = "Focuses on dealing damage to enemies, prefers maximum range attacks"

	# Add evaluators with weights
	evaluators = [
		MaxRangeEvaluator.new(3.0),          # Highest priority: attack at max range
		TargetHealthEvaluator.new(1.5),      # Medium priority: finish weak enemies
		DistanceToTargetEvaluator.new(1.0),  # Move closer to enemies
		DamageOutputEvaluator.new(1.5),      # Maximize damage
		SafetyEvaluator.new(0.5)             # Low concern for safety
	]

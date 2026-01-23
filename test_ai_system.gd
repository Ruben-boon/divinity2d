extends Node

func _ready():
	print("=== Testing New AI System ===")

	# Test that all classes load
	var scored_action = ScoredAction.new()
	print("✓ ScoredAction loaded")

	var context = AIContext.new()
	print("✓ AIContext loaded")

	var candidate = IntentCandidate.new()
	print("✓ IntentCandidate loaded")

	var scorer = ActionScorer.new()
	print("✓ ActionScorer loaded")

	var aggressive = AggressiveScorer.new()
	print("✓ AggressiveScorer loaded")

	var defensive = DefensiveScorer.new()
	print("✓ DefensiveScorer loaded")

	var control = ControlScorer.new()
	print("✓ ControlScorer loaded")

	var ability_eval = AbilityEvaluator.new()
	print("✓ AbilityEvaluator loaded")

	var movement_eval = MovementEvaluator.new()
	print("✓ MovementEvaluator loaded")

	var intent_planner = IntentPlanner.new()
	print("✓ IntentPlanner loaded")

	var action_planner = ActionPlanner.new()
	print("✓ ActionPlanner loaded")

	var controller = AIController.new()
	print("✓ AIController loaded")

	print("=== All Systems Loaded Successfully! ===")

	get_tree().quit()

## Orchestrates action planning for AI turns.
## Generates, scores, and selects actions up to budget.
class_name ActionPlanner
extends RefCounted

var ability_evaluator: AbilityEvaluator
var movement_evaluator: MovementEvaluator
var scorer: ActionScorer


func _init():
	ability_evaluator = AbilityEvaluator.new()
	movement_evaluator = MovementEvaluator.new()
	scorer = ActionScorer.new()


func plan_turn(actor: EnemyUnit, context: AIContext) -> Array[ScoredAction]:
	var actions: Array[ScoredAction] = []

	# Generate all possible ability actions
	if actor.abilities.size() > 0:
		actions.append_array(ability_evaluator.evaluate_all(actor, context))

	# Generate all possible movement actions
	actions.append_array(movement_evaluator.evaluate_all(actor, context))

	# Score all actions
	for action in actions:
		action.score = scorer.score_action(action, context)

	# Sort by score (descending)
	actions.sort_custom(func(a, b): return a.score > b.score)

	return actions


func select_actions(all_actions: Array[ScoredAction], budget: int) -> Array[ScoredAction]:
	var selected: Array[ScoredAction] = []
	var remaining_budget = budget
	var has_moved = false
	var has_used_ability = false

	# PRIORITY RULE: Select ONE ability first (if in range), THEN movement
	# This ensures we use abilities before repositioning
	for action in all_actions:
		if remaining_budget <= 0:
			break

		# Skip movement actions in first pass
		if action.is_movement:
			continue

		# Select ability action (only one per turn)
		if action.type == ScoredAction.Type.ABILITY:
			if has_used_ability:
				continue  # Already used an ability this turn
			selected.append(action)
			remaining_budget -= action.cost
			has_used_ability = true
			break  # Stop after selecting first (best) ability

	# SECOND PASS: Add movement action if budget remains
	for action in all_actions:
		if remaining_budget <= 0:
			break

		if action.is_movement:
			if has_moved:
				continue
			has_moved = true
			selected.append(action)
			remaining_budget -= action.cost

	return selected

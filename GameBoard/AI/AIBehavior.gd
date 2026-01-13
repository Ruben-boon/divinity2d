## Base class for all AI behaviors.
## Each behavior defines how a unit makes decisions.
class_name AIBehavior
extends Resource

## Human-readable name for this behavior.
@export var behavior_name: String = "Base Behavior"
@export var description: String = ""

## List of evaluators used by this behavior (set by subclasses).
var evaluators: Array = []


## Main decision-making method.
## Returns best action dictionary based on scoring.
func decide_action(actor: Unit, context: AIContext) -> Dictionary:
	# Generate candidate actions
	var candidates = _generate_candidate_actions(actor, context)

	if candidates.is_empty():
		return _get_default_action(actor)

	# Score each action using evaluators
	var best_action = null
	var best_score = -INF

	for action in candidates:
		var score = evaluate_action(action, actor, context)
		if score > best_score:
			best_score = score
			best_action = action

	return best_action if best_action else _get_default_action(actor)


## Scores an action using all evaluators.
func evaluate_action(action: Dictionary, actor: Unit, context: AIContext) -> float:
	var total_score = 0.0

	for evaluator in evaluators:
		var score = evaluator.evaluate(action, actor, context)
		total_score += score * evaluator.weight

	return total_score


## Generates list of possible actions.
func _generate_candidate_actions(actor: Unit, context: AIContext) -> Array:
	var actions = []

	# Add WAIT action
	actions.append({
		"type": AIController.ActionType.WAIT,
		"target_cell": actor.cell,
		"target_unit": null
	})

	# Add MOVE actions for each walkable cell
	for cell in context.walkable_cells:
		actions.append({
			"type": AIController.ActionType.MOVE,
			"target_cell": cell,
			"target_unit": null
		})

	# Add ATTACK actions for each attackable target
	for target in context.attackable_targets:
		actions.append({
			"type": AIController.ActionType.ATTACK,
			"target_cell": target.cell,
			"target_unit": target
		})

	# Future: Add ABILITY actions
	# for ability in actor.abilities:
	#     for target in ability.get_valid_targets(...):
	#         actions.append(...)

	return actions


## Default action when no good candidates.
func _get_default_action(actor: Unit) -> Dictionary:
	return {
		"type": AIController.ActionType.WAIT,
		"target_cell": actor.cell,
		"target_unit": null
	}

## Main AI controller for enemy decision-making.
## Orchestrates the greedy priority-based action selection system.
class_name AIBrain
extends RefCounted

var decision_maker: DecisionMaker
var budget_system: ActionBudgetSystem


func _init():
	decision_maker = DecisionMaker.new()
	budget_system = ActionBudgetSystem.new()


## Decide all actions for an enemy's turn.
## Returns an array of AIActions to execute in sequence.
func decide_turn(
	actor: EnemyUnit,
	game_state: GameState,
	walkable_cells: Array
) -> Array[AIAction]:

	if OS.is_debug_build():
		print("\n" + "═".repeat(70))
		print("  🤖 AI TURN: %s" % actor.unit_name)
		print("  Budget: %d actions | Position: %s" % [actor.remaining_actions, actor.cell])
		print("═".repeat(70))

		# Log complete battlefield state
		AILogger.log_battlefield_state(actor, game_state, walkable_cells, "TURN START")

	# Initialize budget with remaining actions (may be less than full budget if intent was executed)
	var initial_budget = actor.remaining_actions
	budget_system.reset(initial_budget)

	# Select actions greedily
	var selected_actions: Array[AIAction] = []
	var used_ability_indices: Array = []  # Track abilities selected this turn

	if OS.is_debug_build():
		print("\n┌─ ACTION SELECTION (Greedy Priority) ─────────────────────────┐")

	var iteration = 0
	while budget_system.has_remaining():
		iteration += 1
		if OS.is_debug_build():
			print("│")
			print("│ Iteration %d: %d AP remaining" % [iteration, budget_system.get_remaining()])
			print("├───────────────────────────────────────────────────────────────┤")

		var action = decision_maker.select_next_action(
			actor, game_state, walkable_cells, budget_system, used_ability_indices
		)

		if not action:
			if OS.is_debug_build():
				print("│ → No valid actions found")
			break  # No more valid actions

		selected_actions.append(action)

		if OS.is_debug_build():
			print("│ ✓ SELECTED: %s (Priority: %d, Cost: %d AP)" % [
				action.get_description(), action.priority, action.cost
			])

		# Track ability usage to prevent duplicates
		if action.type == AIAction.Type.ABILITY and action.ability_index >= 0:
			used_ability_indices.append(action.ability_index)

		# Consume budget based on ACTUAL cost (may be 2 if action requires movement)
		match action.type:
			AIAction.Type.BASIC_ATTACK:
				budget_system.use_basic_attack()
				# If action required movement, consume additional AP
				if action.cost > 1:
					budget_system.consume(action.cost - 1)
			AIAction.Type.ABILITY:
				budget_system.use_ability()
				# If action required movement, consume additional AP
				if action.cost > 1:
					budget_system.consume(action.cost - 1)
			AIAction.Type.MOVE:
				budget_system.use_movement()

	if OS.is_debug_build():
		print("└───────────────────────────────────────────────────────────────┘")

		# Log final action summary
		var budget_used = initial_budget - budget_system.get_remaining()
		AILogger.log_action_summary(selected_actions, budget_used, initial_budget)

	return selected_actions

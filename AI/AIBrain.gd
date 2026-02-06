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
		print("\n═══════════════════════════════════════════")
		print("  AI TURN: %s (Budget: %d)" % [actor.unit_name, actor.remaining_actions])
		print("═══════════════════════════════════════════")

	# Initialize budget with remaining actions (may be less than full budget if intent was executed)
	budget_system.reset(actor.remaining_actions)

	# Select actions greedily
	var selected_actions: Array[AIAction] = []
	var used_ability_indices: Array = []  # Track abilities selected this turn

	while budget_system.has_remaining():
		var action = decision_maker.select_next_action(
			actor, game_state, walkable_cells, budget_system, used_ability_indices
		)

		if not action:
			break  # No more valid actions

		selected_actions.append(action)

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
		print("\n[AIBrain] Selected %d actions:" % selected_actions.size())
		for i in range(selected_actions.size()):
			var action = selected_actions[i]
			print("  %d. %s (cost: %d)" % [i + 1, action.get_description(), action.cost])
		print("═══════════════════════════════════════════\n")

	return selected_actions

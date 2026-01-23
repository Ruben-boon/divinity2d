## New AI controller using modular architecture.
## Simplified interface - delegates to specialized components.
class_name AIController
extends RefCounted

var action_planner: ActionPlanner
var intent_planner: IntentPlanner


func _init():
	action_planner = ActionPlanner.new()
	intent_planner = IntentPlanner.new()


## Set the AI personality for this controller.
func set_personality(scorer: ActionScorer) -> void:
	action_planner.scorer = scorer


## Plans and returns all actions for an enemy's turn.
func plan_turn(actor: EnemyUnit, game_state: GameState, walkable_cells: Array, combat_system, game_board, intent_manager) -> Array[ScoredAction]:
	# Build context
	var context = AIContext.new()
	context.actor = actor
	context.game_state = game_state
	context.combat_system = combat_system
	context.game_board = game_board
	context.intent_manager = intent_manager
	context.cache_walkable_cells(walkable_cells)

	if combat_system:
		var attackable = combat_system.get_attackable_targets(actor, game_state)
		context.cache_attackable_targets(attackable)

	# Filter out stealthed units - they cannot be targeted by AI
	context.visible_enemies = game_state.player_units.filter(func(unit): return not unit.is_stealthed())

	# Plan all possible actions
	var all_actions = action_planner.plan_turn(actor, context)

	# Select actions up to budget
	var selected_actions = action_planner.select_actions(all_actions, actor.action_budget)

	return selected_actions


## Decides which intent to show for next turn.
func decide_intent(actor: EnemyUnit, game_state: GameState, combat_system, game_board) -> Intent:
	# Build context
	var context = AIContext.new()
	context.actor = actor
	context.game_state = game_state
	context.combat_system = combat_system
	context.game_board = game_board

	# Filter out stealthed units - they cannot be targeted by AI
	context.visible_enemies = game_state.player_units.filter(func(unit): return not unit.is_stealthed())

	# Plan intents (threat-based selection)
	var intents = intent_planner.decide_intents(actor, context, 1)

	if intents.is_empty():
		return null

	return intents[0]

## Grappling Hook: Pull an enemy 2 cells toward you.
## Demonstrates: Pull ability
class_name GrapplingHookAbility
extends Ability

@export var pull_distance: int = 2


func _init() -> void:
	ability_name = "Grappling Hook"
	description = "Pull an enemy 2 cells toward you"
	action_point_cost = 2
	range = 4
	cooldown_turns = 2
	ai_priority = 55


func execute(actor: Unit, target_cell: Vector2, game_board) -> void:
	var game_state = GameState.new(game_board.get_all_units(), game_board.grid, game_board.turn_manager.round_number)

	if not can_use(actor, game_state):
		EventBus.ability_failed.emit(actor, self, "Cannot use ability")
		return

	var target = game_state.get_unit_at(target_cell)
	if not target:
		EventBus.ability_failed.emit(actor, self, "No target at cell")
		return

	# Pay costs
	actor.spend_action_points(action_point_cost)
	current_cooldown = cooldown_turns

	# Face target and play attack animation
	await actor.play_attack(target_cell)

	# Pull enemy
	var pull_action = PullAction.new(target, pull_distance)
	await pull_action.execute(actor, target_cell, game_board)

	EventBus.ability_used.emit(actor, self, [target])
	print("[GrapplingHook] ", actor.unit_name, " pulled ", target.unit_name, " closer!")


func get_valid_targets(actor: Unit, game_state: GameState) -> Array[Vector2]:
	var targets: Array[Vector2] = []

	# Get all cells in range
	for x in range(-range, range + 1):
		for y in range(-range, range + 1):
			var cell = actor.cell + Vector2(x, y)

			if not game_state.grid.is_within_bounds(cell):
				continue

			# Manhattan distance check
			if abs(x) + abs(y) > range:
				continue

			# Must have an enemy unit
			var unit = game_state.get_unit_at(cell)
			if unit and unit.team != actor.team and unit.is_alive():
				targets.append(cell)

	return targets


func get_affected_cells(target_cell: Vector2, caster_cell: Vector2, game_state: GameState) -> Array[Vector2]:
	return [target_cell]

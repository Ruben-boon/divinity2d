## Blink: Instantly teleport to a target cell within range.
## Demonstrates: Self-teleport ability
class_name BlinkAbility
extends Ability

func _init() -> void:
	ability_name = "Blink"
	description = "Teleport to any empty cell within 4 cells"
	action_point_cost = 1
	range = 4
	cooldown_turns = 3
	ai_priority = 40


func execute(actor: Unit, target_cell: Vector2, game_board) -> void:
	var game_state = GameState.new(game_board.get_all_units(), game_board.grid, game_board.turn_manager.round_number)

	if not can_use(actor, game_state):
		EventBus.ability_failed.emit(actor, self, "Cannot use ability")
		return

	# Check if target cell is empty
	if game_state.is_cell_occupied(target_cell):
		EventBus.ability_failed.emit(actor, self, "Cell is occupied")
		return

	# Pay costs
	actor.spend_action_points(action_point_cost)
	current_cooldown = cooldown_turns

	print("[Blink] ", actor.unit_name, " blinks to ", target_cell)

	# Teleport caster to the target cell (centralized move keeps spatial index in sync)
	await game_board.move_unit_to_cell(actor, target_cell, "teleport", false, false)

	EventBus.ability_used.emit(actor, self, [])
	print("[Blink] Teleport complete!")


func get_valid_targets(actor: Unit, game_state: GameState) -> Array[Vector2]:
	var targets: Array[Vector2] = []

	# Get all empty cells in range
	for x in range(-range, range + 1):
		for y in range(-range, range + 1):
			var cell = actor.cell + Vector2(x, y)

			if not game_state.grid.is_within_bounds(cell):
				continue

			# Manhattan distance check
			if abs(x) + abs(y) > range or (x == 0 and y == 0):
				continue

			# Must be empty
			if not game_state.is_cell_occupied(cell):
				targets.append(cell)

	return targets


func get_affected_cells(target_cell: Vector2, caster_cell: Vector2, game_state: GameState, caster: Unit = null) -> Array[Vector2]:
	return [target_cell]

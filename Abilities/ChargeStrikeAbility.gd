## Charge Strike: Rush forward in a straight line, stopping at the first enemy and dealing damage.
## Demonstrates: Charge movement with damage
class_name ChargeStrikeAbility
extends Ability

@export var charge_damage: int = 20
@export var max_charge_distance: int = 3


func _init() -> void:
	ability_name = "Charge Strike"
	description = "Rush forward up to 3 cells, dealing damage to the first enemy hit"
	action_point_cost = 2
	range = 3
	cooldown_turns = 2
	ai_priority = 65


func execute(actor: Unit, target_cell: Vector2, game_board) -> void:
	var game_state = GameState.new(game_board.get_all_units(), game_board.grid, game_board.turn_manager.round_number)

	if not can_use(actor, game_state):
		EventBus.ability_failed.emit(actor, self, "Cannot use ability")
		return

	# Pay costs
	actor.spend_action_points(action_point_cost)
	current_cooldown = cooldown_turns

	print("[ChargeStrike] ", actor.unit_name, " charges toward ", target_cell)

	# Execute charge
	var charge_action = ChargeAction.new(charge_damage, max_charge_distance)
	var success = await charge_action.execute(actor, target_cell, game_board)

	if success:
		EventBus.ability_used.emit(actor, self, [])
		print("[ChargeStrike] Charge complete!")
	else:
		print("[ChargeStrike] Charge failed!")


func get_valid_targets(actor: Unit, game_state: GameState) -> Array[Vector2]:
	var targets: Array[Vector2] = []

	# Can target any cell in a straight line (4 cardinal directions)
	var directions = [Vector2.RIGHT, Vector2.LEFT, Vector2.UP, Vector2.DOWN]

	for dir in directions:
		for dist in range(1, range + 1):
			var cell = actor.cell + (dir * dist)

			if not game_state.grid.is_within_bounds(cell):
				break

			targets.append(cell)

	return targets


func get_affected_cells(target_cell: Vector2, caster_cell: Vector2, game_state: GameState) -> Array[Vector2]:
	# Show the line of cells that will be traversed
	var cells: Array[Vector2] = []
	var direction = _get_direction(caster_cell, target_cell)

	for i in range(1, max_charge_distance + 1):
		var cell = caster_cell + (direction * i)
		if game_state.grid.is_within_bounds(cell):
			cells.append(cell)
		else:
			break

	return cells


func _get_direction(from_cell: Vector2, to_cell: Vector2) -> Vector2:
	var diff = to_cell - from_cell

	# Normalize to cardinal direction
	if abs(diff.x) > abs(diff.y):
		return Vector2(sign(diff.x), 0)
	elif abs(diff.y) > abs(diff.x):
		return Vector2(0, sign(diff.y))
	else:
		return Vector2(sign(diff.x), 0)

## Base class for AI movement patterns.
## Defines how units position themselves relative to targets.
class_name MovementPattern
extends Resource

## Calculate the ideal position for the actor to move to.
## Returns the best cell to move to, or actor_cell if already at ideal position.
##
## @param actor: The unit performing the action
## @param actor_cell: Current position of the actor
## @param target_cell: Target position
## @param walkable_cells: All cells the actor can move to
## @param game_state: Current game state
## @param ability: The ability being used (optional, for LOS checks)
## @param basic_attack: The basic attack being used (optional, for LOS checks)
func calculate_ideal_position(
	actor_cell: Vector2,
	target_cell: Vector2,
	walkable_cells: Array,
	game_state: GameState,
	actor: Unit = null,
	ability: Ability = null,
	basic_attack: BasicAttack = null
) -> Vector2:
	# Override in subclasses
	return actor_cell


## Helper: Get all cells at a specific distance from target
func _get_cells_at_distance(
	target_cell: Vector2,
	distance: int,
	walkable_cells: Array,
	game_state: GameState
) -> Array[Vector2]:
	var cells: Array[Vector2] = []

	for cell in walkable_cells:
		var dist = game_state.get_distance(cell, target_cell)
		if dist == distance:
			cells.append(cell)

	return cells


## Helper: Get closest cell to target from a list
func _get_closest_to_target(
	cells: Array[Vector2],
	target_cell: Vector2,
	game_state: GameState
) -> Vector2:
	if cells.is_empty():
		return Vector2.INF

	var best_cell = cells[0]
	var best_distance = game_state.get_distance(best_cell, target_cell)

	for cell in cells:
		var distance = game_state.get_distance(cell, target_cell)
		if distance < best_distance:
			best_distance = distance
			best_cell = cell

	return best_cell


## Helper: Get closest cell to actor from a list
func _get_closest_to_actor(
	cells: Array[Vector2],
	actor_cell: Vector2,
	game_state: GameState
) -> Vector2:
	if cells.is_empty():
		return Vector2.INF

	var best_cell = cells[0]
	var best_distance = game_state.get_distance(best_cell, actor_cell)

	for cell in cells:
		var distance = game_state.get_distance(cell, actor_cell)
		if distance < best_distance:
			best_distance = distance
			best_cell = cell

	return best_cell


## Helper: Check if an attack can be executed from a specific position
## Returns true if the attack has LOS and is in range
func _can_attack_from_position(
	from_cell: Vector2,
	target_cell: Vector2,
	actor: Unit,
	game_state: GameState,
	ability: Ability = null,
	basic_attack: BasicAttack = null
) -> bool:
	if not actor:
		return false

	# Check basic attack
	if basic_attack:
		# Temporarily move actor to check position
		var original_cell = actor.cell
		actor.cell = from_cell

		var can_attack = basic_attack.can_target(from_cell, target_cell, game_state)

		# Restore original position
		actor.cell = original_cell

		return can_attack

	# Check ability
	if ability:
		# Temporarily move actor to check position
		var original_cell = actor.cell
		actor.cell = from_cell

		# Get valid targets from this position
		var valid_targets = ability.get_valid_targets(actor, game_state)

		# Restore original position
		actor.cell = original_cell

		# Check if target is in valid targets
		for valid_target in valid_targets:
			if valid_target == target_cell:
				return true

		return false

	return false

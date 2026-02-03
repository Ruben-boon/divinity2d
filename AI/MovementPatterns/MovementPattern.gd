## Base class for AI movement patterns.
## Defines how units position themselves relative to targets.
class_name MovementPattern
extends Resource

## Calculate the ideal position for the actor to move to.
## Returns the best cell to move to, or actor_cell if already at ideal position.
func calculate_ideal_position(
	actor_cell: Vector2,
	target_cell: Vector2,
	walkable_cells: Array,
	game_state: GameState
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

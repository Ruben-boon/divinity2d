## Max Range movement pattern - stay at maximum attack range (for ranged direct units).
class_name MaxRangePattern
extends MovementPattern

## Preferred range to maintain from target
@export var preferred_range: int = 5


func calculate_ideal_position(
	actor_cell: Vector2,
	target_cell: Vector2,
	walkable_cells: Array,
	game_state: GameState
) -> Vector2:

	var current_distance = game_state.get_distance(actor_cell, target_cell)

	# Already at ideal range
	if current_distance == preferred_range:
		return actor_cell

	# Try to find a cell at preferred range
	var cells_at_preferred_range = _get_cells_at_distance(
		target_cell, preferred_range, walkable_cells, game_state
	)

	if not cells_at_preferred_range.is_empty():
		# Return closest one to actor (least movement)
		return _get_closest_to_actor(cells_at_preferred_range, actor_cell, game_state)

	# Can't reach ideal range, find closest approximation
	var best_cell = actor_cell
	var best_distance_diff = abs(current_distance - preferred_range)

	for cell in walkable_cells:
		var distance = game_state.get_distance(cell, target_cell)
		var diff = abs(distance - preferred_range)

		if diff < best_distance_diff:
			best_distance_diff = diff
			best_cell = cell

	return best_cell

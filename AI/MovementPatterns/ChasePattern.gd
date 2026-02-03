## Chase movement pattern - get adjacent to target (for melee units).
class_name ChasePattern
extends MovementPattern


func calculate_ideal_position(
	actor_cell: Vector2,
	target_cell: Vector2,
	walkable_cells: Array,
	game_state: GameState
) -> Vector2:

	# Goal: Get adjacent to target (distance 1)
	var current_distance = game_state.get_distance(actor_cell, target_cell)

	# Already adjacent
	if current_distance == 1:
		return actor_cell

	# Get all adjacent cells to target
	var adjacent_cells = [
		target_cell + Vector2.UP,
		target_cell + Vector2.DOWN,
		target_cell + Vector2.LEFT,
		target_cell + Vector2.RIGHT
	]

	# Find closest reachable adjacent cell
	var best_cell = null
	var best_distance = INF

	for adj_cell in adjacent_cells:
		# Must be walkable
		if adj_cell not in walkable_cells:
			continue

		# Must not be occupied
		if game_state.is_cell_occupied(adj_cell):
			continue

		# Calculate distance from actor to this adjacent cell
		var distance = game_state.get_distance(actor_cell, adj_cell)
		if distance < best_distance:
			best_distance = distance
			best_cell = adj_cell

	# If found an adjacent cell, move there
	if best_cell:
		return best_cell

	# No adjacent cells available, move as close as possible to target
	return _get_closest_to_target(walkable_cells, target_cell, game_state)

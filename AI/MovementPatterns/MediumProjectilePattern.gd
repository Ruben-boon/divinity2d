## Medium Projectile movement pattern - maintain medium range, avoid being adjacent.
## For ranged projectile units that want to stay at safe distance but not too far.
class_name MediumProjectilePattern
extends MovementPattern

## Minimum range to maintain (avoid adjacent tiles)
@export var min_range: int = 2

## Maximum preferred range
@export var max_range: int = 5

## Ideal sweet spot range
@export var ideal_range: int = 3


func calculate_ideal_position(
	actor_cell: Vector2,
	target_cell: Vector2,
	walkable_cells: Array,
	game_state: GameState
) -> Vector2:

	var current_distance = game_state.get_distance(actor_cell, target_cell)

	# Already at ideal range
	if current_distance == ideal_range:
		return actor_cell

	# Too close (adjacent or within min range) - back away
	if current_distance < min_range:
		return _move_away_from_target(actor_cell, target_cell, walkable_cells, game_state)

	# Try to find a cell at ideal range
	var cells_at_ideal_range = _get_cells_at_distance(
		target_cell, ideal_range, walkable_cells, game_state
	)

	if not cells_at_ideal_range.is_empty():
		return _get_closest_to_actor(cells_at_ideal_range, actor_cell, game_state)

	# Find best cell in acceptable range (min_range to max_range)
	var best_cell = actor_cell
	var best_score = _score_distance(current_distance)

	for cell in walkable_cells:
		var distance = game_state.get_distance(cell, target_cell)

		# Skip cells too close
		if distance < min_range:
			continue

		# Score this cell (prefer ideal range)
		var score = _score_distance(distance)

		if score > best_score:
			best_score = score
			best_cell = cell

	return best_cell


## Score a distance (higher = better)
func _score_distance(distance: int) -> float:
	if distance < min_range:
		return -100.0  # BAD - too close

	if distance == ideal_range:
		return 100.0  # PERFECT

	# Linear falloff from ideal range
	var diff = abs(distance - ideal_range)
	return 100.0 - (diff * 10.0)


## Move away from target (when too close)
func _move_away_from_target(
	actor_cell: Vector2,
	target_cell: Vector2,
	walkable_cells: Array,
	game_state: GameState
) -> Vector2:

	var best_cell = actor_cell
	var best_distance = game_state.get_distance(actor_cell, target_cell)

	for cell in walkable_cells:
		var distance = game_state.get_distance(cell, target_cell)

		# Must be farther than current position
		if distance > best_distance:
			best_distance = distance
			best_cell = cell

	return best_cell

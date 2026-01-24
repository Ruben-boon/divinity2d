## Abstract base class for ability targeting patterns.
## Defines what cells an ability can target and what cells are affected.
## Uses Strategy Pattern for flexible targeting behaviors.
class_name TargetingPattern
extends Resource


## Returns all valid cells that can be targeted from the caster's position.
## @param caster_cell: The cell where the caster is located
## @param caster: The unit casting the ability
## @param game_state: Current game state snapshot
## @param max_range: Maximum range of the ability
## @param min_range: Minimum range required (default 0)
## @return: Array of Vector2 cells that can be targeted
func get_valid_targets(caster_cell: Vector2, caster: Unit, game_state: GameState, max_range: int, min_range: int = 0) -> Array[Vector2]:
	push_error("TargetingPattern.get_valid_targets() must be implemented by subclass")
	return []


## Returns all cells that will be affected when targeting the specified cell.
## @param target_cell: The cell being targeted
## @param caster_cell: The cell where the caster is located
## @param game_state: Current game state snapshot
## @param caster: Optional - the unit casting the ability (for modifier queries)
## @param ability: Optional - the ability being cast (for AoE modifier queries)
## @return: Array of Vector2 cells that will be affected
func get_affected_cells(target_cell: Vector2, caster_cell: Vector2, game_state: GameState, caster: Unit = null, ability = null) -> Array[Vector2]:
	push_error("TargetingPattern.get_affected_cells() must be implemented by subclass")
	return []


## Returns whether this targeting pattern is position-based (movement-based).
## Position-based patterns return positions to move to in get_valid_targets(),
## while target-based patterns return enemy/ally positions to affect.
## Movement-based abilities (like Swipe) should override this to return true.
## @return: true if this pattern returns movement positions, false if it returns targets
func returns_positions() -> bool:
	return false  # Default: most abilities target units directly


## Returns whether the given target_cell represents a movement destination.
## Used by AI and execution logic to detect when unit needs to move before executing.
## @param target_cell: The cell being targeted
## @param caster_cell: The current position of the caster
## @return: true if caster needs to move to target_cell first
func requires_movement_to(target_cell: Vector2, caster_cell: Vector2) -> bool:
	# For position-based patterns, movement is required if target != caster position
	if returns_positions():
		return target_cell != caster_cell
	# For target-based patterns, no movement needed (target is the thing to hit)
	return false


## Visualizes the targeting pattern on the game board (for player targeting UI).
## @param caster_cell: The cell where the caster is located
## @param game_board: Reference to GameBoard for visualization
func visualize_pattern(caster_cell: Vector2, game_board) -> void:
	# Optional: Override in subclasses for custom visualization
	pass


## Helper: Checks if target is within range (Manhattan distance).
## @param from_cell: Starting cell
## @param to_cell: Target cell
## @param max_range: Maximum range (inclusive)
## @param min_range: Minimum range (inclusive, default 0)
func is_within_range(from_cell: Vector2, to_cell: Vector2, max_range: int, min_range: int = 0) -> bool:
	var distance = abs(to_cell.x - from_cell.x) + abs(to_cell.y - from_cell.y)
	return distance >= min_range and distance <= max_range


## Helper: Gets all cells in a circle around center (Manhattan distance).
## @param center: Center cell
## @param radius: Maximum radius (Manhattan distance)
## @param grid: Grid reference for bounds checking
## @param min_radius: Minimum radius (default 0) - creates a donut shape if > 0
func get_cells_in_radius(center: Vector2, radius: int, grid: Grid, min_radius: int = 0) -> Array[Vector2]:
	var cells: Array[Vector2] = []

	for x in range(-radius, radius + 1):
		for y in range(-radius, radius + 1):
			var cell = center + Vector2(x, y)
			var distance = abs(x) + abs(y)

			# Check Manhattan distance (must be >= min_radius and <= radius)
			if distance >= min_radius and distance <= radius:
				if grid.is_within_bounds(cell):
					cells.append(cell)

	return cells


## Helper: Gets all cells in a line from start to end (Bresenham's line).
func get_line_cells(from_cell: Vector2, to_cell: Vector2) -> Array[Vector2]:
	var cells: Array[Vector2] = []

	var x0 = int(from_cell.x)
	var y0 = int(from_cell.y)
	var x1 = int(to_cell.x)
	var y1 = int(to_cell.y)

	var dx = abs(x1 - x0)
	var dy = abs(y1 - y0)
	var sx = 1 if x0 < x1 else -1
	var sy = 1 if y0 < y1 else -1
	var err = dx - dy

	while true:
		cells.append(Vector2(x0, y0))

		if x0 == x1 and y0 == y1:
			break

		var e2 = 2 * err
		if e2 > -dy:
			err -= dy
			x0 += sx
		if e2 < dx:
			err += dx
			y0 += sy

	return cells

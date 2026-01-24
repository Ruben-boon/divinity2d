## Targets in a line from caster, affects all cells in that line.
## Like a laser beam or breath weapon.
class_name LinePattern
extends TargetingPattern

@export var max_line_length: int = 6  ## Maximum length of the line
@export var stops_at_first_unit: bool = false  ## If true, line stops at first unit hit
@export var pierce_count: int = -1  ## How many units can be pierced (-1 = infinite)
@export var eight_directions: bool = false  ## If true, only allows 8 directions (cardinal + diagonal)


func get_valid_targets(caster_cell: Vector2, caster: Unit, game_state: GameState, max_range: int, min_range: int = 0) -> Array[Vector2]:
	var valid_targets: Array[Vector2] = []

	if eight_directions:
		# Only allow 8 directions (cardinal + diagonal)
		var directions = [
			Vector2.RIGHT,      # East
			Vector2.LEFT,       # West
			Vector2.UP,         # North
			Vector2.DOWN,       # South
			Vector2(1, -1),     # Northeast
			Vector2(-1, -1),    # Northwest
			Vector2(1, 1),      # Southeast
			Vector2(-1, 1)      # Southwest
		]

		for direction in directions:
			# Trace line in this direction, respecting min and max range
			for distance in range(min_range if min_range > 0 else 1, max_range + 1):
				var cell = caster_cell + (direction * distance)

				# Check bounds
				if not game_state.grid.is_within_bounds(cell):
					break  # Out of bounds, stop this direction

				valid_targets.append(cell)
	else:
		# Get all cells in range (any direction allowed, respecting min_range)
		var cells_in_range = get_cells_in_radius(caster_cell, max_range, game_state.grid, min_range)

		# Any cell in range is a valid target (we'll calculate line to it)
		for cell in cells_in_range:
			if cell != caster_cell:
				valid_targets.append(cell)

	return valid_targets


func get_affected_cells(target_cell: Vector2, caster_cell: Vector2, game_state: GameState, caster: Unit = null, ability = null) -> Array[Vector2]:
	var affected_cells: Array[Vector2] = []

	# Get line from caster to target
	var line_cells: Array[Vector2] = []

	if eight_directions:
		# Use straight 8-directional line (no Bresenham deviation)
		var direction = _get_8_direction(caster_cell, target_cell)
		if direction != Vector2.ZERO:
			var distance_to_target = int(caster_cell.distance_to(target_cell))
			for distance in range(1, distance_to_target + 1):
				var cell = caster_cell + (direction * distance)
				if game_state.grid.is_within_bounds(cell):
					line_cells.append(cell)
	else:
		# Use Bresenham's line algorithm (allows any angle)
		line_cells = get_line_cells(caster_cell, target_cell)
		# Remove caster's cell
		if line_cells.size() > 0 and line_cells[0] == caster_cell:
			line_cells.remove_at(0)

	# Apply max line length
	if max_line_length > 0 and line_cells.size() > max_line_length:
		line_cells = line_cells.slice(0, max_line_length)

	# Apply pierce logic
	if stops_at_first_unit or pierce_count >= 0:
		var units_hit = 0
		for cell in line_cells:
			affected_cells.append(cell)

			# Check if there's a unit here
			var unit_at_cell = game_state.get_unit_at(cell)
			if unit_at_cell:
				units_hit += 1

				# Stop if we've hit the pierce limit
				if pierce_count >= 0 and units_hit > pierce_count:
					break

				# Stop at first unit if configured
				if stops_at_first_unit:
					break
	else:
		# No pierce restrictions, all cells in line are affected
		affected_cells = line_cells

	return affected_cells


## Helper: Converts a direction vector to the nearest 8-direction (cardinal + diagonal).
func _get_8_direction(from_cell: Vector2, to_cell: Vector2) -> Vector2:
	var diff = to_cell - from_cell

	# Normalize to get direction
	if diff == Vector2.ZERO:
		return Vector2.ZERO

	# Get the signs
	var x_sign = sign(diff.x) if diff.x != 0 else 0
	var y_sign = sign(diff.y) if diff.y != 0 else 0

	# Determine which of the 8 directions is closest
	var abs_x = abs(diff.x)
	var abs_y = abs(diff.y)

	# Pure cardinal directions (one axis is much larger)
	if abs_x > abs_y * 2:  # Mostly horizontal
		return Vector2(x_sign, 0)
	elif abs_y > abs_x * 2:  # Mostly vertical
		return Vector2(0, y_sign)
	else:
		# Diagonal or mixed - use diagonal direction
		return Vector2(x_sign, y_sign)

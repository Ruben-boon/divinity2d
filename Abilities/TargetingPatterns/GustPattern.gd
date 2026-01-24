## Targets any cell, affects the 4 orthogonally adjacent cells (cardinal directions).
## Units on adjacent cells are pushed away from the center.
## Similar to Into the Breach artillery mechanics.
class_name GustPattern
extends TargetingPattern

@export var require_unit_at_center: bool = false  ## If true, center must have a unit
@export var affects_caster: bool = true  ## If true, can target caster's cell


func get_valid_targets(caster_cell: Vector2, caster: Unit, game_state: GameState, max_range: int, min_range: int = 0) -> Array[Vector2]:
	var valid_targets: Array[Vector2] = []

	# Get all cells in casting range (respecting min_range)
	var cells_in_range = get_cells_in_radius(caster_cell, max_range, game_state.grid, min_range)

	for cell in cells_in_range:
		# Skip caster's own cell (unless we can target self)
		if cell == caster_cell and not affects_caster:
			continue

		# Check if requires unit at center
		if require_unit_at_center:
			var unit_at_cell = game_state.get_unit_at(cell)
			if not unit_at_cell:
				continue

		valid_targets.append(cell)

	return valid_targets


func get_affected_cells(target_cell: Vector2, caster_cell: Vector2, game_state: GameState, caster: Unit = null, ability = null) -> Array[Vector2]:
	print("\n[GUST-PATTERN] get_affected_cells() called")
	print("[GUST-PATTERN]   Target (center): %s" % [target_cell])
	print("[GUST-PATTERN]   Caster: %s" % [caster_cell])

	var affected_cells: Array[Vector2] = []

	# The 4 cardinal directions (orthogonal only, no diagonals)
	var directions = [
		Vector2(0, -1),  # North
		Vector2(0, 1),   # South
		Vector2(-1, 0),  # West
		Vector2(1, 0)    # East
	]

	print("[GUST-PATTERN]   Checking 4 cardinal directions...")

	# Add all adjacent cells that are within bounds
	for i in range(directions.size()):
		var direction = directions[i]
		var adjacent_cell = target_cell + direction
		var dir_name = ["North", "South", "West", "East"][i]

		if game_state.grid.is_within_bounds(adjacent_cell):
			affected_cells.append(adjacent_cell)
			var unit = game_state.get_unit_at(adjacent_cell)
			if unit:
				print("[GUST-PATTERN]     %s (%s): %s ✓ (has unit: %s)" % [dir_name, direction, adjacent_cell, unit.unit_name])
			else:
				print("[GUST-PATTERN]     %s (%s): %s ✓ (empty)" % [dir_name, direction, adjacent_cell])
		else:
			print("[GUST-PATTERN]     %s (%s): %s ✗ (out of bounds)" % [dir_name, direction, adjacent_cell])

	print("[GUST-PATTERN]   Total affected cells: %d" % affected_cells.size())
	return affected_cells

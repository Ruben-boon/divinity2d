## Targets in a line from caster, affects all cells in that line.
## Like a laser beam or breath weapon.
class_name LinePattern
extends TargetingPattern

@export var max_line_length: int = 6  ## Maximum length of the line
@export var stops_at_first_unit: bool = false  ## If true, line stops at first unit hit
@export var pierce_count: int = -1  ## How many units can be pierced (-1 = infinite)


func get_valid_targets(caster_cell: Vector2, caster: Unit, game_state: GameState, max_range: int) -> Array[Vector2]:
	var valid_targets: Array[Vector2] = []

	# Get all cells in range
	var cells_in_range = get_cells_in_radius(caster_cell, max_range, game_state.grid)

	# Any cell in range is a valid target (we'll calculate line to it)
	for cell in cells_in_range:
		if cell != caster_cell:
			valid_targets.append(cell)

	return valid_targets


func get_affected_cells(target_cell: Vector2, caster_cell: Vector2, game_state: GameState) -> Array[Vector2]:
	var affected_cells: Array[Vector2] = []

	# Get line from caster to target
	var line_cells = get_line_cells(caster_cell, target_cell)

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

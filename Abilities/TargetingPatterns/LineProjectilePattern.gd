## Targets in straight lines (cardinal directions only) like a projectile.
## Finds the first unit hit in the line - units block further targets.
## Used for grappling hooks, laser beams, arrows, etc.
class_name LineProjectilePattern
extends TargetingPattern

@export var require_unit: bool = true  ## If true, can only target cells with units
@export var only_enemies: bool = false  ## If true, can only target enemy units
@export var only_allies: bool = false   ## If true, can only target allied units
@export var show_line_preview: bool = true  ## If true, shows the projectile path


func get_valid_targets(caster_cell: Vector2, caster: Unit, game_state: GameState, max_range: int, min_range: int = 0) -> Array[Vector2]:
	var valid_targets: Array[Vector2] = []

	# Four cardinal directions
	var directions = [
		Vector2.RIGHT,  # East
		Vector2.LEFT,   # West
		Vector2.UP,     # North
		Vector2.DOWN    # South
	]

	for direction in directions:
		# Trace line in this direction until we hit something or reach max range
		# Skip distances below min_range
		for distance in range(max(1, min_range), max_range + 1):
			var cell = caster_cell + (direction * distance)

			# Check bounds
			if not game_state.grid.is_within_bounds(cell):
				break  # Out of bounds, stop this direction

			# Check if there's a unit here
			var unit_at_cell = game_state.get_unit_at(cell)

			if unit_at_cell:
				# Found a unit - this is a potential target
				var is_valid = true

				# Check team restrictions
				if only_enemies and unit_at_cell.team == caster.team:
					is_valid = false
				if only_allies and unit_at_cell.team != caster.team:
					is_valid = false

				# Add to valid targets if passes checks
				if is_valid:
					valid_targets.append(cell)

				# Unit blocks further projectile travel - stop this direction
				break

			# If require_unit, we can only target cells with units
			# So don't add empty cells to valid targets
			# Just continue tracing to find the first unit

	return valid_targets


func get_affected_cells(target_cell: Vector2, caster_cell: Vector2, game_state: GameState, caster: Unit = null, ability = null) -> Array[Vector2]:
	# Show the projectile path from caster to target
	if show_line_preview:
		var line_cells = get_line_cells(caster_cell, target_cell)
		# Exclude the caster's cell (projectile starts from caster, doesn't hit them)
		line_cells = line_cells.filter(func(cell): return cell != caster_cell)
		return line_cells
	else:
		# Just show the target cell
		return [target_cell]


## Get the first unit hit in a line from caster toward target direction.
## Returns null if no unit is hit within range.
func get_first_unit_in_line(caster_cell: Vector2, target_cell: Vector2, caster: Unit, game_state: GameState, max_range: int) -> Unit:
	# Calculate direction (normalize to cardinal direction)
	var direction = _get_cardinal_direction(caster_cell, target_cell)

	if direction == Vector2.ZERO:
		return null  # Invalid direction

	# Trace line until we hit a unit or reach max range
	for distance in range(1, max_range + 1):
		var cell = caster_cell + (direction * distance)

		# Check bounds
		if not game_state.grid.is_within_bounds(cell):
			return null  # Out of bounds

		# Check for unit
		var unit_at_cell = game_state.get_unit_at(cell)
		if unit_at_cell:
			return unit_at_cell  # Found first unit in line

	return null  # No unit hit


## Helper: Converts a direction vector to the nearest cardinal direction.
func _get_cardinal_direction(from_cell: Vector2, to_cell: Vector2) -> Vector2:
	var diff = to_cell - from_cell

	# Determine which axis has larger magnitude
	if abs(diff.x) > abs(diff.y):
		# Horizontal direction
		return Vector2(sign(diff.x), 0)
	elif abs(diff.y) > abs(diff.x):
		# Vertical direction
		return Vector2(0, sign(diff.y))
	else:
		# Exactly diagonal or same cell - prefer horizontal
		if diff.x != 0:
			return Vector2(sign(diff.x), 0)
		elif diff.y != 0:
			return Vector2(0, sign(diff.y))
		else:
			return Vector2.ZERO  # Same cell

## Targets in straight lines (8 directions: cardinal + diagonal) like a projectile.
## Shows the full path to max range but only hits the FIRST unit in that line.
## Units block further damage but path is still visualized.
class_name DirectionalProjectilePattern
extends TargetingPattern

@export var require_unit: bool = true  ## If true, can only target cells with units
@export var only_enemies: bool = false  ## If true, can only target enemy units
@export var only_allies: bool = false   ## If true, can only target allied units
@export var show_full_path: bool = true  ## If true, shows the full path to max range (for visualization)
@export var stops_at_first_unit: bool = true  ## If true, only first unit in path is affected


func get_valid_targets(caster_cell: Vector2, caster: Unit, game_state: GameState, max_range: int) -> Array[Vector2]:
	var valid_targets: Array[Vector2] = []

	# Eight directions (4 cardinal + 4 diagonal)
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
		# Trace line in this direction up to max range
		var found_blocking_unit = false

		for distance in range(1, max_range + 1):
			var cell = caster_cell + (direction * distance)

			# Check bounds
			if not game_state.grid.is_within_bounds(cell):
				break  # Out of bounds, stop this direction

			# Check if there's a unit here
			var unit_at_cell = game_state.get_unit_at(cell)

			if unit_at_cell:
				# Check team restrictions to see if this blocks
				var blocks = false

				if only_enemies and unit_at_cell.team != caster.team:
					blocks = true  # Enemy unit blocks if we only target enemies
				elif only_allies and unit_at_cell.team == caster.team:
					blocks = true  # Ally unit blocks if we only target allies
				elif not only_enemies and not only_allies:
					blocks = true  # Any unit blocks if no restriction

				if blocks:
					# Add this cell as valid target (the blocking unit)
					if require_unit or not found_blocking_unit:
						valid_targets.append(cell)
					found_blocking_unit = true
					# Don't break - continue adding cells behind the blocking unit

			# If we don't require a unit, or if we haven't found a blocking unit yet,
			# add empty cells as valid targets
			if not require_unit and not found_blocking_unit:
				if not unit_at_cell:  # Only add if it's empty
					valid_targets.append(cell)
			elif not require_unit and found_blocking_unit:
				# Add cells beyond the blocking unit too
				if not unit_at_cell:
					valid_targets.append(cell)

	return valid_targets


func get_affected_cells(target_cell: Vector2, caster_cell: Vector2, game_state: GameState) -> Array[Vector2]:
	var affected_cells: Array[Vector2] = []
	var direction = _get_8_direction(caster_cell, target_cell)

	if direction == Vector2.ZERO:
		return []  # Invalid direction

	# Calculate max range based on target distance
	var max_range = int(caster_cell.distance_to(target_cell)) + 1

	# Build the path
	var path_cells: Array[Vector2] = []
	for distance in range(1, max_range + 1):
		var cell = caster_cell + (direction * distance)

		# Check bounds
		if not game_state.grid.is_within_bounds(cell):
			break

		path_cells.append(cell)

	# Apply pierce/blocking logic
	if stops_at_first_unit:
		# Two-phase approach: first find where the projectile stops, then build affected cells
		var first_valid_unit_cell: Vector2 = Vector2(-999, -999)  # Invalid sentinel

		# Phase 1: Find the first valid unit in the path
		for cell in path_cells:
			var unit_at_cell = game_state.get_unit_at(cell)

			if unit_at_cell:
				# Check if this unit matches our targeting restrictions
				var matches_restriction = false

				if only_enemies and unit_at_cell.team != get_caster_team(game_state):
					matches_restriction = true
				elif only_allies and unit_at_cell.team == get_caster_team(game_state):
					matches_restriction = true
				elif not only_enemies and not only_allies:
					matches_restriction = true

				if matches_restriction:
					# Found the first valid unit - mark it
					first_valid_unit_cell = cell
					break

				# If unit doesn't match restriction (e.g., ally when only_enemies=true),
				# it still blocks - stop here (but don't mark as valid target)
				if only_enemies or only_allies:
					break

		# Phase 2: Build affected cells list
		if show_full_path:
			# Show full path for visualization, but only the first unit gets hit
			for cell in path_cells:
				affected_cells.append(cell)
		else:
			# Only show up to and including the first valid unit
			for cell in path_cells:
				affected_cells.append(cell)
				if cell == first_valid_unit_cell:
					break

		# IMPORTANT: For damage application, we need to ensure only the first unit is in affected_cells
		# If show_full_path is true, we added all cells, but Ability.gd will only damage units
		# However, we need to be more explicit - let's only keep the first valid unit cell
		if first_valid_unit_cell != Vector2(-999, -999):
			# Filter: keep only empty cells (for visualization) and the first valid unit
			var filtered_cells: Array[Vector2] = []
			for cell in affected_cells:
				var unit_at_cell = game_state.get_unit_at(cell)
				if not unit_at_cell:
					# Empty cell - keep for visualization
					filtered_cells.append(cell)
				elif cell == first_valid_unit_cell:
					# This is the first valid unit - keep it
					filtered_cells.append(cell)
				# Else: this is a unit beyond the first - skip it
			affected_cells = filtered_cells
	else:
		# No blocking - all cells in path are affected
		affected_cells = path_cells

	return affected_cells


## Helper to get the caster's team from game state.
func get_caster_team(game_state: GameState) -> Unit.Team:
	# Assume the caster is in the game state - find first player unit as reference
	for unit in game_state.all_units:
		if unit.team == Unit.Team.PLAYER:
			return Unit.Team.PLAYER
	# Fallback to enemy team if no player found
	return Unit.Team.ENEMY


## Get the first unit hit in a line from caster toward target direction.
## Returns null if no unit is hit within range.
func get_first_unit_in_line(caster_cell: Vector2, target_cell: Vector2, caster: Unit, game_state: GameState, max_range: int) -> Unit:
	# Calculate direction (8-directional)
	var direction = _get_8_direction(caster_cell, target_cell)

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

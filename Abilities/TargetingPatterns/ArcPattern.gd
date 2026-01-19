## Arc pattern for swipe attacks.
## Targets cells in a 3-cell arc in front of the caster based on direction.
## Direction is determined by the target cell selected relative to caster.
class_name ArcPattern
extends TargetingPattern


## Width of the arc (how many cells wide). Default is 3 for a swipe.
@export var arc_width: int = 3

## Range in front of caster (1 = adjacent, 2 = one cell away, etc.).
@export var arc_range: int = 1

## Whether to require at least one unit in the arc.
@export var require_unit: bool = false

## Only affect enemy units.
@export var only_enemies: bool = true

## Only affect ally units.
@export var only_allies: bool = false


## Returns cells in range where the player can target to trigger the arc.
## For arc attacks, we allow targeting in any of the 4 cardinal directions.
func get_valid_targets(caster_cell: Vector2, caster: Unit, game_state: GameState, max_range: int) -> Array[Vector2]:
	var valid_cells: Array[Vector2] = []

	# Arc attacks target a direction, so we return the 4 cardinal direction cells
	var directions = [
		Vector2.RIGHT,   # East
		Vector2.LEFT,    # West
		Vector2.DOWN,    # South
		Vector2.UP       # North
	]

	for direction in directions:
		var target_cell = caster_cell + (direction * arc_range)
		if game_state.grid.is_within_bounds(target_cell):
			valid_cells.append(target_cell)

	return valid_cells


## Returns all cells affected by the arc attack in the direction of the target.
## Creates a 3-cell arc perpendicular to the direction faced.
func get_affected_cells(target_cell: Vector2, caster_cell: Vector2, game_state: GameState) -> Array[Vector2]:
	var affected: Array[Vector2] = []

	# Determine direction from caster to target
	var direction = (target_cell - caster_cell).normalized()

	# Get the arc cells based on direction
	var arc_cells = _get_arc_cells_for_direction(caster_cell, direction, game_state.grid)

	# Filter based on unit requirements
	for cell in arc_cells:
		if not game_state.grid.is_within_bounds(cell):
			continue

		var unit_at_cell = game_state.get_unit_at(cell)

		# Check unit requirements
		if require_unit and unit_at_cell == null:
			continue

		if unit_at_cell != null:
			if only_enemies and unit_at_cell.team == Unit.Team.PLAYER:
				affected.append(cell)
			elif only_allies and unit_at_cell.team == Unit.Team.ENEMY:
				affected.append(cell)
			elif not only_enemies and not only_allies:
				affected.append(cell)
		else:
			# No unit at cell, include if we don't require units
			if not require_unit:
				affected.append(cell)

	return affected


## Generates arc cells based on direction faced.
## For a 3-wide arc at range 1, creates cells perpendicular to direction.
func _get_arc_cells_for_direction(caster_cell: Vector2, direction: Vector2, grid: Grid) -> Array[Vector2]:
	var cells: Array[Vector2] = []

	# Determine which direction we're facing
	var is_horizontal = abs(direction.x) > abs(direction.y)

	if is_horizontal:
		# Facing LEFT or RIGHT - arc is vertical
		var forward_x = caster_cell.x + (direction.x * arc_range)
		var center_y = caster_cell.y

		# Create vertical arc (3 cells tall by default)
		for offset in range(-(arc_width / 2), (arc_width / 2) + 1):
			var cell = Vector2(forward_x, center_y + offset)
			if grid.is_within_bounds(cell):
				cells.append(cell)
	else:
		# Facing UP or DOWN - arc is horizontal
		var center_x = caster_cell.x
		var forward_y = caster_cell.y + (direction.y * arc_range)

		# Create horizontal arc (3 cells wide by default)
		for offset in range(-(arc_width / 2), (arc_width / 2) + 1):
			var cell = Vector2(center_x + offset, forward_y)
			if grid.is_within_bounds(cell):
				cells.append(cell)

	return cells

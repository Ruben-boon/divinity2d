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
func get_valid_targets(caster_cell: Vector2, caster: Unit, game_state: GameState, max_range: int, min_range: int = 0) -> Array[Vector2]:
	print("  [ArcPattern] Getting valid targets for caster at %s" % caster_cell)
	print("  [ArcPattern] Range: %d-%d, Arc range: %d, Arc width: %d" % [min_range, max_range, arc_range, arc_width])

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

		# Check if arc_range is within min/max range
		if arc_range < min_range or arc_range > max_range:
			print("  [ArcPattern]   Direction %s -> cell %s ❌ arc_range %d outside range %d-%d" % [direction, target_cell, arc_range, min_range, max_range])
			continue

		if game_state.grid.is_within_bounds(target_cell):
			valid_cells.append(target_cell)
			print("  [ArcPattern]   Direction %s -> cell %s ✅" % [direction, target_cell])
		else:
			print("  [ArcPattern]   Direction %s -> cell %s ❌ out of bounds" % [direction, target_cell])

	print("  [ArcPattern] Total valid target cells: %d" % valid_cells.size())
	return valid_cells


## Returns all cells affected by the arc attack in the direction of the target.
## Creates a 3-cell arc perpendicular to the direction faced.
func get_affected_cells(target_cell: Vector2, caster_cell: Vector2, game_state: GameState, caster: Unit = null, ability = null) -> Array[Vector2]:
	print("  [ArcPattern] Getting affected cells for target %s from caster %s" % [target_cell, caster_cell])

	var affected: Array[Vector2] = []

	# Determine direction from caster to target
	var direction = (target_cell - caster_cell).normalized()
	print("  [ArcPattern] Direction: %s" % direction)

	# Get the arc cells based on direction
	var arc_cells = _get_arc_cells_for_direction(caster_cell, direction, game_state.grid)
	print("  [ArcPattern] Arc cells generated: %s (%d total)" % [arc_cells, arc_cells.size()])
	print("  [ArcPattern] Filters: require_unit=%s, only_enemies=%s, only_allies=%s" % [require_unit, only_enemies, only_allies])

	# Filter based on unit requirements
	for cell in arc_cells:
		if not game_state.grid.is_within_bounds(cell):
			print("  [ArcPattern]   Cell %s: ❌ out of bounds" % cell)
			continue

		var unit_at_cell = game_state.get_unit_at(cell)
		var unit_name = unit_at_cell.unit_name if unit_at_cell else "none"
		var unit_team = ("PLAYER" if unit_at_cell.team == Unit.Team.PLAYER else "ENEMY") if unit_at_cell else "N/A"

		# Check unit requirements
		if require_unit and unit_at_cell == null:
			print("  [ArcPattern]   Cell %s: ❌ no unit (required)" % cell)
			continue

		if unit_at_cell != null:
			if only_enemies and unit_at_cell.team == Unit.Team.PLAYER:
				affected.append(cell)
				print("  [ArcPattern]   Cell %s: ✅ enemy player unit '%s' (team: %s)" % [cell, unit_name, unit_team])
			elif only_allies and unit_at_cell.team == Unit.Team.ENEMY:
				affected.append(cell)
				print("  [ArcPattern]   Cell %s: ✅ ally enemy unit '%s' (team: %s)" % [cell, unit_name, unit_team])
			elif not only_enemies and not only_allies:
				affected.append(cell)
				print("  [ArcPattern]   Cell %s: ✅ any unit '%s' (team: %s)" % [cell, unit_name, unit_team])
			else:
				print("  [ArcPattern]   Cell %s: ❌ wrong team - unit '%s' (team: %s)" % [cell, unit_name, unit_team])
		else:
			# No unit at cell, include if we don't require units
			if not require_unit:
				affected.append(cell)
				print("  [ArcPattern]   Cell %s: ✅ empty cell (allowed)" % cell)
			else:
				print("  [ArcPattern]   Cell %s: ❌ empty cell (unit required)" % cell)

	print("  [ArcPattern] Final affected cells: %s (%d total)" % [affected, affected.size()])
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

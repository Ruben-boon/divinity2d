## Targets a single cell within range.
## Most basic targeting pattern - one cell, one target.
class_name SingleTargetPattern
extends TargetingPattern

## Restricts which directions away from the caster are targetable.
## ANY = every in-range cell. DIAGONAL = only the 4 diagonal lines (|dx| == |dy|).
## ORTHOGONAL = only the 4 cardinal lines (dx == 0 or dy == 0).
enum AllowedDirections { ANY, DIAGONAL, ORTHOGONAL }

@export var require_unit: bool = false  ## If true, can only target cells with units
@export var only_enemies: bool = false  ## If true, can only target enemy units
@export var only_allies: bool = false   ## If true, can only target allied units
@export var check_line_of_sight: bool = false  ## If true, cannot target units behind other units
@export var allowed_directions: AllowedDirections = AllowedDirections.ANY  ## Restricts targeting to diagonal/orthogonal lines from the caster


func get_valid_targets(caster_cell: Vector2, caster: Unit, game_state: GameState, max_range: int, min_range: int = 0) -> Array[Vector2]:
	print("  [SingleTargetPattern] Getting valid targets for caster at %s" % caster_cell)
	print("  [SingleTargetPattern] Range: %d-%d" % [min_range, max_range])
	print("  [SingleTargetPattern] Filters: require_unit=%s, only_enemies=%s, only_allies=%s, check_los=%s" % [require_unit, only_enemies, only_allies, check_line_of_sight])

	var valid_targets: Array[Vector2] = []

	# Get all cells in range (respecting min_range creates a donut shape)
	var cells_in_range = get_cells_in_radius(caster_cell, max_range, game_state.grid, min_range)
	print("  [SingleTargetPattern] Cells in radius: %d" % cells_in_range.size())

	for cell in cells_in_range:
		# Skip caster's own cell
		if cell == caster_cell:
			continue

		# Check line of sight if enabled
		if check_line_of_sight:
			if _is_blocked_by_unit(caster_cell, cell, game_state):
				print("  [SingleTargetPattern]   Cell %s: ❌ blocked by unit" % cell)
				continue

		# Restrict to allowed directions (diagonal / orthogonal) from the caster.
		if not _is_direction_allowed(caster_cell, cell):
			continue

		# NOTE: require_unit / only_enemies / only_allies are intentionally ignored.
		# Any cell within range is targetable (empty, friendly, enemy, water, etc).
		valid_targets.append(cell)

	print("  [SingleTargetPattern] Total valid targets: %d" % valid_targets.size())
	return valid_targets


## Helper: Returns true if the line from caster to cell satisfies the direction
## restriction. ANY always passes; DIAGONAL requires |dx| == |dy|; ORTHOGONAL
## requires the cell to share a row or column with the caster.
func _is_direction_allowed(caster_cell: Vector2, cell: Vector2) -> bool:
	match allowed_directions:
		AllowedDirections.DIAGONAL:
			return abs(cell.x - caster_cell.x) == abs(cell.y - caster_cell.y)
		AllowedDirections.ORTHOGONAL:
			return cell.x == caster_cell.x or cell.y == caster_cell.y
		_:
			return true


## Helper: Checks if there's a unit blocking the line of sight from 'from_cell' to 'to_cell'.
## Returns true if any unit is in the way (excluding the target cell itself).
func _is_blocked_by_unit(from_cell: Vector2, to_cell: Vector2, game_state: GameState) -> bool:
	# Get all cells in the line from caster to target
	var line_cells = get_line_cells(from_cell, to_cell)

	# Check each cell in the line (except first and last)
	# First cell is caster, last cell is target - we only care about cells in between
	for i in range(1, line_cells.size() - 1):
		var cell = line_cells[i]
		if game_state.get_unit_at(cell) != null:
			return true  # Found a blocking unit

	return false  # No units blocking


func get_affected_cells(target_cell: Vector2, caster_cell: Vector2, game_state: GameState, caster: Unit = null, ability = null) -> Array[Vector2]:
	print("  [SingleTargetPattern] Getting affected cells for target %s" % target_cell)
	# Single target only affects the targeted cell (no AoE modifiers apply)
	print("  [SingleTargetPattern] Affected cells: [%s]" % target_cell)
	return [target_cell]

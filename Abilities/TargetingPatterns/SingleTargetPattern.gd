## Targets a single cell within range.
## Most basic targeting pattern - one cell, one target.
class_name SingleTargetPattern
extends TargetingPattern

@export var require_unit: bool = false  ## If true, can only target cells with units
@export var only_enemies: bool = false  ## If true, can only target enemy units
@export var only_allies: bool = false   ## If true, can only target allied units
@export var check_line_of_sight: bool = false  ## If true, cannot target units behind other units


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

		# Check if requires unit
		if require_unit:
			var unit_at_cell = game_state.get_unit_at(cell)
			if not unit_at_cell:
				continue

			var unit_team = "PLAYER" if unit_at_cell.team == Unit.Team.PLAYER else "ENEMY"
			var caster_team = "PLAYER" if caster.team == Unit.Team.PLAYER else "ENEMY"

			# Check team restrictions
			if only_enemies and unit_at_cell.team == caster.team:
				print("  [SingleTargetPattern]   Cell %s: ❌ same team - %s (caster: %s)" % [cell, unit_team, caster_team])
				continue
			if only_allies and unit_at_cell.team != caster.team:
				print("  [SingleTargetPattern]   Cell %s: ❌ different team - %s (caster: %s)" % [cell, unit_team, caster_team])
				continue

			print("  [SingleTargetPattern]   Cell %s: ✅ unit '%s' (team: %s)" % [cell, unit_at_cell.unit_name, unit_team])

		valid_targets.append(cell)

	print("  [SingleTargetPattern] Total valid targets: %d" % valid_targets.size())
	return valid_targets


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

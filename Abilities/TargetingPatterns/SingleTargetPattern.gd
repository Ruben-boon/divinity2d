## Targets a single cell within range.
## Most basic targeting pattern - one cell, one target.
class_name SingleTargetPattern
extends TargetingPattern

@export var require_unit: bool = false  ## If true, can only target cells with units
@export var only_enemies: bool = false  ## If true, can only target enemy units
@export var only_allies: bool = false   ## If true, can only target allied units


func get_valid_targets(caster_cell: Vector2, caster: Unit, game_state: GameState, max_range: int) -> Array[Vector2]:
	print("  [SingleTargetPattern] Getting valid targets for caster at %s" % caster_cell)
	print("  [SingleTargetPattern] Max range: %d" % max_range)
	print("  [SingleTargetPattern] Filters: require_unit=%s, only_enemies=%s, only_allies=%s" % [require_unit, only_enemies, only_allies])

	var valid_targets: Array[Vector2] = []

	# Get all cells in range
	var cells_in_range = get_cells_in_radius(caster_cell, max_range, game_state.grid)
	print("  [SingleTargetPattern] Cells in radius: %d" % cells_in_range.size())

	for cell in cells_in_range:
		# Skip caster's own cell
		if cell == caster_cell:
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


func get_affected_cells(target_cell: Vector2, caster_cell: Vector2, game_state: GameState) -> Array[Vector2]:
	print("  [SingleTargetPattern] Getting affected cells for target %s" % target_cell)
	# Single target only affects the targeted cell
	print("  [SingleTargetPattern] Affected cells: [%s]" % target_cell)
	return [target_cell]

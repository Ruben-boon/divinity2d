## Targets a single cell within range.
## Most basic targeting pattern - one cell, one target.
class_name SingleTargetPattern
extends TargetingPattern

@export var require_unit: bool = false  ## If true, can only target cells with units
@export var only_enemies: bool = false  ## If true, can only target enemy units
@export var only_allies: bool = false   ## If true, can only target allied units


func get_valid_targets(caster_cell: Vector2, caster: Unit, game_state: GameState, max_range: int) -> Array[Vector2]:
	var valid_targets: Array[Vector2] = []

	# Get all cells in range
	var cells_in_range = get_cells_in_radius(caster_cell, max_range, game_state.grid)

	for cell in cells_in_range:
		# Skip caster's own cell
		if cell == caster_cell:
			continue

		# Check if requires unit
		if require_unit:
			var unit_at_cell = game_state.get_unit_at(cell)
			if not unit_at_cell:
				continue

			# Check team restrictions
			if only_enemies and unit_at_cell.team == caster.team:
				continue
			if only_allies and unit_at_cell.team != caster.team:
				continue

		valid_targets.append(cell)

	return valid_targets


func get_affected_cells(target_cell: Vector2, caster_cell: Vector2, game_state: GameState) -> Array[Vector2]:
	# Single target only affects the targeted cell
	return [target_cell]

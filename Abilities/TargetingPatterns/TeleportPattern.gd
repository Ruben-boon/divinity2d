## Targets empty cells for teleport/movement abilities.
## Returns positions (movement-based targeting).
class_name TeleportPattern
extends TargetingPattern

@export var require_empty: bool = true  ## If true, can only target empty cells
@export var ignores_line_of_sight: bool = true  ## Teleports ignore LOS
@export var ignores_blocking_units: bool = true  ## Teleports ignore blocking


func returns_positions() -> bool:
	return true  # This is a position-based pattern (movement)


func get_valid_targets(caster_cell: Vector2, caster: Unit, game_state: GameState, max_range: int, min_range: int = 0) -> Array[Vector2]:
	var valid_targets: Array[Vector2] = []

	# Get all cells in range (respecting min_range for teleport distance restrictions)
	var cells_in_range = get_cells_in_radius(caster_cell, max_range, game_state.grid, min_range)

	for cell in cells_in_range:
		# Skip caster's own cell
		if cell == caster_cell:
			continue

		# Check if requires empty cell
		if require_empty:
			if game_state.is_cell_occupied(cell):
				continue

		valid_targets.append(cell)

	return valid_targets


func get_affected_cells(target_cell: Vector2, caster_cell: Vector2, game_state: GameState, caster: Unit = null, ability = null) -> Array[Vector2]:
	# Teleport affects only the destination (no damage/effects during travel)
	return [target_cell]

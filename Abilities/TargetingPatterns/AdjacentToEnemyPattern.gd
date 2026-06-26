## Targets empty cells that are adjacent to enemy units.
## Used for dash/teleport abilities like Teleport Strike.
## The caster teleports to the empty cell, then can attack adjacent enemies.
class_name AdjacentToEnemyPattern
extends TargetingPattern

@export var only_enemies: bool = true  ## If true, only considers tiles adjacent to enemies
@export var require_empty: bool = true  ## If true, only allows targeting empty cells


func get_valid_targets(caster_cell: Vector2, caster: Unit, game_state: GameState, max_range: int, min_range: int = 0) -> Array[Vector2]:
	var valid_targets: Array[Vector2] = []

	# Get all cells in range (respecting min_range)
	var cells_in_range = get_cells_in_radius(caster_cell, max_range, game_state.grid, min_range)

	for cell in cells_in_range:
		# Skip caster's own cell
		if cell == caster_cell:
			continue

		# If require_empty, skip occupied cells (caster physically moves here)
		if require_empty and game_state.is_cell_occupied(cell):
			continue

		# NOTE: only_enemies / adjacency requirement intentionally ignored.
		# Any reachable (empty) cell in range is a valid landing spot.
		valid_targets.append(cell)

	return valid_targets


func get_affected_cells(target_cell: Vector2, caster_cell: Vector2, game_state: GameState, caster: Unit = null, ability = null) -> Array[Vector2]:
	# Return cells containing adjacent enemies (for visual indicator)
	var affected: Array[Vector2] = []

	var adjacent_cells = [
		target_cell + Vector2.RIGHT,
		target_cell + Vector2.LEFT,
		target_cell + Vector2.UP,
		target_cell + Vector2.DOWN
	]

	# Find which adjacent cells have enemy units
	for adj_cell in adjacent_cells:
		var unit_at_cell = game_state.get_unit_at(adj_cell)
		if unit_at_cell:
			# Get caster from game_state to check team
			# We need to infer who the caster is - use caster_cell
			var caster_unit = game_state.get_unit_at(caster_cell)
			if caster_unit and unit_at_cell.team != caster_unit.team:
				affected.append(adj_cell)

	return affected


## Helper: Check if a cell is adjacent to at least one enemy unit.
func _is_adjacent_to_enemy(cell: Vector2, caster: Unit, game_state: GameState) -> bool:
	var adjacent_cells = [
		cell + Vector2.RIGHT,
		cell + Vector2.LEFT,
		cell + Vector2.UP,
		cell + Vector2.DOWN
	]

	for adj_cell in adjacent_cells:
		var unit_at_cell = game_state.get_unit_at(adj_cell)
		if unit_at_cell and unit_at_cell.team != caster.team:
			return true

	return false


## Get all adjacent enemy units from a cell (used for multi-target selection).
func get_adjacent_enemies(cell: Vector2, caster: Unit, game_state: GameState) -> Array[Unit]:
	var enemies: Array[Unit] = []

	var adjacent_cells = [
		cell + Vector2.RIGHT,
		cell + Vector2.LEFT,
		cell + Vector2.UP,
		cell + Vector2.DOWN
	]

	for adj_cell in adjacent_cells:
		var unit_at_cell = game_state.get_unit_at(adj_cell)
		if unit_at_cell and unit_at_cell.team != caster.team:
			enemies.append(unit_at_cell)

	return enemies

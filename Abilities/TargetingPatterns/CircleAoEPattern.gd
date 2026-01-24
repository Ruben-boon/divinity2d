## Targets a cell, affects all cells in a circular radius around it.
## Classic AoE fireball-style targeting.
class_name CircleAoEPattern
extends TargetingPattern

@export var aoe_radius: int = 1  ## Radius of the area of effect (Manhattan distance)
@export var require_unit_at_center: bool = false  ## If true, center must have a unit
@export var only_enemies: bool = false  ## If true, can only target cells with enemies
@export var affects_caster: bool = false  ## If true, can affect the caster


func get_valid_targets(caster_cell: Vector2, caster: Unit, game_state: GameState, max_range: int, min_range: int = 0) -> Array[Vector2]:
	var valid_targets: Array[Vector2] = []

	# Get all cells in casting range (respecting min_range creates a donut shape)
	var cells_in_range = get_cells_in_radius(caster_cell, max_range, game_state.grid, min_range)

	for cell in cells_in_range:
		# Skip caster's own cell (unless we can target self)
		if cell == caster_cell and not affects_caster:
			continue

		# Check if requires unit at center
		if require_unit_at_center:
			var unit_at_cell = game_state.get_unit_at(cell)
			if not unit_at_cell:
				continue

			# Check team restrictions
			if only_enemies and unit_at_cell.team == caster.team:
				continue

		valid_targets.append(cell)

	return valid_targets


func get_affected_cells(target_cell: Vector2, caster_cell: Vector2, game_state: GameState, caster: Unit = null, ability = null) -> Array[Vector2]:
	# Query effective AoE radius (relics can modify this!)
	var effective_radius = aoe_radius

	if caster and ability:
		var context = {
			"owner": caster,
			"ability": ability,
			"ability_tags": ability.tags if "tags" in ability else []
		}

		effective_radius = int(ModifierSystem.query_value(
			ModifierQuery.Type.ABILITY_AOE_SIZE,
			float(aoe_radius),
			context
		))

	# Return all cells in effective radius around target
	var affected_cells = get_cells_in_radius(target_cell, effective_radius, game_state.grid)

	# Optionally exclude caster
	if not affects_caster and caster_cell in affected_cells:
		affected_cells.erase(caster_cell)

	return affected_cells

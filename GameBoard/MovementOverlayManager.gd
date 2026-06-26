## Manages movement overlay visualization with accurate pathfinding-based reachable tiles.
## Replaces the old flood-fill approach with actual A* pathfinding to show only truly reachable cells.
## Supports different visual modes: movement, ability targeting, AoE preview.
class_name MovementOverlayManager
extends Node

## Overlay visual modes
enum OverlayMode {
	NONE,              # No overlay
	MOVEMENT,          # Blue - shows walkable cells with AP costs
	ABILITY_TARGET,    # Yellow - shows valid ability targets
	AOE_PREVIEW,       # Orange - shows AoE effect area
	FRIENDLY_TARGET,   # Green - shows friendly target cells (healing, buffs)
	ABILITY_RANGE,     # White - shows all cells within ability range
}

## References
var grid: Resource = null
var unit_overlay: TileMapLayer = null
var terrain_layer: TerrainLayer = null

## Current state
var current_mode: OverlayMode = OverlayMode.NONE
var reachable_cells: Dictionary = {}  # Vector2 -> int (AP cost to reach)
var displayed_cells: Array[Vector2] = []


## Initializes the manager with references to grid and overlay.
func initialize(p_grid: Resource, p_unit_overlay: TileMapLayer, p_terrain_layer: TerrainLayer = null) -> void:
	grid = p_grid
	unit_overlay = p_unit_overlay
	terrain_layer = p_terrain_layer


## Shows movement overlay with AP costs using pathfinding-based reachable tiles.
## Only shows tiles that are ACTUALLY reachable via pathfinding.
func show_movement(unit: Unit, max_ap: int, obstacles: Array[Vector2]) -> Array[Vector2]:
	clear()
	current_mode = OverlayMode.MOVEMENT

	# Calculate reachable cells using pathfinding
	reachable_cells = _calculate_reachable_cells_pathfinding(unit.cell, max_ap, obstacles)

	# Draw overlay with AP costs - convert keys to typed array
	displayed_cells.clear()
	for cell in reachable_cells.keys():
		displayed_cells.append(cell as Vector2)

	unit_overlay.draw_with_costs(displayed_cells, reachable_cells, OverlayMode.MOVEMENT)

	return displayed_cells


## Shows ability targeting overlay (valid target cells).
func show_ability_targets(target_cells: Array[Vector2]) -> void:
	clear()
	current_mode = OverlayMode.ABILITY_TARGET

	# No AP costs for ability targets, just highlight valid cells
	displayed_cells.clear()
	displayed_cells.append_array(target_cells)

	var costs_dict = {}
	for cell in target_cells:
		costs_dict[cell] = 0  # No cost shown for ability targets

	unit_overlay.draw_with_costs(displayed_cells, costs_dict, OverlayMode.ABILITY_TARGET)


## Shows ability range overlay (white) - all cells within ability range.
## @param min_range: Minimum range required (creates donut shape if > 0)
func show_ability_range(caster_cell: Vector2, range: int, min_range: int = 0) -> Array[Vector2]:
	clear()
	current_mode = OverlayMode.ABILITY_RANGE

	# Calculate all cells within range (Manhattan distance)
	var range_cells: Array[Vector2] = []

	if not grid:
		return range_cells

	# Check all cells within the bounding box of the range
	for x in range(-range, range + 1):
		for y in range(-range, range + 1):
			var cell = caster_cell + Vector2(x, y)

			# Check if cell is within grid bounds
			if not grid.is_within_bounds(cell):
				continue

			# Check if cell is within Manhattan distance range (supports min_range for donut shapes)
			var distance = abs(x) + abs(y)
			if distance >= min_range and distance <= range and distance > 0:  # Exclude caster's own cell
				range_cells.append(cell)

	# Draw the range overlay
	displayed_cells.clear()
	displayed_cells.append_array(range_cells)

	var costs_dict = {}
	for cell in range_cells:
		costs_dict[cell] = 0  # No cost shown for range indicators

	unit_overlay.draw_with_costs(displayed_cells, costs_dict, OverlayMode.ABILITY_RANGE)

	return range_cells


## Shows ability range (white) with target markers on valid targets.
## @param game_state: GameState for checking unit teams for marker colors
## @param min_range: Minimum range required (creates donut shape if > 0)
func show_ability_range_with_targets(caster_cell: Vector2, range: int, target_cells: Array[Vector2], game_state = null, min_range: int = 0) -> void:
	clear()
	current_mode = OverlayMode.ABILITY_RANGE

	# Calculate all cells within range (Manhattan distance)
	var range_cells: Array[Vector2] = []

	if not grid:
		return

	# Check all cells within the bounding box of the range
	for x in range(-range, range + 1):
		for y in range(-range, range + 1):
			var cell = caster_cell + Vector2(x, y)

			# Check if cell is within grid bounds
			if not grid.is_within_bounds(cell):
				continue

			# Check if cell is within Manhattan distance range (supports min_range for donut shapes)
			var distance = abs(x) + abs(y)
			if distance >= min_range and distance <= range and distance > 0:  # Exclude caster's own cell
				range_cells.append(cell)

	# Draw range (white) with target markers
	unit_overlay.draw_ability_range_with_targets(range_cells, target_cells, game_state)

	# Store displayed cells for reference
	displayed_cells.clear()
	displayed_cells.append_array(range_cells)


## Shows AoE preview with range circle (white) and target markers.
## @param game_state: GameState for checking unit teams for marker colors
func show_aoe_preview_with_range(caster_cell: Vector2, range: int, target_cells: Array[Vector2], aoe_cells: Array[Vector2], game_state = null) -> void:
	clear()
	current_mode = OverlayMode.AOE_PREVIEW

	# Calculate all cells within range (Manhattan distance)
	var range_cells: Array[Vector2] = []

	if grid:
		for x in range(-range, range + 1):
			for y in range(-range, range + 1):
				var cell = caster_cell + Vector2(x, y)

				# Check if cell is within grid bounds
				if not grid.is_within_bounds(cell):
					continue

				# Check if cell is within Manhattan distance range
				var distance = abs(x) + abs(y)
				if distance <= range and distance > 0:  # Exclude caster's own cell
					range_cells.append(cell)

	# Draw range (white) with target markers
	unit_overlay.draw_aoe_with_range_and_targets(range_cells, target_cells, aoe_cells, game_state)

	# Store displayed cells for reference
	displayed_cells.clear()
	displayed_cells.append_array(range_cells)


## Shows AoE preview overlay (combined targeting + affected area).
## Legacy function - prefer show_aoe_preview_with_range for full range visualization.
func show_aoe_preview(target_cells: Array[Vector2], aoe_cells: Array[Vector2]) -> void:
	clear()
	current_mode = OverlayMode.AOE_PREVIEW

	# Draw valid targets in yellow first
	displayed_cells.clear()
	displayed_cells.append_array(target_cells)

	var costs_dict = {}
	for cell in target_cells:
		costs_dict[cell] = 0

	# Draw the AoE affected area (separate draw call with different color)
	unit_overlay.draw_aoe_with_targets(target_cells, aoe_cells)


## Clears the overlay.
func clear() -> void:
	current_mode = OverlayMode.NONE
	reachable_cells.clear()
	displayed_cells.clear()
	if unit_overlay:
		unit_overlay.clear_overlay()


## Calculates reachable cells using pathfinding (not flood-fill).
## Returns dictionary of Vector2 -> int (cell -> AP cost to reach that cell).
func _calculate_reachable_cells_pathfinding(start_cell: Vector2, max_ap: int, obstacles: Array[Vector2]) -> Dictionary:
	var reachable: Dictionary = {}

	if not grid:
		return reachable

	# BFS/Dijkstra to find all reachable cells with their costs
	var to_visit: Array = [{"cell": start_cell, "cost": 0}]
	var visited: Dictionary = {start_cell: 0}  # cell -> cost to reach

	while not to_visit.is_empty():
		var current = to_visit.pop_front()
		var current_cell: Vector2 = current["cell"]
		var current_cost: int = current["cost"]

		# Explore neighbors
		for direction in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
			var neighbor = current_cell + direction

			# Check bounds
			if not grid.is_within_bounds(neighbor):
				continue

			# Check obstacles (occupied cells, walls)
			if neighbor in obstacles:
				continue

			# Calculate cost to reach neighbor. Terrain may raise this (e.g. oil
			# slows). Walls/water are passed in via obstacles and skipped above.
			var move_cost = terrain_layer.get_movement_cost(neighbor) if terrain_layer else 1
			var new_cost = current_cost + move_cost

			# Skip if too expensive or already visited with cheaper path
			if new_cost > max_ap:
				continue

			if neighbor in visited and visited[neighbor] <= new_cost:
				continue

			# Mark as reachable
			visited[neighbor] = new_cost
			reachable[neighbor] = new_cost

			# Queue for exploration
			to_visit.append({"cell": neighbor, "cost": new_cost})

	# Remove starting cell from reachable (unit is already there)
	reachable.erase(start_cell)

	return reachable


## Gets the AP cost to reach a specific cell (returns -1 if unreachable).
func get_ap_cost(cell: Vector2) -> int:
	if cell in reachable_cells:
		return reachable_cells[cell]
	return -1


## Checks if a cell is currently displayed in the overlay.
func is_cell_displayed(cell: Vector2) -> bool:
	return cell in displayed_cells

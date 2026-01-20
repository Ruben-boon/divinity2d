## Query interface for inspecting the game world.
## Provides decoupled access to units, tiles, and spatial relationships.
## Used by AI, relics, and abilities to make decisions without direct GameBoard reference.
class_name WorldQuery
extends RefCounted

## Reference to the game world (set by GameBoard on initialization)
static var world: Node = null


## Gets the unit at a specific cell (null if empty).
static func get_unit_at(cell: Vector2) -> Unit:
	if not world or not world.has_method("get_unit_at_cell"):
		return null
	return world.get_unit_at_cell(cell)


## Gets all units currently in the game.
static func get_all_units() -> Array[Unit]:
	if not world or not world.has_method("get_all_units"):
		return []
	return world.get_all_units()


## Gets all units on a specific team.
static func get_units_by_team(team: int) -> Array[Unit]:
	var result: Array[Unit] = []
	for unit in get_all_units():
		if unit.team == team:
			result.append(unit)
	return result


## Gets all allies of a unit (same team, excluding self).
static func get_allies_of(unit: Unit) -> Array[Unit]:
	var result: Array[Unit] = []
	for u in get_all_units():
		if u.team == unit.team and u != unit:
			result.append(u)
	return result


## Gets all enemies of a unit (opposite team).
static func get_enemies_of(unit: Unit) -> Array[Unit]:
	var result: Array[Unit] = []
	for u in get_all_units():
		if u.team != unit.team:
			result.append(u)
	return result


## Gets units within a radius (Manhattan distance).
static func get_units_in_radius(center: Vector2, radius: int) -> Array[Unit]:
	var result: Array[Unit] = []
	for unit in get_all_units():
		var dist = get_distance(center, unit.cell)
		if dist <= radius:
			result.append(unit)
	return result


## Counts nearby allies (within radius, excluding self).
static func count_nearby_allies(unit: Unit, radius: int) -> int:
	var count = 0
	for ally in get_allies_of(unit):
		if get_distance(unit.cell, ally.cell) <= radius:
			count += 1
	return count


## Counts nearby enemies (within radius).
static func count_nearby_enemies(unit: Unit, radius: int) -> int:
	var count = 0
	for enemy in get_enemies_of(unit):
		if get_distance(unit.cell, enemy.cell) <= radius:
			count += 1
	return count


## Finds the nearest unit from a list of candidates.
static func find_nearest_unit(from: Vector2, candidates: Array[Unit]) -> Unit:
	if candidates.is_empty():
		return null

	var nearest: Unit = candidates[0]
	var min_dist = get_distance(from, nearest.cell)

	for unit in candidates:
		var dist = get_distance(from, unit.cell)
		if dist < min_dist:
			min_dist = dist
			nearest = unit

	return nearest


## Gets Manhattan distance between two cells.
static func get_distance(from: Vector2, to: Vector2) -> int:
	return int(abs(to.x - from.x) + abs(to.y - from.y))


## Checks if a cell is occupied by any unit.
static func is_cell_occupied(cell: Vector2) -> bool:
	return get_unit_at(cell) != null


## Checks if a cell is within grid bounds.
static func is_within_bounds(cell: Vector2) -> bool:
	if not world or not world.has_method("is_within_bounds"):
		return false
	return world.is_within_bounds(cell)


## Gets the tile at a specific cell (if tile system exists).
static func get_tile_at(cell: Vector2) -> Variant:
	if not world or not world.has_method("get_tile_at"):
		return null
	return world.get_tile_at(cell)


## Checks if a unit is standing on a tile with a specific tag.
static func is_on_tile_type(unit: Unit, tile_tag: String) -> bool:
	var tile = get_tile_at(unit.cell)
	if not tile:
		return false
	if tile.has_method("has_tag"):
		return tile.has_tag(tile_tag)
	return false


## Gets all units in a list of cells.
static func get_units_at_cells(cells: Array[Vector2]) -> Array[Unit]:
	var result: Array[Unit] = []
	for cell in cells:
		var unit = get_unit_at(cell)
		if unit:
			result.append(unit)
	return result


## Checks if there's line of sight between two cells (no units blocking).
static func has_line_of_sight(from: Vector2, to: Vector2) -> bool:
	# Simple implementation - can be enhanced with raycasting
	var path = _get_line_cells(from, to)

	# Check if any cell (except start/end) is occupied
	for i in range(1, path.size() - 1):
		if is_cell_occupied(path[i]):
			return false

	return true


## Gets cells in a line between two points (Bresenham-like).
static func _get_line_cells(from: Vector2, to: Vector2) -> Array[Vector2]:
	var cells: Array[Vector2] = []

	var x0 = int(from.x)
	var y0 = int(from.y)
	var x1 = int(to.x)
	var y1 = int(to.y)

	var dx = abs(x1 - x0)
	var dy = abs(y1 - y0)
	var sx = 1 if x0 < x1 else -1
	var sy = 1 if y0 < y1 else -1
	var err = dx - dy

	while true:
		cells.append(Vector2(x0, y0))

		if x0 == x1 and y0 == y1:
			break

		var e2 = 2 * err
		if e2 > -dy:
			err -= dy
			x0 += sx
		if e2 < dx:
			err += dx
			y0 += sy

	return cells

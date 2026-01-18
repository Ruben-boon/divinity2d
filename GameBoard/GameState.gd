## Immutable snapshot of game state for AI decision-making.
## Provides spatial queries and unit information without exposing GameBoard internals.
class_name GameState
extends RefCounted

var all_units: Array[Unit] = []
var player_units: Array[Unit] = []
var enemy_units: Array[Unit] = []
var grid: Grid
var units_by_cell: Dictionary = {}  # Vector2 -> Unit
var round_number: int = 0


## Creates a new game state snapshot.
func _init(units: Array, p_grid: Grid, p_round: int = 0) -> void:
	grid = p_grid
	round_number = p_round

	# Build unit arrays and spatial index
	for unit in units:
		if unit is Unit:
			all_units.append(unit)
			units_by_cell[unit.cell] = unit

			if unit.team == Unit.Team.PLAYER:
				player_units.append(unit)
			elif unit.team == Unit.Team.ENEMY:
				enemy_units.append(unit)


## Returns the unit at a specific cell, or null if empty.
func get_unit_at(cell: Vector2) -> Unit:
	return units_by_cell.get(cell, null)


## Returns true if a cell is occupied by any unit.
func is_cell_occupied(cell: Vector2) -> bool:
	return units_by_cell.has(cell)


## Returns all units within a given range (Manhattan distance) of a center cell.
func get_units_in_range(center: Vector2, range: int) -> Array[Unit]:
	var result: Array[Unit] = []
	for unit in all_units:
		if get_distance(center, unit.cell) <= range:
			result.append(unit)
	return result


## Calculates Manhattan distance between two cells.
func get_distance(from: Vector2, to: Vector2) -> int:
	return int(abs(to.x - from.x) + abs(to.y - from.y))


## Returns distance accounting for diagonal movement.
## Uses Chebyshev distance for pure diagonals, Manhattan for others.
## This matches how RangedProjectileIntent validates range.
func get_diagonal_distance(from: Vector2, to: Vector2) -> int:
	var dx = abs(to.x - from.x)
	var dy = abs(to.y - from.y)

	# Pure diagonal - use Chebyshev distance (max of dx, dy)
	if dx == dy and dx > 0:
		return int(dx)  # or dy, they're equal
	else:
		# Straight or mixed - use Manhattan distance
		return int(dx + dy)


## Returns all units of a specific team.
func get_units_by_team(team: Unit.Team) -> Array[Unit]:
	if team == Unit.Team.PLAYER:
		return player_units.duplicate()
	elif team == Unit.Team.ENEMY:
		return enemy_units.duplicate()
	return []


## Returns the nearest unit from a list of candidates.
func find_nearest_unit(from: Vector2, candidates: Array[Unit]) -> Unit:
	var nearest: Unit = null
	var nearest_distance := INF

	for unit in candidates:
		var distance = get_distance(from, unit.cell)
		if distance < nearest_distance:
			nearest_distance = distance
			nearest = unit

	return nearest

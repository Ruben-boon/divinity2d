## Handles collision detection and resolution for all unit movement.
## Detects terrain collisions, unit collisions, and applies appropriate damage/effects.
class_name CollisionSystem
extends Node

## Collision result data structure
class CollisionResult:
	var has_collision: bool = false
	var blocks_movement: bool = false
	var collision_type: String = ""  # "unit", "terrain", "none"
	var collided_unit: Unit = null
	var damage_to_moving: int = 0
	var damage_to_target: int = 0
	var final_position: Vector2 = Vector2.ZERO  # Where the unit ends up after collision

## Damage values for different collision types
const TERRAIN_COLLISION_DAMAGE = 10
const UNIT_COLLISION_DAMAGE = 5

## Reference to grid for bounds checking
var grid: Resource

## Reference to terrain layer for walkability checks
var terrain_layer: TerrainLayer


func _init(_grid: Resource = null, _terrain_layer: TerrainLayer = null) -> void:
	grid = _grid
	terrain_layer = _terrain_layer


## Checks if a unit can move to a target cell.
## Returns CollisionResult with collision details.
func check_collision(moving_unit: Unit, target_cell: Vector2, units_dict: Dictionary, is_forced: bool = false) -> CollisionResult:
	var result = CollisionResult.new()
	result.final_position = target_cell

	# Bounds check
	if not grid or not grid.is_within_bounds(target_cell):
		result.has_collision = true
		result.blocks_movement = true
		result.collision_type = "out_of_bounds"
		result.damage_to_moving = TERRAIN_COLLISION_DAMAGE
		result.final_position = moving_unit.cell  # Stay in place
		return result

	# Terrain collision check
	if terrain_layer and not terrain_layer.is_walkable(target_cell):
		result.has_collision = true
		result.blocks_movement = true
		result.collision_type = "terrain"
		result.damage_to_moving = TERRAIN_COLLISION_DAMAGE
		result.final_position = moving_unit.cell  # Stay in place
		return result

	# Unit collision check
	if units_dict.has(target_cell):
		var occupant = units_dict[target_cell]

		# Ignore collision with self (happens when push is blocked immediately)
		if occupant == moving_unit:
			result.has_collision = false
			result.blocks_movement = false
			result.collision_type = "none"
			result.final_position = target_cell
			return result

		result.has_collision = true
		result.collision_type = "unit"
		result.collided_unit = occupant

		if is_forced:
			# For forced movement (push/pull), both units take damage
			result.damage_to_moving = UNIT_COLLISION_DAMAGE
			result.damage_to_target = UNIT_COLLISION_DAMAGE
			result.blocks_movement = true  # For now, collision blocks. Chain pushing comes later.
			result.final_position = moving_unit.cell  # Stay in place
		else:
			# For voluntary movement, just block without damage
			result.blocks_movement = true
			result.final_position = moving_unit.cell  # Stay in place

		return result

	# No collision - movement succeeds
	result.has_collision = false
	result.blocks_movement = false
	result.collision_type = "none"
	result.final_position = target_cell
	return result


## Resolves a collision by applying damage and emitting events.
func resolve_collision(moving_unit: Unit, collision: CollisionResult) -> void:
	if not collision.has_collision:
		return

	match collision.collision_type:
		"terrain", "out_of_bounds":
			if collision.damage_to_moving > 0:
				moving_unit.take_damage(collision.damage_to_moving, null, false, true)
				print("[Collision] ", moving_unit.unit_name, " crashed into terrain! (", collision.damage_to_moving, " damage)")
				EventBus.emit_signal("unit_damaged", moving_unit, collision.damage_to_moving, null, "collision")

		"unit":
			# Apply damage to both units with collision flag
			if collision.damage_to_moving > 0:
				moving_unit.take_damage(collision.damage_to_moving, null, false, true)
				print("[Collision] ", moving_unit.unit_name, " collided with unit! (", collision.damage_to_moving, " damage)")

			if collision.collided_unit and collision.damage_to_target > 0:
				collision.collided_unit.take_damage(collision.damage_to_target, null, false, true)
				print("[Collision] ", collision.collided_unit.unit_name, " hit by collision! (", collision.damage_to_target, " damage)")

			# Emit collision event
			# EventBus.unit_collision.emit(moving_unit, collision.collided_unit, "unit_collision")


## Calculates the direction vector from source to target (normalized to cardinal directions).
static func get_push_direction(from_cell: Vector2, to_cell: Vector2) -> Vector2:
	var diff = to_cell - from_cell

	# Normalize to cardinal direction (prefer horizontal if diagonal)
	if abs(diff.x) > abs(diff.y):
		return Vector2(sign(diff.x), 0)
	elif abs(diff.y) > abs(diff.x):
		return Vector2(0, sign(diff.y))
	else:
		# Exactly diagonal - prefer horizontal
		return Vector2(sign(diff.x), 0)


## Calculates the pull direction (from target toward source).
static func get_pull_direction(from_cell: Vector2, to_cell: Vector2) -> Vector2:
	return -get_push_direction(from_cell, to_cell)


## Calculates the final destination for a push.
## Returns the cell the unit should end up at (may be closer than requested if blocked).
static func calculate_push_destination(pusher_cell: Vector2, target_cell: Vector2, push_distance: int) -> Vector2:
	var direction = get_push_direction(pusher_cell, target_cell)
	return target_cell + (direction * push_distance)


## Calculates the final destination for a pull.
## Returns the cell the unit should end up at.
static func calculate_pull_destination(puller_cell: Vector2, target_cell: Vector2, pull_distance: int) -> Vector2:
	var direction = get_pull_direction(target_cell, puller_cell)
	return target_cell + (direction * pull_distance)


## Traces a path from start to end, returning the first blocked cell or the destination.
## Used for pull/push to check collisions along the path (not just at destination).
## `is_reserved` is an optional Callable(cell: Vector2) -> bool used to treat reserved
## spawn cells as temporary walls (push/pull stops short of them).
func trace_movement_path(start_cell: Vector2, end_cell: Vector2, units_dict: Dictionary, is_reserved: Callable = Callable()) -> Vector2:
	# Calculate direction
	var direction = end_cell - start_cell
	var step_direction = Vector2.ZERO

	# Normalize to cardinal direction
	if abs(direction.x) > abs(direction.y):
		step_direction = Vector2(sign(direction.x), 0)
	else:
		step_direction = Vector2(0, sign(direction.y))

	# Trace path step by step
	var current_cell = start_cell
	var distance = int(abs(direction.x) + abs(direction.y))  # Manhattan distance

	for i in range(1, distance + 1):
		var next_cell = start_cell + (step_direction * i)

		# Check bounds
		if not grid or not grid.is_within_bounds(next_cell):
			return current_cell  # Stop before going out of bounds

		# Check terrain
		if terrain_layer and not terrain_layer.is_walkable(next_cell):
			return current_cell  # Stop before hitting wall

		# Check reserved spawn cell (temporary wall)
		if is_reserved.is_valid() and is_reserved.call(next_cell):
			return current_cell  # Stop before entering a reserved spawn cell

		# Check unit collision
		if units_dict.has(next_cell):
			return current_cell  # Stop before hitting unit

		# This cell is clear, continue
		current_cell = next_cell

	return current_cell  # Reached destination without collision

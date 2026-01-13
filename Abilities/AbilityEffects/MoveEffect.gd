## Moves the target to a different cell (teleport, push, pull, swap).
## Supports different movement types from MovementType enum.
class_name MoveEffect
extends AbilityEffect

enum MoveType {
	TELEPORT_TO_CELL,    ## Teleport target to specific cell
	TELEPORT_TO_CASTER,  ## Teleport target to caster's cell (pull)
	TELEPORT_BEHIND_CASTER,  ## Teleport target behind caster
	TELEPORT_CASTER_TO_TARGET,  ## Teleport caster adjacent to target (dash/leap)
	PUSH_AWAY,           ## Push target away from caster
	PULL_TOWARD,         ## Pull target toward caster
	SWAP_POSITIONS       ## Swap caster and target positions
}

@export var move_type: MoveType = MoveType.TELEPORT_TO_CELL
@export var distance: int = 1  ## For push/pull, how many cells
@export var ignores_obstacles: bool = true  ## If false, stops at first blocked cell
@export var target_location: Vector2 = Vector2.ZERO  ## For TELEPORT_TO_CELL, relative offset from target


func execute(caster: Unit, target: Unit, game_state: GameState) -> void:
	if not target or not target.is_alive():
		return

	# Special case: TELEPORT_CASTER_TO_TARGET moves the caster, not the target
	if move_type == MoveType.TELEPORT_CASTER_TO_TARGET:
		var destination = _find_adjacent_cell(target.cell, game_state)
		if game_state.grid.is_within_bounds(destination) and not game_state.is_cell_occupied(destination):
			_execute_move(caster, destination, game_state)
		else:
			if OS.is_debug_build():
				print("[MoveEffect] Cannot teleport caster to target - no free adjacent cell")
		return

	var from_cell = target.cell
	var to_cell = _calculate_destination(caster, target, game_state)

	# Validate destination
	if not game_state.grid.is_within_bounds(to_cell):
		if OS.is_debug_build():
			print("[MoveEffect] Destination out of bounds: ", to_cell)
		return

	# Check if destination is occupied (unless we're swapping)
	if move_type != MoveType.SWAP_POSITIONS:
		if game_state.is_cell_occupied(to_cell):
			if OS.is_debug_build():
				print("[MoveEffect] Destination occupied: ", to_cell)
			return

	# Execute movement
	match move_type:
		MoveType.SWAP_POSITIONS:
			# Swap positions
			_execute_swap(caster, target)
		_:
			# Regular movement
			_execute_move(target, to_cell, game_state)


func _calculate_destination(caster: Unit, target: Unit, game_state: GameState) -> Vector2:
	match move_type:
		MoveType.TELEPORT_TO_CELL:
			return target.cell + target_location

		MoveType.TELEPORT_TO_CASTER:
			# Find adjacent cell to caster
			return _find_adjacent_cell(caster.cell, game_state)

		MoveType.TELEPORT_BEHIND_CASTER:
			# Find cell behind caster (opposite direction from target)
			var direction = (caster.cell - target.cell).normalized()
			var behind_cell = caster.cell - direction
			return behind_cell

		MoveType.PUSH_AWAY:
			# Push target away from caster
			var direction = (target.cell - caster.cell).normalized()
			var push_vector = Vector2(round(direction.x), round(direction.y))
			return target.cell + (push_vector * distance)

		MoveType.PULL_TOWARD:
			# Pull target toward caster
			var direction = (caster.cell - target.cell).normalized()
			var pull_vector = Vector2(round(direction.x), round(direction.y))
			return target.cell + (pull_vector * distance)

		MoveType.SWAP_POSITIONS:
			return caster.cell

	return target.cell


func _find_adjacent_cell(center: Vector2, game_state: GameState) -> Vector2:
	# Try to find an empty adjacent cell
	var adjacent = [
		center + Vector2.RIGHT,
		center + Vector2.LEFT,
		center + Vector2.UP,
		center + Vector2.DOWN
	]

	for cell in adjacent:
		if game_state.grid.is_within_bounds(cell) and not game_state.is_cell_occupied(cell):
			return cell

	# If all adjacent cells occupied, return center (will fail validation)
	return center


func _execute_move(target: Unit, to_cell: Vector2, game_state: GameState) -> void:
	var from_cell = target.cell

	# Update target position
	target.cell = to_cell
	target.position = game_state.grid.calculate_map_position(to_cell)

	# Emit movement event (using ABILITY movement type)
	EventBus.unit_moved.emit(target, from_cell, to_cell, MovementType.Type.ABILITY)

	if OS.is_debug_build():
		print("[MoveEffect] Moved ", target.unit_name, " from ", from_cell, " to ", to_cell)


func _execute_swap(caster: Unit, target: Unit) -> void:
	var caster_cell = caster.cell
	var target_cell = target.cell

	# Swap positions
	caster.cell = target_cell
	caster.position = caster.grid.calculate_map_position(target_cell)

	target.cell = caster_cell
	target.position = target.grid.calculate_map_position(caster_cell)

	# Emit movement events
	EventBus.unit_moved.emit(caster, caster_cell, target_cell, MovementType.Type.ABILITY)
	EventBus.unit_moved.emit(target, target_cell, caster_cell, MovementType.Type.ABILITY)

	if OS.is_debug_build():
		print("[MoveEffect] Swapped positions: ", caster.unit_name, " ↔ ", target.unit_name)


func get_preview(caster: Unit, target: Unit, game_state: GameState) -> Dictionary:
	var preview = super.get_preview(caster, target, game_state)
	preview["move_type"] = MoveType.keys()[move_type]
	preview["distance"] = distance

	return preview


func get_effect_type() -> String:
	return "Move"

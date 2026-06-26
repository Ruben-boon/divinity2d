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
	SWAP_POSITIONS,      ## Swap caster and target positions
	TELEPORT_SELF_TO_CELL, ## Teleport caster to target cell (Blink)
	TELEPORT_CASTER_TO_EMPTY_CELL ## Teleport caster to empty cell (Teleport Strike - targets empty cells)
}

@export var move_type: MoveType = MoveType.TELEPORT_TO_CELL
@export var distance: int = 1  ## For push/pull, how many cells
@export var ignores_obstacles: bool = true  ## If false, stops at first blocked cell
@export var target_location: Vector2 = Vector2.ZERO  ## For TELEPORT_TO_CELL, relative offset from target


func execute(caster: Unit, target: Unit, game_state: GameState, game_board = null) -> void:
	# Special case: TELEPORT_CASTER_TO_EMPTY_CELL - For Teleport Strike
	# Target is null because we're targeting an empty cell
	# We need to access the target_cell from the ability context
	if move_type == MoveType.TELEPORT_CASTER_TO_EMPTY_CELL:
		# This is called from Ability.execute which passes target_cell to effects
		# But the signature expects target: Unit, so we store it in a property
		# For now, this requires custom handling in a derived ability class
		if OS.is_debug_build():
			print("[MoveEffect] TELEPORT_CASTER_TO_EMPTY_CELL requires custom ability handling")
		return

	# Special case: TELEPORT_SELF_TO_CELL (Blink) - caster teleports to target cell (can be empty)
	if move_type == MoveType.TELEPORT_SELF_TO_CELL:
		# target is actually the caster in this case (ability targets empty cells)
		# We need to get the target cell from somewhere...
		# For now, this won't work perfectly with the existing system
		if OS.is_debug_build():
			print("[MoveEffect] TELEPORT_SELF_TO_CELL needs a target cell - use BlinkAbility (calls move_unit_to_cell) instead")
		return

	if not target or not target.is_alive():
		return

	# Special case: TELEPORT_CASTER_TO_TARGET moves the caster, not the target
	if move_type == MoveType.TELEPORT_CASTER_TO_TARGET:
		var destination = _find_adjacent_cell(target.cell, game_state)
		if game_state.grid.is_within_bounds(destination) and not game_state.is_cell_occupied(destination):
			# Use centralized movement system with teleport animation
			if game_board and game_board.has_method("move_unit_to_cell"):
				var success = await game_board.move_unit_to_cell(caster, destination, "teleport", false, false)
				if not success and OS.is_debug_build():
					print("[MoveEffect] ⚠️ Teleport blocked by collision")
			else:
				# Fallback to legacy (shouldn't happen in normal gameplay)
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

	# NEW: Use centralized movement if game_board is available (has collision damage!)
	if game_board and game_board.has_method("move_unit_to_cell"):
		var movement_type = "walk"
		var is_forced = false
		var actual_destination = to_cell

		match move_type:
			MoveType.PUSH_AWAY, MoveType.PULL_TOWARD:
				# For push/pull, trace path to find actual stopping point
				var reserved_check = game_board.is_cell_reserved if game_board.has_method("is_cell_reserved") else Callable()
				actual_destination = game_board.collision_system.trace_movement_path(target.cell, to_cell, game_board._units, reserved_check)

				if move_type == MoveType.PUSH_AWAY:
					movement_type = "push"
				else:
					movement_type = "pull"

				is_forced = true

				# Check if path was blocked and apply collision damage
				if actual_destination != to_cell:
					if OS.is_debug_build():
						print("[MoveEffect] Path blocked! Intended: ", to_cell, " → Actual: ", actual_destination)

					# Calculate the cell where collision occurred (first cell in intended path)
					var direction = to_cell - target.cell
					var step_direction = Vector2.ZERO
					if abs(direction.x) > abs(direction.y):
						step_direction = Vector2(sign(direction.x), 0)
					else:
						step_direction = Vector2(0, sign(direction.y))

					var collision_cell = target.cell + step_direction

					# Check collision at the blocking cell
					var collision = game_board.collision_system.check_collision(target, collision_cell, game_board._units, true)

					if collision.has_collision:
						if OS.is_debug_build():
							print("[MoveEffect] Collision detected at ", collision_cell, " - applying damage!")
						game_board.collision_system.resolve_collision(target, collision)

			MoveType.TELEPORT_CASTER_TO_TARGET, MoveType.TELEPORT_SELF_TO_CELL:
				movement_type = "teleport"
				is_forced = false

		# Use new collision-safe movement (for actual movement to final position)
		var success = await game_board.move_unit_to_cell(target, actual_destination, movement_type, is_forced, false)

		if success:
			if OS.is_debug_build():
				print("[MoveEffect] ✅ Used centralized movement - collision-safe!")
		else:
			if OS.is_debug_build():
				print("[MoveEffect] ⚠️ Movement blocked by collision")

		return

	# LEGACY: Old movement without collision damage (has desync bug!)
	# Check if destination is occupied (unless we're swapping)
	if move_type != MoveType.SWAP_POSITIONS:
		if game_state.is_cell_occupied(to_cell):
			if OS.is_debug_build():
				print("[MoveEffect] ⚠️ LEGACY: Destination occupied: ", to_cell, " (no collision damage)")
			return

	# Execute movement (LEGACY - has desync!)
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
	# ⚠️ WARNING: This is a legacy fallback that does NOT update GameBoard._units
	# (causes spatial-index desync). It only runs when no game_board is available.
	# Prefer game_board.move_unit_to_cell(), which handles collision + sync.

	var _from_cell = target.cell

	# Update target position (LEGACY - will cause desync!)
	target.cell = to_cell
	target.position = game_state.grid.calculate_map_position(to_cell)

	# Emit movement event (using ABILITY movement type)
	var path = PackedVector2Array([_from_cell, to_cell])
	EventBus.unit_moved.emit(target, _from_cell, to_cell, MovementType.Type.ABILITY, path)

	if OS.is_debug_build():
		print("[MoveEffect] ⚠️ LEGACY: Moved ", target.unit_name, " from ", _from_cell, " to ", to_cell)
		print("[MoveEffect] WARNING: This does NOT update GameBoard._units! Use new Actions for forced movement.")


func _execute_swap(caster: Unit, target: Unit) -> void:
	var caster_cell = caster.cell
	var target_cell = target.cell

	# Swap positions
	caster.cell = target_cell
	caster.position = caster.grid.calculate_map_position(target_cell)

	target.cell = caster_cell
	target.position = target.grid.calculate_map_position(caster_cell)

	# Emit movement events
	var caster_path = PackedVector2Array([caster_cell, target_cell])
	var target_path = PackedVector2Array([target_cell, caster_cell])
	EventBus.unit_moved.emit(caster, caster_cell, target_cell, MovementType.Type.ABILITY, caster_path)
	EventBus.unit_moved.emit(target, target_cell, caster_cell, MovementType.Type.ABILITY, target_path)

	if OS.is_debug_build():
		print("[MoveEffect] Swapped positions: ", caster.unit_name, " ↔ ", target.unit_name)


func get_preview(caster: Unit, target: Unit, game_state: GameState) -> Dictionary:
	var preview = super.get_preview(caster, target, game_state)
	preview["move_type"] = MoveType.keys()[move_type]
	preview["distance"] = distance

	return preview


func get_effect_type() -> String:
	return "Move"

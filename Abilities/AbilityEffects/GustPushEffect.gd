## Pushes the target away from a center point (not from the caster).
## Used by Gust ability which pushes units on adjacent tiles away from center.
## The center is inferred from the target's position and surrounding affected units.
class_name GustPushEffect
extends AbilityEffect

@export var push_distance: int = 1


## The key insight: For Gust pattern, each affected unit is on one of 4 adjacent cells.
## The center is whichever adjacent cell would make the unit be pushed outward.
## We calculate this by finding which adjacent cell has other affected units around it.
func execute(caster: Unit, target: Unit, game_state: GameState, game_board = null) -> void:
	if not target or not target.is_alive():
		return

	if not game_board or not game_board.has_method("move_unit_to_cell"):
		if OS.is_debug_build():
			print("[GustPushEffect] ⚠️ Requires game_board with collision system")
		return

	# Find the center by checking which adjacent cell has the most other units around it
	# The center would be surrounded by affected units in the other 3 directions
	var center = _infer_center_position(target.cell, game_state)

	# Calculate push direction: away from center
	var direction = (target.cell - center).normalized()
	var push_vector = Vector2(round(direction.x), round(direction.y))
	var destination = target.cell + (push_vector * push_distance)

	# Trace movement path to find actual stopping point (handles collisions)
	var actual_destination = game_board.collision_system.trace_movement_path(
		target.cell,
		destination,
		game_board._units
	)

	# Check if path was blocked and apply collision damage
	if actual_destination != destination:
		if OS.is_debug_build():
			print("[GustPushEffect] Path blocked! Intended: ", destination, " → Actual: ", actual_destination)

		# Calculate collision cell
		var step_direction = push_vector
		var collision_cell = target.cell + step_direction

		# Check and resolve collision
		var collision = game_board.collision_system.check_collision(
			target,
			collision_cell,
			game_board._units,
			true
		)

		if collision.has_collision:
			if OS.is_debug_build():
				print("[GustPushEffect] Collision detected - applying damage!")
			game_board.collision_system.resolve_collision(target, collision)

	# Execute the push movement
	var success = await game_board.move_unit_to_cell(
		target,
		actual_destination,
		"push",
		true,  # is_forced
		false  # instant
	)

	if success and OS.is_debug_build():
		print("[GustPushEffect] Pushed %s from %s to %s (center: %s)" % [
			target.unit_name,
			target.cell,
			actual_destination,
			center
		])


## Infers the center position by checking which adjacent cell would be surrounded
## by the most units (indicating it's the center of the gust).
func _infer_center_position(target_cell: Vector2, game_state: GameState) -> Vector2:
	var directions = [
		Vector2(0, -1),  # North
		Vector2(0, 1),   # South
		Vector2(-1, 0),  # West
		Vector2(1, 0)    # East
	]

	var best_center = target_cell
	var max_adjacent_units = 0

	# Check each adjacent cell as a potential center
	for dir in directions:
		var potential_center = target_cell + dir

		if not game_state.grid.is_within_bounds(potential_center):
			continue

		# Count how many units are adjacent to this potential center
		# (in the other 3 cardinal directions)
		var adjacent_unit_count = 0
		for check_dir in directions:
			var check_cell = potential_center + check_dir
			if game_state.get_unit_at(check_cell) != null:
				adjacent_unit_count += 1

		# The center should have the most adjacent units (including the target)
		if adjacent_unit_count > max_adjacent_units:
			max_adjacent_units = adjacent_unit_count
			best_center = potential_center

	return best_center


func get_preview(caster: Unit, target: Unit, game_state: GameState) -> Dictionary:
	var preview = super.get_preview(caster, target, game_state)
	preview["push_distance"] = push_distance
	return preview


func get_effect_type() -> String:
	return "Gust Push"

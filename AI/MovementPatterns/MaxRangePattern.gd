## Max Range movement pattern - stay at maximum attack range (for ranged direct units).
class_name MaxRangePattern
extends MovementPattern

## Preferred range to maintain from target
@export var preferred_range: int = 5


func calculate_ideal_position(
	actor_cell: Vector2,
	target_cell: Vector2,
	walkable_cells: Array,
	game_state: GameState,
	actor: Unit = null,
	ability: Ability = null,
	basic_attack: BasicAttack = null
) -> Vector2:

	var current_distance = game_state.get_distance(actor_cell, target_cell)

	if OS.is_debug_build():
		print("      [MaxRangePattern] Goal: Stay at distance %d" % preferred_range)
		print("        Current distance: %d" % current_distance)

	# Already at ideal range AND can attack
	if current_distance == preferred_range:
		var can_attack = _can_attack_from_position(
			actor_cell, target_cell, actor, game_state, ability, basic_attack
		)

		if OS.is_debug_build():
			if can_attack:
				print("        → Already at ideal range with clear shot, staying at %s" % actor_cell)
			else:
				print("        → At ideal range but shot is BLOCKED, repositioning")

		if can_attack:
			return actor_cell

	# Try to find a cell at preferred range WITH clear LOS
	var cells_at_preferred_range = _get_cells_at_distance(
		target_cell, preferred_range, walkable_cells, game_state
	)

	if OS.is_debug_build():
		print("        Found %d cells at exact distance %d" % [cells_at_preferred_range.size(), preferred_range])

	# Filter for cells with LOS
	var cells_with_los: Array[Vector2] = []
	if actor:
		for cell in cells_at_preferred_range:
			if _can_attack_from_position(cell, target_cell, actor, game_state, ability, basic_attack):
				cells_with_los.append(cell)

		if OS.is_debug_build():
			print("        %d of those have clear LOS" % cells_with_los.size())

		if not cells_with_los.is_empty():
			# Return closest one to actor (least movement)
			var best = _get_closest_to_actor(cells_with_los, actor_cell, game_state)
			if OS.is_debug_build():
				print("        → Moving to ideal range cell with LOS: %s" % best)
			return best
	elif not cells_at_preferred_range.is_empty():
		# Fallback if no actor provided
		var best = _get_closest_to_actor(cells_at_preferred_range, actor_cell, game_state)
		if OS.is_debug_build():
			print("        → Moving to ideal range cell: %s" % best)
		return best

	# Can't reach ideal range, find closest approximation
	if OS.is_debug_build():
		print("        No cells at ideal range, finding best approximation...")

	var best_cell = actor_cell
	var best_distance_diff = abs(current_distance - preferred_range)

	for cell in walkable_cells:
		var distance = game_state.get_distance(cell, target_cell)
		var diff = abs(distance - preferred_range)

		if diff < best_distance_diff:
			best_distance_diff = diff
			best_cell = cell

	if OS.is_debug_build():
		var best_distance = game_state.get_distance(best_cell, target_cell)
		print("        → Best approximation: %s (dist %d, diff %d)" % [best_cell, best_distance, best_distance_diff])

	return best_cell

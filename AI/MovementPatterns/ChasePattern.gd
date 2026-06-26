## Chase movement pattern - get adjacent to target (for melee units).
class_name ChasePattern
extends MovementPattern


func calculate_ideal_position(
	actor_cell: Vector2,
	target_cell: Vector2,
	walkable_cells: Array,
	game_state: GameState,
	actor: Unit = null,
	ability: Ability = null,
	basic_attack: BasicAttack = null
) -> Vector2:

	# Goal: Get adjacent to target (distance 1)
	var current_distance = game_state.get_distance(actor_cell, target_cell)

	if OS.is_debug_build():
		print("      [ChasePattern] Goal: Get adjacent (dist 1) to target")
		print("        Current distance: %d" % current_distance)

	# Already adjacent AND can attack
	if current_distance == 1:
		var can_attack = _can_attack_from_position(
			actor_cell, target_cell, actor, game_state, ability, basic_attack
		)

		if OS.is_debug_build():
			if can_attack:
				print("        → Already adjacent with valid attack, staying at %s" % actor_cell)
			else:
				print("        → Adjacent but cannot attack (LOS blocked?), repositioning")

		if can_attack:
			return actor_cell

	# Get all adjacent cells to target
	var adjacent_cells = [
		target_cell + Vector2.UP,
		target_cell + Vector2.DOWN,
		target_cell + Vector2.LEFT,
		target_cell + Vector2.RIGHT
	]

	if OS.is_debug_build():
		print("        Checking %d adjacent cells to target:" % adjacent_cells.size())

	# Find closest reachable adjacent cell
	var best_cell = null
	var best_distance = INF

	for adj_cell in adjacent_cells:
		var walkable = adj_cell in walkable_cells
		var occupied = game_state.is_cell_occupied(adj_cell)
		var distance = game_state.get_distance(actor_cell, adj_cell) if walkable and not occupied else INF

		if OS.is_debug_build():
			var status = "✓" if (walkable and not occupied) else "✗"
			var reason = ""
			if not walkable:
				reason = "not walkable"
			elif occupied:
				reason = "occupied"
			else:
				reason = "dist %d" % distance
			print("          %s %s - %s" % [status, adj_cell, reason])

		# Must be walkable
		if not walkable:
			continue

		# Must not be occupied
		if occupied:
			continue

		# Calculate distance from actor to this adjacent cell
		if distance < best_distance:
			best_distance = distance
			best_cell = adj_cell

	# If found an adjacent cell, move there
	if best_cell:
		if OS.is_debug_build():
			print("        → Selected adjacent cell: %s (dist %d)" % [best_cell, best_distance])
		return best_cell

	# No adjacent cells available, move as close as possible to target
	var fallback_cell = _get_closest_to_target(walkable_cells, target_cell, game_state)
	if OS.is_debug_build():
		print("        → No adjacent cells free, moving closer: %s" % fallback_cell)
	return fallback_cell

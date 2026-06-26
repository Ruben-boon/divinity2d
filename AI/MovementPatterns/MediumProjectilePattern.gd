## Medium Projectile movement pattern - maintain medium range, avoid being adjacent.
## For ranged projectile units that want to stay at safe distance but not too far.
class_name MediumProjectilePattern
extends MovementPattern

## Minimum range to maintain (avoid adjacent tiles)
@export var min_range: int = 2

## Maximum preferred range
@export var max_range: int = 5

## Ideal sweet spot range
@export var ideal_range: int = 3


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
		print("      [MediumProjectilePattern] Goal: Stay at range %d-%d (ideal: %d)" % [min_range, max_range, ideal_range])
		print("        Current distance: %d" % current_distance)

	# Already at ideal range AND can attack from here
	if current_distance == ideal_range:
		var can_attack = _can_attack_from_position(
			actor_cell, target_cell, actor, game_state, ability, basic_attack
		)

		if OS.is_debug_build():
			if can_attack:
				print("        → Already at ideal range with clear shot, staying at %s" % actor_cell)
			else:
				print("        → At ideal range but shot is BLOCKED, need to reposition")

		if can_attack:
			return actor_cell

	# Too close (adjacent or within min range) - back away
	if current_distance < min_range:
		if OS.is_debug_build():
			print("        → TOO CLOSE! (dist %d < min %d) - retreating" % [current_distance, min_range])
		var retreat_cell = _move_away_from_target(actor_cell, target_cell, walkable_cells, game_state)
		if OS.is_debug_build():
			var new_dist = game_state.get_distance(retreat_cell, target_cell)
			print("        → Retreating to %s (new dist: %d)" % [retreat_cell, new_dist])
		return retreat_cell

	# Try to find a cell at ideal range WITH clear shot
	var cells_at_ideal_range = _get_cells_at_distance(
		target_cell, ideal_range, walkable_cells, game_state
	)

	if OS.is_debug_build():
		print("        Found %d cells at ideal distance %d" % [cells_at_ideal_range.size(), ideal_range])

	# Filter for cells with clear LOS
	var cells_with_los: Array[Vector2] = []
	if actor:
		for cell in cells_at_ideal_range:
			if _can_attack_from_position(cell, target_cell, actor, game_state, ability, basic_attack):
				cells_with_los.append(cell)

		if OS.is_debug_build():
			print("        %d of those have clear LOS" % cells_with_los.size())

		if not cells_with_los.is_empty():
			var best = _get_closest_to_actor(cells_with_los, actor_cell, game_state)
			if OS.is_debug_build():
				print("        → Moving to ideal range cell with LOS: %s" % best)
			return best
	elif not cells_at_ideal_range.is_empty():
		# Fallback if no actor provided (shouldn't happen)
		var best = _get_closest_to_actor(cells_at_ideal_range, actor_cell, game_state)
		if OS.is_debug_build():
			print("        → Moving to ideal range cell: %s" % best)
		return best

	# Find best cell in acceptable range (min_range to max_range) WITH clear LOS
	if OS.is_debug_build():
		print("        No cells at ideal range with LOS, scoring alternatives...")

	var best_cell = actor_cell
	var best_score = _score_distance(current_distance)
	var candidate_count = 0

	for cell in walkable_cells:
		var distance = game_state.get_distance(cell, target_cell)

		# Skip cells too close
		if distance < min_range:
			continue

		# Check if we can attack from this cell
		var has_los = _can_attack_from_position(cell, target_cell, actor, game_state, ability, basic_attack) if actor else false

		# Score this cell (prefer ideal range + LOS)
		var score = _score_distance(distance)

		# Major bonus for having LOS
		if has_los:
			score += 50.0

		if OS.is_debug_build() and (score > 0 or has_los) and candidate_count < 5:  # Show first 5 candidates
			var los_marker = " [LOS]" if has_los else ""
			print("          Cell %s: dist=%d, score=%.1f%s" % [cell, distance, score, los_marker])
			candidate_count += 1

		if score > best_score:
			best_score = score
			best_cell = cell

	if OS.is_debug_build():
		var best_distance = game_state.get_distance(best_cell, target_cell)
		var best_has_los = _can_attack_from_position(best_cell, target_cell, actor, game_state, ability, basic_attack) if actor else false
		var los_marker = " [LOS]" if best_has_los else ""
		print("        → Best approximation: %s (dist %d, score %.1f)%s" % [best_cell, best_distance, best_score, los_marker])

	return best_cell


## Score a distance (higher = better)
func _score_distance(distance: int) -> float:
	if distance < min_range:
		return -100.0  # BAD - too close

	if distance == ideal_range:
		return 100.0  # PERFECT

	# Linear falloff from ideal range
	var diff = abs(distance - ideal_range)
	return 100.0 - (diff * 10.0)


## Move away from target (when too close)
func _move_away_from_target(
	actor_cell: Vector2,
	target_cell: Vector2,
	walkable_cells: Array,
	game_state: GameState
) -> Vector2:

	var best_cell = actor_cell
	var best_distance = game_state.get_distance(actor_cell, target_cell)

	for cell in walkable_cells:
		var distance = game_state.get_distance(cell, target_cell)

		# Must be farther than current position
		if distance > best_distance:
			best_distance = distance
			best_cell = cell

	return best_cell

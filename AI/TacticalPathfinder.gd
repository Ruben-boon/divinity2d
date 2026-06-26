## Finds optimal positions for executing actions.
## Uses movement patterns to determine ideal positioning.
class_name TacticalPathfinder
extends RefCounted


## Find the best cell to execute an ability from.
## Returns null if no valid execution position exists.
func find_execution_position(
	actor: Unit,
	ability: Ability,
	target: Unit,
	walkable_cells: Array,
	game_state: GameState,
	movement_pattern: MovementPattern
) -> Vector2:

	var actor_cell = actor.cell
	var target_cell = target.cell

	if OS.is_debug_build():
		print("    [TacticalPathfinder] Finding execution position for %s" % ability.ability_name)
		print("      Actor: %s, Target: %s (%s)" % [actor_cell, target_cell, target.unit_name])

	# Calculate ideal position based on movement pattern FIRST
	var ideal_cell = movement_pattern.calculate_ideal_position(
		actor_cell, target_cell, walkable_cells, game_state, actor, ability, null
	)

	if OS.is_debug_build():
		var pattern_name = movement_pattern.get_class()
		AILogger.log_movement_decision(
			actor, target, actor_cell, target_cell, ideal_cell,
			walkable_cells, game_state, pattern_name
		)

	# If already at ideal position, stay here
	if ideal_cell == actor_cell:
		if OS.is_debug_build():
			print("      → Staying at current position (already ideal)")
		return actor_cell

	# Check if target is reachable from ideal position
	# We need to temporarily check from that position
	var can_reach_from_ideal = _can_reach_target_from_cell(
		ideal_cell, target_cell, ability, actor, game_state
	)

	if can_reach_from_ideal:
		if OS.is_debug_build():
			print("      → Using ideal position: %s" % ideal_cell)
		return ideal_cell
	elif OS.is_debug_build():
		print("      → Ideal position can't reach target, searching alternatives...")

	# Ideal position doesn't work, try all walkable cells
	# Find the one that gets us closest to ideal while still being able to attack
	var best_cell: Vector2 = Vector2.INF
	var best_score: float = -INF

	if OS.is_debug_build():
		print("      Scoring %d walkable cells:" % walkable_cells.size())

	for cell in walkable_cells:
		# Can we attack target from this cell?
		var can_attack = _can_reach_target_from_cell(cell, target_cell, ability, actor, game_state)

		var distance_to_target = game_state.get_distance(cell, target_cell)
		var distance_to_ideal = game_state.get_distance(cell, ideal_cell)
		var score = 0.0

		# For ranged projectile abilities, heavily penalize being adjacent
		if ability is RangedProjectileAttackAbility:
			if distance_to_target == 1:
				score = -50.0  # Very bad - adjacent
			elif distance_to_target >= 2 and distance_to_target <= 4:
				score = 100.0 - distance_to_ideal  # Good range, prefer closer to ideal
			else:
				score = 50.0 - distance_to_ideal  # Far but acceptable
		else:
			# For other abilities, just prefer closer to ideal
			score = 100.0 - distance_to_ideal

		if OS.is_debug_build() and can_attack:
			var reason = "Projectile ideal" if ability is RangedProjectileAttackAbility and distance_to_target >= 2 and distance_to_target <= 4 else ""
			if distance_to_target == 1 and ability is RangedProjectileAttackAbility:
				reason = "Too close (adjacent)"
			AILogger.log_tactical_scoring(cell, can_attack, distance_to_target, distance_to_ideal, score, reason)

		if not can_attack:
			continue

		if score > best_score:
			best_score = score
			best_cell = cell

	if OS.is_debug_build():
		if best_cell != Vector2.INF:
			print("      → Best alternative: %s (score: %.1f)" % [best_cell, best_score])
		else:
			print("      → No valid attack positions found")

	# Only return a cell if we actually found one that can attack
	# Don't fall back to closest cell - let caller handle that
	return best_cell


## Find the best cell to execute a basic attack from.
func find_basic_attack_position(
	actor: Unit,
	basic_attack: BasicAttack,
	target: Unit,
	walkable_cells: Array,
	game_state: GameState,
	movement_pattern: MovementPattern
) -> Vector2:

	var actor_cell = actor.cell
	var target_cell = target.cell

	# Calculate ideal position based on movement pattern FIRST
	var ideal_cell = movement_pattern.calculate_ideal_position(
		actor_cell, target_cell, walkable_cells, game_state, actor, null, basic_attack
	)

	# If already at ideal position, stay here
	if ideal_cell == actor_cell:
		return actor_cell

	# Check if can attack from ideal position
	if basic_attack.can_target(ideal_cell, target_cell, game_state):
		return ideal_cell

	# Try all walkable cells
	var best_cell: Vector2 = Vector2.INF
	var best_score: float = -INF

	if OS.is_debug_build():
		print("    [TacticalPathfinder] Finding basic attack position")
		print("      Attack type: %s, Range: %d" % [
			"MELEE" if basic_attack.attack_type == BasicAttack.AttackType.MELEE else "RANGED_PROJECTILE",
			basic_attack.range
		])
		var pattern_name = movement_pattern.get_class()
		AILogger.log_movement_decision(
			actor, target, actor_cell, target_cell, ideal_cell,
			walkable_cells, game_state, pattern_name
		)
		print("      Scoring %d walkable cells:" % walkable_cells.size())

	for cell in walkable_cells:
		# Can we attack from this cell?
		var can_attack = basic_attack.can_target(cell, target_cell, game_state)

		var distance_to_target = game_state.get_distance(cell, target_cell)
		var distance_to_ideal = game_state.get_distance(cell, ideal_cell)
		var score = 0.0

		# For ranged projectile attacks, heavily penalize being adjacent
		if basic_attack.attack_type == BasicAttack.AttackType.RANGED_PROJECTILE:
			if distance_to_target == 1:
				score = -50.0  # Very bad - adjacent
			elif distance_to_target >= 2 and distance_to_target <= 4:
				score = 100.0 - distance_to_ideal  # Good range, prefer closer to ideal
			else:
				score = 50.0 - distance_to_ideal  # Far but acceptable
		else:
			# For melee/direct attacks, just prefer closer to ideal
			score = 100.0 - distance_to_ideal

		if OS.is_debug_build() and can_attack:
			var reason = "Melee range" if basic_attack.attack_type == BasicAttack.AttackType.MELEE else "Projectile ideal"
			if distance_to_target == 1 and basic_attack.attack_type == BasicAttack.AttackType.RANGED_PROJECTILE:
				reason = "Too close (adjacent)"
			AILogger.log_tactical_scoring(cell, can_attack, distance_to_target, distance_to_ideal, score, reason)

		if not can_attack:
			continue

		if score > best_score:
			best_score = score
			best_cell = cell

	if OS.is_debug_build():
		if best_cell != Vector2.INF:
			print("      → Best position: %s (score: %.1f)" % [best_cell, best_score])
		else:
			print("      → No valid attack positions found")

	# Only return a cell if we actually found one that can attack
	# Don't fall back to closest cell - let caller handle that
	return best_cell


## Check if target is reachable from a specific cell.
## This is a simulation - we temporarily check ability range from that cell.
func _can_reach_target_from_cell(
	from_cell: Vector2,
	target_cell: Vector2,
	ability: Ability,
	actor: Unit,
	game_state: GameState
) -> bool:

	# Check basic range
	var distance = game_state.get_distance(from_cell, target_cell)

	# Get effective range (considering relics, etc.)
	var effective_range = ability._get_effective_range(actor)
	var effective_min_range = ability._get_effective_min_range(actor)

	if distance > effective_range or distance < effective_min_range:
		return false

	# For projectile abilities, check if path is clear of friendlies AND hits target
	if ability is RangedProjectileAttackAbility:
		# Calculate what the projectile path would be from this position
		var direction = (target_cell - from_cell).normalized()
		var step_x = round(direction.x)
		var step_y = round(direction.y)
		var step_direction = Vector2(step_x, step_y)

		# Build path to see where projectile would actually hit
		var current_cell = from_cell
		var will_hit_target = false

		for i in range(effective_range):
			current_cell = current_cell + step_direction

			if not game_state.grid.is_within_bounds(current_cell):
				break

			# Check if we hit the target
			if current_cell == target_cell:
				will_hit_target = true
				break

			# Check if blocked by any unit
			var unit_at_cell = game_state.get_unit_at(current_cell)
			if unit_at_cell:
				# Blocked by another unit before reaching target
				break

		# If projectile won't hit target, this position is invalid
		if not will_hit_target:
			return false

		# Also check if friendlies are in the path (original check)
		var affected_cells = ability.get_affected_cells(target_cell, from_cell, game_state, actor)
		for cell in affected_cells:
			var unit_at_cell = game_state.get_unit_at(cell)
			if unit_at_cell and unit_at_cell.team == actor.team and unit_at_cell != actor:
				# Friendly unit blocking the path!
				return false

	# For now, we assume line of sight and other conditions are OK
	# The actual ability.get_valid_targets() will do full validation
	return true


## Get closest cell to target from walkable cells.
func _get_closest_cell_to_target(
	walkable_cells: Array,
	target_cell: Vector2,
	game_state: GameState
) -> Vector2:

	if walkable_cells.is_empty():
		return Vector2.INF

	var best_cell = walkable_cells[0]
	var best_distance = game_state.get_distance(best_cell, target_cell)

	for cell in walkable_cells:
		var distance = game_state.get_distance(cell, target_cell)
		if distance < best_distance:
			best_distance = distance
			best_cell = cell

	return best_cell

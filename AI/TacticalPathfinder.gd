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

	# Check if can execute from current position
	var valid_targets_now = ability.get_valid_targets(actor, game_state)
	if target_cell in valid_targets_now:
		# Already in position!
		return actor_cell

	# Calculate ideal position based on movement pattern
	var ideal_cell = movement_pattern.calculate_ideal_position(
		actor_cell, target_cell, walkable_cells, game_state
	)

	# Check if target is reachable from ideal position
	# We need to temporarily check from that position
	var can_reach_from_ideal = _can_reach_target_from_cell(
		ideal_cell, target_cell, ability, actor, game_state
	)

	if can_reach_from_ideal:
		return ideal_cell

	# Ideal position doesn't work, try all walkable cells
	# Find the one that gets us closest to ideal while still being able to attack
	var best_cell: Vector2 = Vector2.INF
	var best_score: float = -INF

	for cell in walkable_cells:
		# Can we attack target from this cell?
		if not _can_reach_target_from_cell(cell, target_cell, ability, actor, game_state):
			continue

		# Score based on how close to ideal position
		var distance_to_ideal = game_state.get_distance(cell, ideal_cell)
		var score = 100.0 - distance_to_ideal

		if score > best_score:
			best_score = score
			best_cell = cell

	if best_cell != Vector2.INF:
		return best_cell

	# Can't attack from any walkable cell, return position closest to target
	return _get_closest_cell_to_target(walkable_cells, target_cell, game_state)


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

	# Check if can attack from current position
	if basic_attack.can_target(actor_cell, target_cell, game_state):
		return actor_cell

	# Calculate ideal position based on movement pattern
	var ideal_cell = movement_pattern.calculate_ideal_position(
		actor_cell, target_cell, walkable_cells, game_state
	)

	# Check if can attack from ideal position
	if basic_attack.can_target(ideal_cell, target_cell, game_state):
		return ideal_cell

	# Try all walkable cells
	var best_cell: Vector2 = Vector2.INF
	var best_score: float = -INF

	for cell in walkable_cells:
		# Can we attack from this cell?
		if not basic_attack.can_target(cell, target_cell, game_state):
			continue

		# Score based on how close to ideal position
		var distance_to_ideal = game_state.get_distance(cell, ideal_cell)
		var score = 100.0 - distance_to_ideal

		if score > best_score:
			best_score = score
			best_cell = cell

	if best_cell != Vector2.INF:
		return best_cell

	# Can't attack from any walkable cell, return position closest to target
	return _get_closest_cell_to_target(walkable_cells, target_cell, game_state)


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

	# For projectile abilities, check if path is clear of friendlies
	if ability is RangedProjectileAttackAbility:
		# Get the cells that would be affected by this projectile
		var affected_cells = ability.get_affected_cells(target_cell, from_cell, game_state, actor)

		# Check if any affected cell contains a friendly unit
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

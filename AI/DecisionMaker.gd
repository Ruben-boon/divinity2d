## Greedy priority-based action selection for AI.
## Tries actions from high to low priority, checking conditions and executability.
class_name DecisionMaker
extends RefCounted

## Extra target-score bonus applied to the tower when no player unit is adjacent to it.
## Makes enemies lunge at an exposed tower, punishing the player for stepping away.
const TOWER_EXPOSURE_BONUS := 4.0

var tactical_pathfinder: TacticalPathfinder


func _init():
	tactical_pathfinder = TacticalPathfinder.new()


## Select the next best action for the actor.
## Returns null if no valid actions remain.
## used_ability_indices: Array of ability indices already selected this turn (prevents duplicates)
func select_next_action(
	actor: EnemyUnit,
	game_state: GameState,
	walkable_cells: Array,
	budget: ActionBudgetSystem,
	used_ability_indices: Array = []
) -> AIAction:

	# Build action pool (abilities + basic attack)
	var action_pool = _build_action_pool(actor)

	# Sort by priority (high → low)
	action_pool.sort_custom(func(a, b): return a.priority > b.priority)

	if OS.is_debug_build():
		print("│ Evaluating %d potential actions:" % action_pool.size())
		for i in range(action_pool.size()):
			var action_desc = action_pool[i].get_description()
			if action_pool[i].type == AIAction.Type.ABILITY:
				action_desc = action_pool[i].metadata.get("ability_name", action_desc)
			print("│   %d. [P:%d] %s" % [i + 1, action_pool[i].priority, action_desc])
		print("│")

	# Try each action in priority order (greedy)
	for action_data in action_pool:
		var action_name = action_data.get_description()
		if action_data.type == AIAction.Type.ABILITY:
			action_name = action_data.metadata.get("ability_name", action_name)

		# Check if ability already used this turn
		if action_data.type == AIAction.Type.ABILITY and action_data.ability_index in used_ability_indices:
			AILogger.log_action_evaluation(action_name, action_data.priority, "SKIP", "Already used this turn")
			continue

		# Check budget constraints
		if not _can_afford_action(action_data, budget):
			AILogger.log_action_evaluation(action_name, action_data.priority, "SKIP", "Cannot afford (need %d AP, have %d)" % [1, budget.get_remaining()])
			continue

		# Check conditions
		if not _check_conditions(action_data, actor, game_state):
			AILogger.log_action_evaluation(action_name, action_data.priority, "FAIL", "Conditions not met")
			continue

		# Try to execute
		var executable_action = _try_execute_action(
			action_data, actor, game_state, walkable_cells, budget
		)

		if executable_action:
			AILogger.log_action_evaluation(action_name, action_data.priority, "SELECTED")
			return executable_action
		else:
			AILogger.log_action_evaluation(action_name, action_data.priority, "FAIL", "Cannot execute")

	# No valid actions
	return null


## Build action pool from enemy's abilities and basic attack.
func _build_action_pool(actor: EnemyUnit) -> Array:
	var pool = []

	# Add abilities (both INSTANT and TELEGRAPHED)
	for i in range(actor.abilities.size()):
		var ability = actor.abilities[i]
		if not ability:
			continue

		# Get ability configuration (priority + conditions)
		var ability_config = actor.get_ability_config(i)
		if not ability_config:
			continue

		var action = AIAction.new()
		action.type = AIAction.Type.ABILITY
		action.ability = ability
		action.ability_index = i
		action.priority = ability_config.priority
		action.cost = 1
		action.metadata["conditions"] = ability_config.conditions
		action.metadata["ability_name"] = ability.ability_name

		pool.append(action)

	# Add basic attack (if available)
	if actor.basic_attack:
		var basic_attack_config = actor.get_basic_attack_config()

		var action = AIAction.new()
		action.type = AIAction.Type.BASIC_ATTACK
		action.basic_attack = actor.basic_attack
		action.priority = basic_attack_config.priority
		action.cost = 1

		pool.append(action)

	return pool


## Check if actor can afford this action with current budget.
func _can_afford_action(action: AIAction, budget: ActionBudgetSystem) -> bool:
	match action.type:
		AIAction.Type.BASIC_ATTACK:
			return budget.can_use_basic_attack()
		AIAction.Type.ABILITY:
			return budget.can_use_ability()
		AIAction.Type.MOVE:
			return budget.can_move()
	return false


## Check if all conditions are met for this action.
func _check_conditions(action: AIAction, actor: Unit, game_state: GameState) -> bool:
	# Basic attacks have no conditions
	if action.type == AIAction.Type.BASIC_ATTACK:
		return true

	# Check ability conditions
	if action.type == AIAction.Type.ABILITY:
		# FIRST: Check if ability is off cooldown (automatic check)
		if actor is EnemyUnit:
			var enemy = actor as EnemyUnit
			if not enemy.is_ability_ready(action.ability_index):
				if OS.is_debug_build():
					var cooldown_remaining = enemy.ability_cooldowns.get(action.ability_index, 0)
					AILogger.log_condition_check("Cooldown", false, "%d turns remaining" % cooldown_remaining)
				return false

		# THEN: Check custom conditions
		var conditions = action.metadata.get("conditions", [])

		for condition in conditions:
			var passed = condition.check(actor, action.ability, game_state)
			if OS.is_debug_build():
				AILogger.log_condition_check(condition.get_class(), passed, condition.get_description() if condition.has_method("get_description") else "")
			if not passed:
				return false

		return true

	return true


## Try to execute an action (with or without movement).
## Returns an executable AIAction or null if cannot execute.
func _try_execute_action(
	action: AIAction,
	actor: EnemyUnit,
	game_state: GameState,
	walkable_cells: Array,
	budget: ActionBudgetSystem
) -> AIAction:

	# Get movement pattern
	var movement_pattern = actor.movement_pattern
	if not movement_pattern:
		push_error("[DecisionMaker] %s has no movement pattern!" % actor.unit_name)
		return null

	# Find best target
	var target = _find_best_target(action, actor, game_state)
	if not target:
		return null

	# Try ABILITY
	if action.type == AIAction.Type.ABILITY:
		return _try_execute_ability(
			action, actor, target, game_state, walkable_cells, budget, movement_pattern
		)

	# Try BASIC ATTACK
	elif action.type == AIAction.Type.BASIC_ATTACK:
		return _try_execute_basic_attack(
			action, actor, target, game_state, walkable_cells, budget, movement_pattern
		)

	return null


## Try to execute an ability (with or without movement).
func _try_execute_ability(
	action: AIAction,
	actor: EnemyUnit,
	target: Unit,
	game_state: GameState,
	walkable_cells: Array,
	budget: ActionBudgetSystem,
	movement_pattern: MovementPattern
) -> AIAction:

	var ability = action.ability

	# Check if can use NOW (without moving)
	var valid_targets = ability.get_valid_targets(actor, game_state)
	var can_use_now = target.cell in valid_targets

	if can_use_now:
		# For projectile abilities, verify projectile will actually hit target
		if ability is RangedProjectileAttackAbility:
			# Calculate projectile path from current position
			var direction = (target.cell - actor.cell).normalized()
			var step_x = round(direction.x)
			var step_y = round(direction.y)
			var step_direction = Vector2(step_x, step_y)

			var current_cell = actor.cell
			var will_hit_target = false
			var blocked_by_unit: Unit = null
			var effective_range = ability._get_effective_range(actor)

			for i in range(effective_range):
				current_cell = current_cell + step_direction

				if not game_state.grid.is_within_bounds(current_cell):
					break

				# Check if we hit the target
				if current_cell == target.cell:
					will_hit_target = true
					break

				# Check if blocked by any unit
				var unit_at_cell = game_state.get_unit_at(current_cell)
				if unit_at_cell:
					blocked_by_unit = unit_at_cell
					break  # Blocked before reaching target

			if not will_hit_target:
				if OS.is_debug_build():
					var blocked_by = blocked_by_unit.unit_name if blocked_by_unit else "out of bounds"
					AILogger.log_projectile_validation(actor.cell, target.cell, false, blocked_by)
				return null

			# Also check if friendlies are in the path
			if _is_projectile_path_blocked_by_friendlies(actor, target.cell, ability, game_state):
				if OS.is_debug_build():
					AILogger.log_projectile_validation(actor.cell, target.cell, false, "", true)
				return null

			if OS.is_debug_build():
				AILogger.log_projectile_validation(actor.cell, target.cell, true)

		# Check if we should reposition first to maintain ideal distance
		var ideal_position = movement_pattern.calculate_ideal_position(
			actor.cell, target.cell, walkable_cells, game_state, actor, ability, null
		)

		# If movement pattern wants us elsewhere AND we can afford to move
		if ideal_position != actor.cell and budget.can_afford(2):
			# Try to move and use ability from better position
			var exec_cell = tactical_pathfinder.find_execution_position(
				actor, ability, target, walkable_cells, game_state, movement_pattern
			)
			# Only move if we found a valid better position
			if exec_cell != Vector2.INF and exec_cell != actor.cell:
				# Verify target is still reachable from that position
				if _can_reach_target_from_position(exec_cell, target.cell, ability, actor, game_state):
					return _create_action(AIAction.Type.ABILITY, action, target.cell, 2, exec_cell)

		# Either at ideal position, can't afford to move, or no better position - use ability now
		return _create_action(AIAction.Type.ABILITY, action, target.cell, 1, actor.cell)

	# Can't use now, try after moving
	if budget.can_afford(2):
		var exec_cell = tactical_pathfinder.find_execution_position(
			actor, ability, target, walkable_cells, game_state, movement_pattern
		)
		if exec_cell != Vector2.INF and exec_cell != actor.cell:
			return _create_action(AIAction.Type.ABILITY, action, target.cell, 2, exec_cell)

		# Pathfinder couldn't find ideal position, try relaxed search
		# Find ANY position where we can execute the attack, ignoring ideal distance
		exec_cell = _find_any_attack_position(actor, ability, target, walkable_cells, game_state)
		if exec_cell != Vector2.INF and exec_cell != actor.cell:
			if OS.is_debug_build():
				print("  → Using relaxed search: attack from %s (not ideal, but works)" % exec_cell)
			return _create_action(AIAction.Type.ABILITY, action, target.cell, 2, exec_cell)

	# Can't execute this turn, try moving closer
	return _try_fallback_movement(action, actor, target, walkable_cells, budget, game_state, movement_pattern)


## Try to execute a basic attack (with or without movement).
func _try_execute_basic_attack(
	action: AIAction,
	actor: EnemyUnit,
	target: Unit,
	game_state: GameState,
	walkable_cells: Array,
	budget: ActionBudgetSystem,
	movement_pattern: MovementPattern
) -> AIAction:

	var basic_attack = action.basic_attack

	if OS.is_debug_build():
		print("  [BasicAttack] Evaluating from %s to %s" % [actor.cell, target.cell])

	# Check if can attack NOW (without moving)
	var can_attack_now = basic_attack.can_target(actor.cell, target.cell, game_state)

	if OS.is_debug_build():
		print("  [BasicAttack] Can attack now: %s" % can_attack_now)

	if can_attack_now:
		# Check if we should reposition first to maintain ideal distance
		var ideal_position = movement_pattern.calculate_ideal_position(
			actor.cell, target.cell, walkable_cells, game_state, actor, null, basic_attack
		)

		# If movement pattern wants us elsewhere AND we can afford to move
		if ideal_position != actor.cell and budget.can_afford(2):
			# Try to move and attack from better position
			var exec_cell = tactical_pathfinder.find_basic_attack_position(
				actor, basic_attack, target, walkable_cells, game_state, movement_pattern
			)
			# Only move if we found a valid better position
			if exec_cell != Vector2.INF and exec_cell != actor.cell:
				# Verify we can actually attack from that position
				if basic_attack.can_target(exec_cell, target.cell, game_state):
					return _create_action(AIAction.Type.BASIC_ATTACK, action, target.cell, 2, exec_cell)

		# Either at ideal position, can't afford to move, or no better position - attack now
		return _create_action(AIAction.Type.BASIC_ATTACK, action, target.cell, 1, actor.cell)

	# Can't attack now, try after moving
	if OS.is_debug_build():
		print("  [BasicAttack] Can't attack now, trying after movement (budget: %s)" % budget.can_afford(2))

	if budget.can_afford(2):
		var exec_cell = tactical_pathfinder.find_basic_attack_position(
			actor, basic_attack, target, walkable_cells, game_state, movement_pattern
		)
		if OS.is_debug_build():
			print("  [BasicAttack] Pathfinder returned: %s" % exec_cell)

		if exec_cell != Vector2.INF and exec_cell != actor.cell:
			if OS.is_debug_build():
				print("  [BasicAttack] ✓ Found position via pathfinder: %s" % exec_cell)
			return _create_action(AIAction.Type.BASIC_ATTACK, action, target.cell, 2, exec_cell)

		# Pathfinder couldn't find ideal position, try relaxed search
		# Find ANY position where we can attack, ignoring ideal distance
		if OS.is_debug_build():
			print("  [BasicAttack] Pathfinder failed, trying relaxed search...")

		exec_cell = _find_any_basic_attack_position(actor, basic_attack, target, walkable_cells, game_state)
		if OS.is_debug_build():
			print("  [BasicAttack] Relaxed search returned: %s" % exec_cell)

		if exec_cell != Vector2.INF and exec_cell != actor.cell:
			if OS.is_debug_build():
				print("  [BasicAttack] ✓ Using relaxed search: attack from %s (not ideal, but works)" % exec_cell)
			return _create_action(AIAction.Type.BASIC_ATTACK, action, target.cell, 2, exec_cell)

	# Can't attack this turn, try moving closer
	if OS.is_debug_build():
		print("  [BasicAttack] No attack position found, falling back to movement")
	return _try_fallback_movement(action, actor, target, walkable_cells, budget, game_state, movement_pattern)


## Helper: Create an action with the specified parameters
func _create_action(
	action_type: AIAction.Type,
	source_action: AIAction,
	target_cell: Vector2,
	cost: int,
	move_to_cell: Vector2
) -> AIAction:
	var exec_action = AIAction.new()
	exec_action.type = action_type
	exec_action.priority = source_action.priority
	exec_action.cost = cost
	exec_action.target_cell = target_cell

	# Copy type-specific data
	match action_type:
		AIAction.Type.ABILITY:
			exec_action.ability = source_action.ability
			exec_action.ability_index = source_action.ability_index
		AIAction.Type.BASIC_ATTACK:
			exec_action.basic_attack = source_action.basic_attack

	# Set movement if needed
	if cost > 1 or move_to_cell != Vector2.INF:
		exec_action.move_to_cell = move_to_cell

	return exec_action


## Helper: Try to move closer to target (fallback when can't execute this turn)
func _try_fallback_movement(
	action: AIAction,
	actor: Unit,
	target: Unit,
	walkable_cells: Array,
	budget: ActionBudgetSystem,
	game_state: GameState,
	movement_pattern: MovementPattern
) -> AIAction:
	if not budget.can_afford(1):
		return null

	var ideal_cell = movement_pattern.calculate_ideal_position(
		actor.cell, target.cell, walkable_cells, game_state, actor,
		action.ability if action.type == AIAction.Type.ABILITY else null,
		action.basic_attack if action.type == AIAction.Type.BASIC_ATTACK else null
	)

	# If ideal position is different from current, move there
	if ideal_cell != Vector2.INF and ideal_cell != actor.cell:
		var move_action = AIAction.new()
		move_action.type = AIAction.Type.MOVE
		move_action.priority = action.priority - 10  # Lower priority (setup move)
		move_action.cost = 1
		move_action.move_to_cell = ideal_cell
		return move_action

	# If movement pattern says stay put, but we still can't execute action,
	# just move closer to target as last resort
	if not walkable_cells.is_empty():
		var closest_cell = _get_closest_to_target(walkable_cells, target.cell, game_state)
		if closest_cell != Vector2.INF and closest_cell != actor.cell:
			var move_action = AIAction.new()
			move_action.type = AIAction.Type.MOVE
			move_action.priority = action.priority - 20  # Even lower priority (desperate move)
			move_action.cost = 1
			move_action.move_to_cell = closest_cell
			return move_action

	return null


## Helper: Get closest cell to target from a list
func _get_closest_to_target(
	cells: Array,
	target_cell: Vector2,
	game_state: GameState
) -> Vector2:
	if cells.is_empty():
		return Vector2.INF

	var best_cell = cells[0]
	var best_distance = game_state.get_distance(best_cell, target_cell)

	for cell in cells:
		var distance = game_state.get_distance(cell, target_cell)
		if distance < best_distance:
			best_distance = distance
			best_cell = cell

	return best_cell


## Helper: Check if an ability can reach target from a specific position.
## Similar to projectile validation but simpler - just checks if ability would work.
func _can_reach_target_from_position(
	from_cell: Vector2,
	target_cell: Vector2,
	ability: Ability,
	actor: Unit,
	game_state: GameState
) -> bool:
	# For projectile abilities, verify the projectile will hit
	if ability is RangedProjectileAttackAbility:
		var direction = (target_cell - from_cell).normalized()
		var step_x = round(direction.x)
		var step_y = round(direction.y)
		var step_direction = Vector2(step_x, step_y)

		var current_cell = from_cell
		var effective_range = ability._get_effective_range(actor)

		for i in range(effective_range):
			current_cell = current_cell + step_direction

			if not game_state.grid.is_within_bounds(current_cell):
				return false

			if current_cell == target_cell:
				return true  # Projectile hits target

			var unit_at_cell = game_state.get_unit_at(current_cell)
			if unit_at_cell:
				return false  # Blocked before reaching target

		return false  # Didn't hit target

	# For other abilities, just check range
	var distance = game_state.get_distance(from_cell, target_cell)
	var effective_range = ability._get_effective_range(actor)
	var effective_min_range = ability._get_effective_min_range(actor)
	return distance >= effective_min_range and distance <= effective_range


## Find ANY position where we can execute an ability, ignoring movement pattern preferences.
## This is a relaxed search that prioritizes "can attack at all" over "ideal positioning".
func _find_any_attack_position(
	actor: Unit,
	ability: Ability,
	target: Unit,
	walkable_cells: Array,
	game_state: GameState
) -> Vector2:

	var target_cell = target.cell
	var best_cell = Vector2.INF
	var best_score = -INF

	# Try all walkable cells
	for cell in walkable_cells:
		# Can we use ability from this cell?
		if not _can_reach_target_from_position(cell, target_cell, ability, actor, game_state):
			continue

		var distance = game_state.get_distance(cell, target_cell)
		var score = 0.0

		# For projectile abilities, prefer moderate distances (not adjacent)
		if ability is RangedProjectileAttackAbility:
			if distance == 1:
				score = 20.0  # Adjacent is viable but not preferred
			elif distance >= 2 and distance <= 4:
				score = 100.0 - abs(distance - 3) * 10  # Prefer distance 3, then 2/4
			else:
				score = 50.0  # Far is okay
		else:
			# For non-projectile abilities, closer is fine
			score = 100.0 - distance

		if score > best_score:
			best_score = score
			best_cell = cell

	return best_cell


## Find ANY position where we can execute a basic attack, ignoring movement pattern preferences.
## This is a relaxed search that prioritizes "can attack at all" over "ideal positioning".
func _find_any_basic_attack_position(
	actor: Unit,
	basic_attack: BasicAttack,
	target: Unit,
	walkable_cells: Array,
	game_state: GameState
) -> Vector2:

	var target_cell = target.cell
	var best_cell = Vector2.INF
	var best_score = -INF

	# Try all walkable cells
	for cell in walkable_cells:
		# Can we attack from this cell?
		if not basic_attack.can_target(cell, target_cell, game_state):
			continue

		var distance = game_state.get_distance(cell, target_cell)
		var score = 0.0

		# For ranged projectile attacks, prefer moderate distances (not adjacent)
		if basic_attack.attack_type == BasicAttack.AttackType.RANGED_PROJECTILE:
			if distance == 1:
				score = 20.0  # Adjacent is viable but not preferred
			elif distance >= 2 and distance <= 4:
				score = 100.0 - abs(distance - 3) * 10  # Prefer distance 3, then 2/4
			else:
				score = 50.0  # Far is okay
		else:
			# For melee/direct attacks, closer is fine
			score = 100.0 - distance

		if score > best_score:
			best_score = score
			best_cell = cell

	return best_cell


## Check if a projectile path is blocked by friendly units.
## Returns true if any friendly unit is in the projectile path.
func _is_projectile_path_blocked_by_friendlies(
	caster: Unit,
	target_cell: Vector2,
	ability: Ability,
	game_state: GameState
) -> bool:
	# Get the cells that would be affected by this projectile
	var affected_cells = ability.get_affected_cells(target_cell, caster.cell, game_state, caster)

	# Check if any affected cell contains a friendly unit
	for cell in affected_cells:
		var unit_at_cell = game_state.get_unit_at(cell)
		if unit_at_cell and unit_at_cell.team == caster.team and unit_at_cell != caster:
			# Friendly unit in the path!
			return true

	return false


## Find the best target for this action.
func _find_best_target(action: AIAction, actor: Unit, game_state: GameState) -> Unit:
	var enemies = game_state.player_units.duplicate()

	if enemies.is_empty():
		return null

	# Filter out stealthed and dead units
	var valid_targets = []
	for enemy in enemies:
		if enemy.is_alive() and not enemy.is_stealthed():
			valid_targets.append(enemy)

	if valid_targets.is_empty():
		if OS.is_debug_build():
			print("  → No valid targets (all dead or stealthed)")
		return null

	# Score each candidate. Base score favors closer targets; the defendable Tower
	# gets a per-enemy bias (tower_focus) plus an exposure bonus when undefended,
	# so enemies lean toward sieging the tower without ignoring nearby/blocking players.
	var best_target = null
	var best_score = -INF

	for enemy in valid_targets:
		var distance = game_state.get_distance(actor.cell, enemy.cell)
		var score = -float(distance)  # Closer = higher

		if enemy is TowerUnit:
			score += _get_tower_focus(actor)
			if _is_tower_undefended(enemy, game_state):
				score += TOWER_EXPOSURE_BONUS

		if score > best_score:
			best_score = score
			best_target = enemy

	return best_target


## Returns how strongly this actor prefers the tower (0.0 for non-EnemyUnit actors).
func _get_tower_focus(actor: Unit) -> float:
	if actor is EnemyUnit:
		return (actor as EnemyUnit).tower_focus
	return 0.0


## A tower is "undefended" when no living player unit is adjacent to it (not body-blocking).
## Undefended towers score higher, so enemies lunge when the player steps away.
func _is_tower_undefended(tower: Unit, game_state: GameState) -> bool:
	for dir in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
		var adjacent = game_state.get_unit_at(tower.cell + dir)
		if adjacent and adjacent is PlayerUnit and adjacent.is_alive():
			return false
	return true

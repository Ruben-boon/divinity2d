## Greedy priority-based action selection for AI.
## Tries actions from high to low priority, checking conditions and executability.
class_name DecisionMaker
extends RefCounted

var tactical_pathfinder: TacticalPathfinder


func _init():
	tactical_pathfinder = TacticalPathfinder.new()


## Select the next best action for the actor.
## Returns null if no valid actions remain.
func select_next_action(
	actor: EnemyUnit,
	game_state: GameState,
	walkable_cells: Array,
	budget: ActionBudgetSystem
) -> AIAction:

	# Build action pool (abilities + basic attack)
	var action_pool = _build_action_pool(actor)

	# Sort by priority (high → low)
	action_pool.sort_custom(func(a, b): return a.priority > b.priority)

	if OS.is_debug_build():
		print("\n[DecisionMaker] %s evaluating %d actions (budget: %d)" % [
			actor.unit_name, action_pool.size(), budget.get_remaining()
		])
		for i in range(action_pool.size()):
			print("  %d. Priority %d: %s" % [i + 1, action_pool[i].priority, action_pool[i].get_description()])

	# Try each action in priority order (greedy)
	for action_data in action_pool:
		# Check budget constraints
		if not _can_afford_action(action_data, budget):
			if OS.is_debug_build():
				print("  ✗ %s - Cannot afford (budget: %d)" % [action_data.get_description(), budget.get_remaining()])
			continue

		# Check conditions
		if not _check_conditions(action_data, actor, game_state):
			if OS.is_debug_build():
				print("  ✗ %s - Conditions not met" % action_data.get_description())
			continue

		# Try to execute
		var executable_action = _try_execute_action(
			action_data, actor, game_state, walkable_cells, budget
		)

		if executable_action:
			if OS.is_debug_build():
				print("  ✓ SELECTED: %s" % executable_action.get_description())
			return executable_action
		else:
			if OS.is_debug_build():
				print("  ✗ %s - Cannot execute" % action_data.get_description())

	# No valid actions
	if OS.is_debug_build():
		print("  → No valid actions remaining")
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
					print("  ✗ %s - On cooldown (%d turns remaining)" % [
						action.ability.ability_name,
						enemy.ability_cooldowns.get(action.ability_index, 0)
					])
				return false

		# THEN: Check custom conditions
		var conditions = action.metadata.get("conditions", [])

		for condition in conditions:
			if not condition.check(actor, action.ability, game_state):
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
	if target.cell in valid_targets:
		# For projectile abilities, check if path is clear of friendlies
		if ability is RangedProjectileAttackAbility:
			if _is_projectile_path_blocked_by_friendlies(actor, target.cell, ability, game_state):
				if OS.is_debug_build():
					print("  ✗ %s - Friendly blocking projectile path to %s" % [
						ability.ability_name, target.cell
					])
				# Can't shoot through friendlies - skip this
				return null

		# Can execute immediately!
		return _create_action(AIAction.Type.ABILITY, action, target.cell, 1, actor.cell)

	# Can't use now, try after moving
	if budget.can_afford(2):
		var exec_cell = tactical_pathfinder.find_execution_position(
			actor, ability, target, walkable_cells, game_state, movement_pattern
		)
		if exec_cell != Vector2.INF and exec_cell != actor.cell:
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

	# Check if can attack NOW (without moving)
	if basic_attack.can_target(actor.cell, target.cell, game_state):
		return _create_action(AIAction.Type.BASIC_ATTACK, action, target.cell, 1, actor.cell)

	# Can't attack now, try after moving
	if budget.can_afford(2):
		var exec_cell = tactical_pathfinder.find_basic_attack_position(
			actor, basic_attack, target, walkable_cells, game_state, movement_pattern
		)
		if exec_cell != Vector2.INF and exec_cell != actor.cell:
			return _create_action(AIAction.Type.BASIC_ATTACK, action, target.cell, 2, exec_cell)

	# Can't attack this turn, try moving closer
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
		actor.cell, target.cell, walkable_cells, game_state
	)

	if ideal_cell != Vector2.INF and ideal_cell != actor.cell:
		var move_action = AIAction.new()
		move_action.type = AIAction.Type.MOVE
		move_action.priority = action.priority - 10  # Lower priority (setup move)
		move_action.cost = 1
		move_action.move_to_cell = ideal_cell
		return move_action

	return null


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

	# Find closest valid target
	var best_target = valid_targets[0]
	var best_distance = game_state.get_distance(actor.cell, best_target.cell)

	for enemy in valid_targets:
		var distance = game_state.get_distance(actor.cell, enemy.cell)
		if distance < best_distance:
			best_distance = distance
			best_target = enemy

	return best_target

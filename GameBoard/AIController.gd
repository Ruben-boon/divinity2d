## AI Controller for enemy unit decision-making.
## Analyzes game state and returns actions for enemy units.
class_name AIController
extends Node

## Action types that AI can decide
enum ActionType {
	MOVE,      ## Move to a cell
	WAIT,      ## Stay in place (no valid moves)
	ATTACK     ## Future: attack a target
}

## AI behavior patterns (OLD SYSTEM - kept for backward compatibility)
enum AIBehavior {
	AGGRESSIVE,  ## Always moves toward nearest enemy
	DEFENSIVE,   ## Only moves if enemies are nearby
	SUPPORT,     ## Future: moves toward allies
	IDLE         ## Does not move
}

## Unit-specific AI memory (persists between turns).
## Maps Unit -> memory Dictionary
var unit_memory: Dictionary = {}


## Main decision-making function (SIMPLIFIED SYSTEM).
## Returns an array of action dictionaries for the given enemy unit.
## Each action costs 1 point: movement, ability, or attack intent.
## PRIORITY ORDER:
## 1. Use high-priority instant abilities if available (costs 1 action each)
## 2. Use movement-replacement abilities (dig) OR normal movement (costs 1 action)
## 3. Use remaining actions for more abilities or wait for intent
## NOTE: All abilities are telegraphed as intents (Into the Breach style), never executed immediately
func decide_actions(actor: EnemyUnit, game_state: GameState, walkable_cells: Array, combat_system: CombatSystem = null) -> Array[Dictionary]:
	var actions: Array[Dictionary] = []
	var remaining_budget = actor.action_budget
	var has_moved = false

	print("\n=== [AI_Plan] %s planning turn ===" % actor.unit_name)
	print("[AI_Plan] Position: %s" % actor.cell)
	print("[AI_Plan] Action budget: %d" % remaining_budget)
	print("[AI_Plan] Abilities count: %d" % actor.abilities.size())

	# Build priority list of all possible actions
	var possible_actions = []

	# 1. Evaluate all abilities
	if actor.abilities.size() > 0:
		print("[AI_Plan] Evaluating abilities...")
		for i in range(actor.abilities.size()):
			var ability = actor.abilities[i]
			print("  [%d] %s (priority: %d, execution_type: %s)" % [
				i,
				ability.ability_name,
				ability.ai_priority,
				["INSTANT", "MOVEMENT_REPLACEMENT", "FULL_TURN"][ability.execution_type]
			])

			# Skip if on cooldown
			if not actor.is_ability_ready(i):
				print("    ❌ On cooldown (%d turns remaining)" % actor.ability_cooldowns.get(i, 0))
				continue

			print("    ✅ Off cooldown")

			# Skip if can't use
			if not ability.can_use(actor, game_state):
				print("    ❌ Cannot use (conditions not met)")
				continue

			print("    ✅ Can use")

			# Get valid targets
			var valid_targets = ability.get_valid_targets(actor, game_state)
			print("    Valid targets: %d cells" % valid_targets.size())
			if valid_targets.is_empty():
				print("    ❌ No valid targets")
				continue

			print("    ✅ Has valid targets: %s" % str(valid_targets))

			# Find best target
			var result = _evaluate_ability(ability, actor, valid_targets, game_state, combat_system)
			print("    Best target: %s (score: %.1f)" % [result.target_cell, result.score])

			# Create action entry with priority
			var action = {
				"type": "ABILITY",
				"ability": ability,
				"ability_index": i,
				"target_cell": result.target_cell,
				"execution_type": ability.execution_type,
				"priority": result.score + ability.ai_priority,
				"is_movement": ability.execution_type == Ability.ExecutionType.MOVEMENT_REPLACEMENT
			}

			possible_actions.append(action)
			print("    ✅ Added to possible actions (total priority: %.1f)" % action.priority)

	# 2. Evaluate normal movement
	print("[AI_Plan] Evaluating normal movement...")
	var move_action = _decide_move_action(actor, game_state, walkable_cells, combat_system)
	if move_action.type == ActionType.MOVE and move_action.target_cell != actor.cell:
		move_action["priority"] = 50.0  # Base movement priority
		move_action["is_movement"] = true
		possible_actions.append(move_action)
		print("  ✅ Added MOVE to %s (priority: 50.0)" % move_action.target_cell)
	else:
		print("  ℹ️ No movement needed (already at destination or no valid moves)")

	# Sort by priority (highest first)
	print("\n[AI_Plan] Sorting %d possible actions by priority..." % possible_actions.size())
	possible_actions.sort_custom(func(a, b): return a.priority > b.priority)

	print("[AI_Plan] Sorted actions:")
	for i in range(possible_actions.size()):
		var action = possible_actions[i]
		var desc = action.ability.ability_name if action.has("ability") else "MOVE"
		var is_move_type = " (movement)" if action.is_movement else ""
		print("  [%d] %s - priority: %.1f %s" % [i, desc, action.priority, is_move_type])

	# 3. Select actions up to budget
	print("\n[AI_Plan] Selecting top %d actions..." % remaining_budget)
	for action in possible_actions:
		if remaining_budget <= 0:
			print("  ⚠️ Budget exhausted, stopping selection")
			break

		# Only allow one movement action (normal move OR movement-replacement ability)
		if action.is_movement:
			if has_moved:
				print("  ⏭️ Skipping %s - already moved" % (action.ability.ability_name if action.has("ability") else "MOVE"))
				continue  # Skip if already moved
			has_moved = true

		# Add action and consume budget
		actions.append(action)
		remaining_budget -= 1

		var action_desc = action.ability.ability_name if action.has("ability") else "MOVE"
		print("  ✅ Selected: %s (priority: %.1f, %d actions remaining)" % [action_desc, action.priority, remaining_budget])

	print("\n[AI_Plan] === %s finalized %d actions ===" % [actor.unit_name, actions.size()])
	for i in range(actions.size()):
		var action = actions[i]
		var desc = action.ability.ability_name if action.has("ability") else "MOVE"
		var target = action.target_cell
		print("  Action %d: %s → %s" % [i + 1, desc, target])

	return actions


## Legacy single-action function (backwards compatibility).
## Returns a single action dictionary for the given enemy unit.
func decide_action(actor: Unit, game_state: GameState, walkable_cells: Array, combat_system: CombatSystem = null) -> Dictionary:
	# FIRST: Check if we should move into position for a high-priority ability
	if actor is EnemyUnit and actor.abilities.size() > 0:
		var positioning_move = _try_position_for_ability(actor, game_state, walkable_cells, combat_system)
		if not positioning_move.is_empty():
			# Move into position for ability usage next turn
			print("[AI_Positioning] %s moving into position for %s next turn" % [actor.unit_name, positioning_move.ability_name])
			return positioning_move

	# SECOND: Fall back to normal behavior (attack/move)
	# All abilities are handled via intent system, not immediate execution
	# Check if unit has ai_behavior property (new modular system)
	if actor.get("ai_behavior") != null and actor.ai_behavior != null:
		# Use new modular AI system
		return _decide_action_modular(actor, game_state, walkable_cells, combat_system)
	else:
		# Fallback to old enum-based system
		return _decide_action_legacy(actor, game_state, walkable_cells, combat_system)


## NEW MODULAR SYSTEM: Uses AIBehavior and AIContext.
func _decide_action_modular(actor: Unit, game_state: GameState, walkable_cells: Array, combat_system: CombatSystem = null) -> Dictionary:
	# Create AI context
	var context = AIContext.new(game_state, combat_system)
	context.cache_walkable_cells(walkable_cells)

	# Restore unit memory (if exists)
	if actor in unit_memory:
		context.memory = unit_memory[actor]

	# Cache attackable targets
	if combat_system:
		context.cache_attackable_targets(
			combat_system.get_attackable_targets(actor, game_state)
		)

	# Cache visible enemies (player units)
	context.visible_enemies = game_state.player_units.duplicate()

	# Get unit's AI behavior (or default to Aggressive)
	var behavior = actor.ai_behavior if actor.ai_behavior else AggressiveBehavior.new()

	# Let behavior decide action
	var action = behavior.decide_action(actor, context)

	# Save unit memory
	unit_memory[actor] = context.memory

	return action


## OLD LEGACY SYSTEM: Uses enum-based behaviors.
func _decide_action_legacy(actor: Unit, game_state: GameState, walkable_cells: Array, combat_system: CombatSystem = null) -> Dictionary:
	# Default action: wait
	var action = {
		"type": ActionType.WAIT,
		"target_cell": actor.cell,
		"target_unit": null
	}

	# Determine AI behavior (hardcoded for now)
	var behavior = AIBehavior.AGGRESSIVE

	match behavior:
		AIBehavior.IDLE:
			# Stay in place
			return action

		AIBehavior.AGGRESSIVE:
			return _decide_aggressive_action(actor, game_state, walkable_cells, combat_system)

		AIBehavior.DEFENSIVE:
			return _decide_defensive_move(actor, game_state, walkable_cells)

	return action


## Aggressive AI: Attack if in range, otherwise move toward nearest player.
func _decide_aggressive_action(actor: Unit, game_state: GameState, walkable_cells: Array, combat_system: CombatSystem) -> Dictionary:
	print("[AI_Aggressive] %s at %s with %d walkable cells" % [actor.unit_name, actor.cell, walkable_cells.size()])

	var nearest_target = game_state.find_nearest_unit(actor.cell, game_state.player_units)

	if not nearest_target:
		# No targets, wait
		return {
			"type": ActionType.WAIT,
			"target_cell": actor.cell,
			"target_unit": null
		}

	# Check if we can attack any target from CURRENT position
	if combat_system:
		var attackable = combat_system.get_attackable_targets(actor, game_state)
		if not attackable.is_empty():
			print("[AI] %s can attack from current position!" % actor.unit_name)
			# Choose best target (prefer maximum range, then lowest HP as tiebreaker)
			var best_target = attackable[0]
			var best_distance = game_state.get_distance(actor.cell, best_target.cell)

			for target in attackable:
				var distance = game_state.get_distance(actor.cell, target.cell)
				print("  Can attack %s (distance: %d)" % [target.unit_name, distance])
				# Prefer targets at maximum range
				if distance > best_distance:
					best_target = target
					best_distance = distance
				elif distance == best_distance:
					# Tiebreaker: lowest HP
					if target.current_health < best_target.current_health:
						best_target = target

			print("  → Staying to attack %s from current position!" % best_target.unit_name)
			return {
				"type": ActionType.ATTACK,
				"target_cell": best_target.cell,
				"target_unit": best_target
			}
		else:
			print("[AI] %s cannot attack from current position - looking for attack positions..." % actor.unit_name)

	# Can't attack from current position, but maybe we can move to a position where we CAN attack
	if combat_system and actor.get("attack_range") and actor.attack_range > 1:
		# For ranged units, check if any walkable cell would allow us to attack
		var best_attack_position = _find_best_attack_position(actor, walkable_cells, game_state, combat_system)
		if best_attack_position != Vector2.ZERO:
			print("[AI] %s found attack position at %s - MOVING THERE!" % [actor.unit_name, best_attack_position])
			return {
				"type": ActionType.MOVE,
				"target_cell": best_attack_position,
				"target_unit": nearest_target
			}
		else:
			print("[AI] %s: No attack positions found in walkable cells" % actor.unit_name)

	# No attack position found, move toward optimal range
	var best_cell: Vector2
	if actor.get("attack_range") and actor.attack_range > 1:
		# Ranged unit - move to attack range distance
		best_cell = _find_optimal_range_cell(actor.cell, nearest_target.cell, walkable_cells, game_state, actor.attack_range)
	else:
		# Melee unit - move as close as possible
		best_cell = _find_closest_cell_to_target(actor.cell, nearest_target.cell, walkable_cells, game_state)

	return {
		"type": ActionType.MOVE,
		"target_cell": best_cell,
		"target_unit": nearest_target
	}


## Aggressive AI: Always move toward nearest player (old version, kept for compatibility).
func _decide_aggressive_move(actor: Unit, game_state: GameState, walkable_cells: Array) -> Dictionary:
	return _decide_aggressive_action(actor, game_state, walkable_cells, null)


## Defensive AI: Only move if player is nearby.
func _decide_defensive_move(actor: Unit, game_state: GameState, walkable_cells: Array) -> Dictionary:
	var nearest_target = game_state.find_nearest_unit(actor.cell, game_state.player_units)

	if not nearest_target:
		return {"type": ActionType.WAIT, "target_cell": actor.cell, "target_unit": null}

	var distance_to_target = game_state.get_distance(actor.cell, nearest_target.cell)

	# Only move if target is within detection range
	var detection_range = actor.move_range + 3
	if distance_to_target > detection_range:
		# Target too far, stay put
		return {"type": ActionType.WAIT, "target_cell": actor.cell, "target_unit": null}

	# Move toward target
	var best_cell = _find_closest_cell_to_target(actor.cell, nearest_target.cell, walkable_cells, game_state)

	return {
		"type": ActionType.MOVE,
		"target_cell": best_cell,
		"target_unit": nearest_target
	}


## Finds the walkable cell that gets closest to the target.
func _find_closest_cell_to_target(from: Vector2, target: Vector2, walkable_cells: Array, game_state: GameState) -> Vector2:
	var best_cell = from
	var best_distance = game_state.get_distance(from, target)

	for cell in walkable_cells:
		var distance = game_state.get_distance(cell, target)
		if distance < best_distance:
			best_distance = distance
			best_cell = cell

	return best_cell


## Finds a walkable cell from which the actor can attack a target.
## Calculates all cells reachable from each walkable position and finds overlaps with player positions.
## Returns the best attack position, or null if none found.
func _find_best_attack_position(actor: EnemyUnit, walkable_cells: Array, game_state: GameState, combat_system: CombatSystem) -> Vector2:
	var best_cell: Vector2 = Vector2.ZERO
	var best_score := -1.0
	var found_valid_position := false

	print("[AI_AttackPos] %s checking %d walkable cells for attack opportunities..." % [actor.unit_name, walkable_cells.size()])

	# For each player unit, check if we can move into attack range
	for player in game_state.player_units:
		print("  Checking attack opportunities against %s at %s" % [player.unit_name, player.cell])
		print("    Drawing attack lines FROM player position in all 8 directions...")

		# Calculate all cells from which we could attack this player
		# This draws lines FROM the player's position outward, stopping at blocking units
		var attackable_from_cells = _get_cells_that_can_attack_target(actor, player.cell, actor.attack_range, game_state.grid, game_state)

		print("    → Found %d theoretical attack positions (cells that can hit %s)" % [attackable_from_cells.size(), player.unit_name])
		print("    Now checking which of these %d positions are in our %d walkable cells..." % [attackable_from_cells.size(), walkable_cells.size()])

		# Find which of these theoretical attack positions are actually walkable
		for attack_cell in attackable_from_cells:
			if walkable_cells.has(attack_cell):
				# This cell is both walkable AND allows us to attack!
				# For projectile units, use diagonal-aware distance
				var distance: int
				if actor.attack_type == EnemyUnit.AttackType.RANGED_PROJECTILE:
					distance = game_state.get_diagonal_distance(attack_cell, player.cell)
				else:
					distance = game_state.get_distance(attack_cell, player.cell)

				var score := 0.0

				# Prefer maximum range attacks (safer)
				if distance == actor.attack_range:
					score = 100.0  # Perfect range
				elif distance >= actor.attack_range * 0.67:
					score = 80.0  # Good range
				else:
					score = 50.0  # Close range

				# Bonus for low HP targets
				var health_ratio = float(player.current_health) / float(player.max_health)
				score += (1.0 - health_ratio) * 20.0

				print("      Cell %s: ✅ can move here AND attack (dist:%d, score:%.1f)" % [attack_cell, distance, score])

				if score > best_score:
					best_score = score
					best_cell = attack_cell
					found_valid_position = true

	if found_valid_position:
		print("  ✅ Best attack position found: %s (score: %.1f)" % [best_cell, best_score])
		return best_cell
	else:
		print("  ❌ No valid attack positions found")
		print("     (Cannot move into attack range of any player)")
		return Vector2.ZERO


## Calculates all grid cells from which the actor could attack a specific target cell.
## Considers both straight lines and diagonal lines, respecting attack range and diagonal penalties.
## For RANGED_PROJECTILE: validates line of sight - stops at blocking units.
## For RANGED_DIRECT: ignores blocking (shoots through units).
func _get_cells_that_can_attack_target(actor: EnemyUnit, target_cell: Vector2, attack_range: int, grid: Resource, game_state: GameState) -> Array[Vector2]:
	var attackable_cells: Array[Vector2] = []

	# Check all 8 directions (4 cardinal + 4 diagonal)
	var directions = [
		Vector2(1, 0),   # Right
		Vector2(-1, 0),  # Left
		Vector2(0, 1),   # Down
		Vector2(0, -1),  # Up
		Vector2(1, 1),   # Down-Right
		Vector2(1, -1),  # Up-Right
		Vector2(-1, 1),  # Down-Left
		Vector2(-1, -1)  # Up-Left
	]

	for direction in directions:
		var is_diagonal = (direction.x != 0 and direction.y != 0)
		var effective_range = attack_range

		# Apply diagonal penalty (every 3 straight = 2 diagonal)
		if is_diagonal:
			effective_range = int(attack_range * 0.67)

		# Walk along this direction up to effective range
		var blocked = false
		for distance in range(1, effective_range + 1):
			var cell = target_cell + (direction * distance)

			# Skip if out of bounds
			if not grid.is_within_bounds(cell):
				blocked = true
				break

			# Check if this cell is blocked by another unit (only for RANGED_PROJECTILE)
			# RANGED_DIRECT ignores blocking and shoots through units
			if actor.attack_type == EnemyUnit.AttackType.RANGED_PROJECTILE:
				if game_state.is_cell_occupied(cell):
					var blocking_unit = game_state.get_unit_at(cell)
					# If there's a living unit here (not the actor itself), line is blocked
					if blocking_unit and blocking_unit.is_alive() and blocking_unit != actor:
						# Can attack from this cell (the blocker's position), but can't go further
						attackable_cells.append(cell)
						print("      Line in direction %s blocked by %s at %s (added blocker cell, stopping)" % [direction, blocking_unit.unit_name, cell])
						blocked = true
						break

			# This cell is valid and not blocked
			attackable_cells.append(cell)

	return attackable_cells


## Finds the best cell to move to while maintaining optimal attack range.
## For ranged units, prefers cells at exactly attack_range distance from target.
## Falls back to getting closer if no cells at optimal range are walkable.
func _find_optimal_range_cell(from: Vector2, target: Vector2, walkable_cells: Array, game_state: GameState, attack_range: int) -> Vector2:
	var best_cell = from
	var current_distance = game_state.get_distance(from, target)
	var best_score = -999999.0  # Start with very low score

	for cell in walkable_cells:
		var distance = game_state.get_distance(cell, target)
		var score = 0.0

		# Scoring system:
		# 1. Highest priority: cells at exactly attack_range distance
		if distance == attack_range:
			score = 1000.0
		# 2. Medium priority: cells closer to attack_range than current position
		elif distance < attack_range and distance > current_distance:
			# Getting closer but not too close
			score = 500.0 - abs(attack_range - distance) * 10.0
		# 3. Low priority: any cell that improves our position
		elif distance < current_distance:
			score = 100.0 - distance * 10.0
		# 4. Avoid getting farther away
		else:
			score = -abs(distance - attack_range) * 20.0

		if score > best_score:
			best_score = score
			best_cell = cell

	return best_cell


## Evaluates threat level around a unit (future feature).
func _evaluate_threat_level(actor: Unit, game_state: GameState) -> float:
	var threat := 0.0
	var nearby_enemies = game_state.get_units_in_range(actor.cell, 3)

	for unit in nearby_enemies:
		if unit.team != actor.team:
			threat += 1.0

	return threat


## Determines if unit should retreat (future feature).
func _should_retreat(actor: Unit, game_state: GameState) -> bool:
	# Future: Check health, threat level, etc.
	return false


# ============================================================================
# INTENT SYSTEM
# ============================================================================

## Decides what intent to show for this enemy unit.
## Called AFTER the enemy moves, shows intent for their NEXT turn.
## Returns an Intent object or null if no valid intent.
func decide_intent(actor: EnemyUnit, game_state: GameState, game_board = null, combat_system: CombatSystem = null) -> Intent:
	if not actor or not actor.is_alive():
		return null

	print("[AI_Intent] %s deciding intent (attack_type=%s)" % [actor.unit_name, EnemyUnit.AttackType.keys()[actor.attack_type]])

	# FIRST: Check if enemy has a special ability ready to use next turn
	if actor.abilities.size() > 0 and game_board:
		var ability_intent = _try_create_ability_intent(actor, game_state, game_board, combat_system)
		if ability_intent:
			print("[AI_Intent] Creating ability intent: %s" % ability_intent.ability.ability_name)
			return ability_intent

	# SECOND: Fall back to basic attack intent
	match actor.attack_type:
		EnemyUnit.AttackType.MELEE:
			return _decide_melee_intent(actor, game_state)
		EnemyUnit.AttackType.RANGED_DIRECT:
			return _decide_ranged_direct_intent(actor, game_state)
		EnemyUnit.AttackType.RANGED_PROJECTILE:
			return _decide_ranged_projectile_intent(actor, game_state)

	return null


## Creates melee intent if adjacent to a player unit.
func _decide_melee_intent(actor: EnemyUnit, game_state: GameState) -> Intent:
	# Check all adjacent cells
	var adjacent_cells = [
		actor.cell + Vector2.LEFT,
		actor.cell + Vector2.RIGHT,
		actor.cell + Vector2.UP,
		actor.cell + Vector2.DOWN
	]

	# Find player units in adjacent cells
	for cell in adjacent_cells:
		if not game_state.grid.is_within_bounds(cell):
			continue

		var unit_at_cell = game_state.get_unit_at(cell)
		if unit_at_cell and unit_at_cell.team == Unit.Team.PLAYER:
			# Found a player adjacent - create melee intent targeting that cell
			# Use effective attack (includes status effects like buffs/debuffs)
			var damage = actor.get_effective_attack()
			return MeleeIntent.new(actor, cell, damage)

	# No adjacent targets
	return null


## Creates ranged direct intent targeting nearest player.
func _decide_ranged_direct_intent(actor: EnemyUnit, game_state: GameState) -> Intent:
	print("[AI_RangedDirect] %s at %s deciding ranged direct attack..." % [actor.unit_name, actor.cell])

	# Log all player units for debugging
	print("  All player units:")
	for player in game_state.player_units:
		var dist = game_state.get_distance(actor.cell, player.cell)
		print("    - %s at %s (distance: %d)" % [player.unit_name, player.cell, dist])

	# Find nearest player
	var nearest_target = game_state.find_nearest_unit(actor.cell, game_state.player_units)
	if not nearest_target:
		print("  ❌ No player targets found")
		return null

	print("  → Selected nearest target: %s at %s" % [nearest_target.unit_name, nearest_target.cell])

	# Check if in range (accounting for diagonal reduction)
	var distance = game_state.get_distance(actor.cell, nearest_target.cell)
	var effective_range = actor.attack_range

	# For diagonal attacks, reduce range by 33%
	var dx = abs(nearest_target.cell.x - actor.cell.x)
	var dy = abs(nearest_target.cell.y - actor.cell.y)
	var is_diagonal = (dx == dy and dx > 0)

	if is_diagonal:
		effective_range = int(actor.attack_range * 0.67)
		print("  Diagonal attack detected (dx=%d, dy=%d)" % [dx, dy])
		print("  Range: %d → %d (33%% reduction)" % [actor.attack_range, effective_range])
	else:
		print("  Straight attack (dx=%d, dy=%d)" % [dx, dy])
		print("  Range: %d" % effective_range)

	print("  Distance to target: %d" % distance)

	if distance > effective_range:
		print("  ❌ Out of range (distance %d > effective range %d)" % [distance, effective_range])
		return null

	print("  ✅ In range! Creating intent targeting %s" % nearest_target.cell)
	# Create intent targeting the player's cell
	# Use effective attack (includes status effects like buffs/debuffs)
	var damage = actor.get_effective_attack()
	return RangedDirectIntent.new(actor, nearest_target.cell, damage)


## Creates ranged projectile intent with path calculation.
func _decide_ranged_projectile_intent(actor: EnemyUnit, game_state: GameState) -> Intent:
	# Find nearest player
	var nearest_target = game_state.find_nearest_unit(actor.cell, game_state.player_units)
	if not nearest_target:
		return null

	# Check if in range using diagonal-aware distance (matches validation in RangedProjectileIntent)
	var distance = game_state.get_diagonal_distance(actor.cell, nearest_target.cell)
	if distance > actor.attack_range:
		return null

	# Create projectile intent targeting the player's cell
	# The intent will calculate the actual path and find blocking units
	# Use effective attack (includes status effects like buffs/debuffs)
	var damage = actor.get_effective_attack()
	var intent = RangedProjectileIntent.new(actor, nearest_target.cell, damage)

	# Give it the game state for initial path calculation
	intent.cached_game_state = game_state
	intent.projectile_path = intent.calculate_projectile_path(game_state)

	return intent


# ==============================================================================
# ENEMY ABILITY SYSTEM
# ==============================================================================

## Checks if the AI should move into position for a high-priority ability next turn.
## Returns a MOVE action dict if positioning is beneficial, otherwise empty dict.
## This implements the 2-turn setup: Turn 1 = Move into position, Turn 2 = Use ability
func _try_position_for_ability(enemy: EnemyUnit, game_state: GameState, walkable_cells: Array, combat_system: CombatSystem) -> Dictionary:
	# Sort abilities by priority
	var sorted_abilities = []
	for i in range(enemy.abilities.size()):
		sorted_abilities.append({"index": i, "ability": enemy.abilities[i]})
	sorted_abilities.sort_custom(func(a, b): return a.ability.ai_priority > b.ability.ai_priority)

	# Check the highest priority ability that requires movement
	for entry in sorted_abilities:
		var i = entry.index
		var ability = entry.ability

		# Skip if on cooldown
		if not enemy.is_ability_ready(i):
			continue

		# Skip if ability can't be used
		if not ability.can_use(enemy, game_state):
			continue

		# Get valid targets (positions to move to for movement-based abilities)
		var valid_targets = ability.targeting_pattern.get_valid_targets(
			enemy.cell, enemy, game_state, ability.range
		)

		if valid_targets.is_empty():
			continue

		# Find best target
		var result = _evaluate_ability(ability, enemy, valid_targets, game_state, combat_system)
		var target_cell = result.target_cell

		# ✅ EXPLICIT INTERFACE: Check if movement is required using targeting pattern
		var needs_movement = ability.targeting_pattern.requires_movement_to(target_cell, enemy.cell)

		# If this high-priority ability needs movement, move into position NOW
		if needs_movement:
			print("[AI_Positioning] Found high-priority ability requiring movement:")
			print("  Ability: %s (priority: %d)" % [ability.ability_name, ability.ai_priority])
			print("  Current position: %s" % enemy.cell)
			print("  Target position: %s" % target_cell)

			# Return a MOVE action to the target position
			return {
				"type": ActionType.MOVE,
				"target_cell": target_cell,
				"target_unit": null,
				"ability_name": ability.ability_name  # For logging
			}

	# No high-priority positioning needed
	return {}


## [DEPRECATED - NO LONGER USED]
## This function was used for immediate ability execution, but has been removed.
## All abilities now use the intent system (Into the Breach style).
## Kept for reference/debugging, but not called in decide_action().
##
## Evaluates all available abilities and returns best ability action, or empty dict.
## Abilities are prioritized by ai_priority, cooldown status, and target availability.
func _try_use_ability(enemy: EnemyUnit, game_state: GameState, combat_system: CombatSystem) -> Dictionary:
	print("[_try_use_ability] Evaluating abilities for %s" % enemy.unit_name)
	print("  Total abilities: %d" % enemy.abilities.size())

	# Sort abilities by priority (highest first)
	var sorted_abilities = []
	for i in range(enemy.abilities.size()):
		sorted_abilities.append({"index": i, "ability": enemy.abilities[i]})

	sorted_abilities.sort_custom(func(a, b): return a.ability.ai_priority > b.ability.ai_priority)
	print("  Sorted by priority:")
	for entry in sorted_abilities:
		print("    [%d] %s (priority: %d)" % [entry.index, entry.ability.ability_name, entry.ability.ai_priority])

	# Evaluate abilities in priority order - USE FIRST VALID ONE
	for entry in sorted_abilities:
		var i = entry.index
		var ability = entry.ability
		print("  Checking [%d] %s (priority: %d)" % [i, ability.ability_name, ability.ai_priority])

		# Skip if on cooldown
		if not enemy.is_ability_ready(i):
			print("    ❌ On cooldown")
			continue

		print("    ✅ Off cooldown")

		# Skip if ability can't be used
		if not ability.can_use(enemy, game_state):
			print("    ❌ Cannot use (conditions not met)")
			continue

		print("    ✅ Can use")

		# Get valid targets for this ability
		print("    Getting valid targets...")
		var valid_targets = ability.targeting_pattern.get_valid_targets(
			enemy.cell, enemy, game_state, ability.range
		)

		print("    Valid targets: %d" % valid_targets.size())
		if valid_targets.is_empty():
			print("    ❌ No valid targets")
			continue

		print("    ✅ Has valid targets")

		# Find best target for this ability
		var result = _evaluate_ability(ability, enemy, valid_targets, game_state, combat_system)
		print("    Best target: %s (score: %.1f)" % [result.target_cell, result.score])

		var target_cell = result.target_cell

		# ✅ EXPLICIT INTERFACE: Check if movement is required using targeting pattern
		var needs_movement = ability.targeting_pattern.requires_movement_to(target_cell, enemy.cell)

		# DESIGN RULE: Movement-based abilities should always be telegraphed as intents
		# This gives players time to react (Into the Breach style)
		# Only self-buffs and abilities from current position execute immediately
		if needs_movement:
			print("    ⏭️ SKIPPING immediate execution - ability requires movement (will telegraph as intent)")
			print("       This gives players a turn to react (Into the Breach style)")
			continue  # Try next ability in priority order

		# FIRST VALID NON-MOVEMENT ABILITY WINS (priority-based, not score-based)
		print("    ✅ USING THIS ABILITY immediately (no movement required)")
		print("[AI_Ability] %s uses %s on %s (score: %.1f, needs_movement: %s)" % [
			enemy.unit_name, ability.ability_name, target_cell, result.score, needs_movement
		])

		var action = {
			"type": "ABILITY",
			"ability": ability,
			"ability_index": i,
			"target_cell": target_cell
		}

		return action

	# No usable abilities - return empty dictionary
	print("  ❌ No usable abilities found")
	return {}


## Evaluates an ability and finds the best target cell.
## Returns {score: float, target_cell: Vector2}
func _evaluate_ability(ability: Ability, enemy: EnemyUnit, valid_targets: Array[Vector2], game_state: GameState, combat_system: CombatSystem) -> Dictionary:
	var best_target = null
	var best_score = -999999.0

	# Try each valid target
	for target_cell in valid_targets:
		var score = _score_ability_target(ability, enemy, target_cell, game_state, combat_system)

		if score > best_score:
			best_score = score
			best_target = target_cell

	return {
		"score": best_score,
		"target_cell": best_target
	}


## Scores a specific ability + target combination.
## Higher score = better choice for AI.
func _score_ability_target(ability: Ability, enemy: EnemyUnit, target_cell: Vector2, game_state: GameState, combat_system: CombatSystem) -> float:
	var score = 0.0

	# Base score from ability's ai_priority (0-100)
	score += ability.ai_priority

	# Get all affected cells
	var affected_cells = ability.targeting_pattern.get_affected_cells(
		target_cell, enemy.cell, game_state
	)

	# Count affected units
	var player_units_hit = 0
	var ally_units_hit = 0
	var total_damage_potential = 0

	for cell in affected_cells:
		var unit_at_cell = game_state.get_unit_at(cell)
		if unit_at_cell and unit_at_cell.is_alive():
			if unit_at_cell.team == Unit.Team.PLAYER:
				player_units_hit += 1
				# Estimate damage from effects
				for effect in ability.effects:
					if effect is DamageEffect:
						total_damage_potential += effect.amount
			elif unit_at_cell.team == Unit.Team.ENEMY:
				ally_units_hit += 1

	# Reward hitting multiple players
	score += player_units_hit * 15.0

	# Reward high damage potential
	score += total_damage_potential * 5.0

	# Penalize hitting allies (unless it's a healing/buff ability)
	var is_beneficial = false
	for effect in ability.effects:
		if effect is HealEffect or effect is ApplyStatusEffect:
			var status_effect = effect.status_effect if effect is ApplyStatusEffect else null
			if status_effect and status_effect.is_buff:
				is_beneficial = true
				break

	if not is_beneficial:
		score -= ally_units_hit * 20.0
	else:
		# For beneficial abilities, prefer hitting low HP allies
		score += ally_units_hit * 25.0

	# Prefer closer targets (slight bonus)
	var distance = abs(target_cell.x - enemy.cell.x) + abs(target_cell.y - enemy.cell.y)
	score -= distance * 2.0

	return score


## Tries to find a movement-replacement ability (dig, teleport).
## Returns action dict if found, empty dict otherwise.
func _try_movement_replacement_ability(enemy: EnemyUnit, game_state: GameState, combat_system: CombatSystem) -> Dictionary:
	# Sort abilities by priority
	var sorted_abilities = []
	for i in range(enemy.abilities.size()):
		sorted_abilities.append({"index": i, "ability": enemy.abilities[i]})
	sorted_abilities.sort_custom(func(a, b): return a.ability.ai_priority > b.ability.ai_priority)

	# Check for movement-replacement abilities
	for entry in sorted_abilities:
		var i = entry.index
		var ability = entry.ability

		# Skip if not movement-replacement
		if ability.execution_type != Ability.ExecutionType.MOVEMENT_REPLACEMENT:
			continue

		# Skip if on cooldown
		if not enemy.is_ability_ready(i):
			continue

		# Skip if can't use
		if not ability.can_use(enemy, game_state):
			continue

		# Get valid targets
		var valid_targets = ability.get_valid_targets(enemy, game_state)
		if valid_targets.is_empty():
			continue

		# Find best target
		var result = _evaluate_ability(ability, enemy, valid_targets, game_state, combat_system)

		return {
			"type": "ABILITY",
			"ability": ability,
			"ability_index": i,
			"target_cell": result.target_cell,
			"execution_type": Ability.ExecutionType.MOVEMENT_REPLACEMENT
		}

	return {}


## Decides movement action (extracted from decide_action for reuse).
func _decide_move_action(actor: Unit, game_state: GameState, walkable_cells: Array, combat_system: CombatSystem) -> Dictionary:
	# Check if unit has ai_behavior property (new modular system)
	if actor.get("ai_behavior") != null and actor.ai_behavior != null:
		# Use new modular AI system
		return _decide_action_modular(actor, game_state, walkable_cells, combat_system)
	else:
		# Fallback to old enum-based system
		return _decide_action_legacy(actor, game_state, walkable_cells, combat_system)


## Tries to create an ability intent for next turn.
## Returns AbilityIntent if an ability will be ready, otherwise null.
func _try_create_ability_intent(enemy: EnemyUnit, game_state: GameState, game_board, combat_system: CombatSystem) -> Intent:
	print("[_try_create_ability_intent] Evaluating abilities for %s intent" % enemy.unit_name)
	var best_ability = null
	var best_ability_index = -1
	var best_target = null
	var best_score = -999999.0

	# Evaluate each ability
	for i in range(enemy.abilities.size()):
		var ability = enemy.abilities[i]
		print("  [%d] %s (cooldown_next_turn: %d)" % [i, ability.ability_name, enemy.ability_cooldowns.get(i, 0) - 1])

		# Check if ability will be ready NEXT turn
		var cooldown_next_turn = enemy.ability_cooldowns.get(i, 0) - 1
		if cooldown_next_turn > 0:
			print("    ❌ Still on cooldown next turn")
			continue  # Still on cooldown next turn

		# Check if ability can be used
		if not ability.can_use(enemy, game_state):
			print("    ❌ Cannot use (conditions not met)")
			continue

		# Get valid targets for this ability
		var valid_targets = ability.targeting_pattern.get_valid_targets(
			enemy.cell, enemy, game_state, ability.range
		)

		print("    Valid targets: %d" % valid_targets.size())
		if valid_targets.is_empty():
			print("    ❌ No valid targets")
			continue

		# Check if this ability requires movement to execute
		# Movement-based abilities (like Swipe) can and should be used as intents!
		# The intent system will handle moving + executing on the next turn.
		# No filtering needed here - all abilities that pass can_use() are valid for intents.

		# Evaluate this ability + find best target
		var result = _evaluate_ability(ability, enemy, valid_targets, game_state, combat_system)

		if result.score > best_score:
			best_score = result.score
			best_ability = ability
			best_ability_index = i
			best_target = result.target_cell

	# If found a good ability to use next turn, create intent
	if best_ability and best_target != null:
		print("[AI_AbilityIntent] %s will use %s next turn on %s (score: %.1f)" % [
			enemy.unit_name, best_ability.ability_name, best_target, best_score
		])

		return AbilityIntent.new(enemy, best_ability, best_ability_index, best_target, game_board)

	# No usable abilities next turn
	return null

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


## Main decision-making function (NEW MODULAR SYSTEM).
## Returns an action dictionary for the given enemy unit.
func decide_action(actor: Unit, game_state: GameState, walkable_cells: Array, combat_system: CombatSystem = null) -> Dictionary:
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
	var nearest_target = game_state.find_nearest_unit(actor.cell, game_state.player_units)

	if not nearest_target:
		# No targets, wait
		return {
			"type": ActionType.WAIT,
			"target_cell": actor.cell,
			"target_unit": null
		}

	# Check if we can attack any target
	if combat_system:
		var attackable = combat_system.get_attackable_targets(actor, game_state)
		if not attackable.is_empty():
			# Choose best target (lowest HP)
			var best_target = attackable[0]
			for target in attackable:
				if target.current_health < best_target.current_health:
					best_target = target

			return {
				"type": ActionType.ATTACK,
				"target_cell": best_target.cell,
				"target_unit": best_target
			}

	# Can't attack, move toward nearest enemy
	var best_cell = _find_closest_cell_to_target(actor.cell, nearest_target.cell, walkable_cells, game_state)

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
func decide_intent(actor: EnemyUnit, game_state: GameState) -> Intent:
	if not actor or not actor.is_alive():
		return null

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
			return MeleeIntent.new(actor, cell, actor.attack_damage)

	# No adjacent targets
	return null


## Creates ranged direct intent targeting nearest player.
func _decide_ranged_direct_intent(actor: EnemyUnit, game_state: GameState) -> Intent:
	# Find nearest player
	var nearest_target = game_state.find_nearest_unit(actor.cell, game_state.player_units)
	if not nearest_target:
		return null

	# Check if in range
	var distance = game_state.get_distance(actor.cell, nearest_target.cell)
	if distance > actor.attack_range:
		return null

	# Create intent targeting the player's cell
	return RangedDirectIntent.new(actor, nearest_target.cell, actor.attack_damage)


## Creates ranged projectile intent with path calculation.
func _decide_ranged_projectile_intent(actor: EnemyUnit, game_state: GameState) -> Intent:
	# Find nearest player
	var nearest_target = game_state.find_nearest_unit(actor.cell, game_state.player_units)
	if not nearest_target:
		return null

	# Check if in range (straight line distance, not Manhattan)
	var distance = game_state.get_distance(actor.cell, nearest_target.cell)
	if distance > actor.attack_range:
		return null

	# Create projectile intent targeting the player's cell
	# The intent will calculate the actual path and find blocking units
	var intent = RangedProjectileIntent.new(actor, nearest_target.cell, actor.attack_damage)

	# Give it the game state for initial path calculation
	intent.cached_game_state = game_state
	intent.projectile_path = intent.calculate_projectile_path(game_state)

	return intent

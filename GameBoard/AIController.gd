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

## AI behavior patterns
enum AIBehavior {
	AGGRESSIVE,  ## Always moves toward nearest enemy
	DEFENSIVE,   ## Only moves if enemies are nearby
	SUPPORT,     ## Future: moves toward allies
	IDLE         ## Does not move
}


## Main decision-making function.
## Returns an action dictionary for the given enemy unit.
func decide_action(actor: Unit, game_state: GameState, walkable_cells: Array, combat_system: CombatSystem = null) -> Dictionary:
	# Default action: wait
	var action = {
		"type": ActionType.WAIT,
		"target_cell": actor.cell,
		"target_unit": null
	}

	# Determine AI behavior (future: read from unit property)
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

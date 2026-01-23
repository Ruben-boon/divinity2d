## Evaluates movement options and generates scored action candidates.
class_name MovementEvaluator
extends RefCounted

var target_evaluator: TargetEvaluator


func _init():
	target_evaluator = TargetEvaluator.new()


func evaluate_all(actor: EnemyUnit, context: AIContext) -> Array[ScoredAction]:
	var actions: Array[ScoredAction] = []

	var walkable = context.walkable_cells
	if walkable.is_empty():
		return actions

	# Select interesting positions instead of evaluating all walkable cells
	var candidates = _select_interesting_positions(actor, walkable, context)

	for cell in candidates:
		var action = ScoredAction.new()
		action.type = ScoredAction.Type.MOVE
		action.target_cell = cell
		action.is_movement = true
		action.cost = 1
		action.metadata = _gather_movement_metadata(actor, cell, context)

		actions.append(action)

	return actions


func _select_interesting_positions(actor: EnemyUnit, walkable: Array, context: AIContext) -> Array[Vector2]:
	var interesting: Array[Vector2] = [actor.cell]  # Always consider staying

	# Use smart targeting instead of simple distance
	# Use context.visible_enemies to respect stealth and other visibility effects
	var best_target = target_evaluator.find_best_target(actor, context.visible_enemies, context)
	if best_target:
		# Add closest position to best target
		var closest = _find_closest_to(best_target.cell, walkable, context.game_state)
		if closest != Vector2.ZERO:
			interesting.append(closest)

		# For ranged units, add optimal range positions
		if actor.attack_range > 1:
			interesting.append_array(_find_optimal_range_positions(
				actor, best_target.cell, walkable, context.game_state
			))

	# Remove duplicates
	return _unique(interesting)


func _find_closest_to(target: Vector2, walkable: Array, game_state: GameState) -> Vector2:
	var best_cell = Vector2.ZERO
	var best_distance = INF

	for cell in walkable:
		var distance = game_state.get_distance(cell, target)
		if distance < best_distance:
			best_distance = distance
			best_cell = cell

	return best_cell


func _find_optimal_range_positions(actor: EnemyUnit, target: Vector2, walkable: Array, game_state: GameState) -> Array[Vector2]:
	var optimal: Array[Vector2] = []
	var desired_range = actor.attack_range

	for cell in walkable:
		var distance = game_state.get_distance(cell, target)
		if distance == desired_range:
			optimal.append(cell)

	return optimal


func _unique(cells: Array[Vector2]) -> Array[Vector2]:
	var seen = {}
	var result: Array[Vector2] = []

	for cell in cells:
		var key = str(cell)
		if not seen.has(key):
			seen[key] = true
			result.append(cell)

	return result


func _gather_movement_metadata(actor: EnemyUnit, cell: Vector2, context: AIContext) -> Dictionary:
	# Use smart targeting for metadata too
	# Use context.visible_enemies to respect stealth and other visibility effects
	var best_target = target_evaluator.find_best_target(actor, context.visible_enemies, context)
	var distance_to_enemy = context.game_state.get_distance(cell, best_target.cell) if best_target else 999

	var can_attack_from_here = false
	var attackable_targets = []

	if context.combat_system:
		# Temporarily pretend we're at this cell
		var original_cell = actor.cell
		actor.cell = cell
		attackable_targets = context.combat_system.get_attackable_targets(actor, context.game_state)
		actor.cell = original_cell
		can_attack_from_here = not attackable_targets.is_empty()

	return {
		"distance_to_nearest_enemy": distance_to_enemy,
		"can_attack": can_attack_from_here,
		"num_attackable": attackable_targets.size(),
		"is_max_range": (distance_to_enemy == actor.attack_range) if actor.attack_range > 1 else false,
		"is_current_pos": (cell == actor.cell)
	}

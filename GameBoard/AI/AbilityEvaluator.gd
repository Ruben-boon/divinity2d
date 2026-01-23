## Evaluates enemy abilities and generates scored action candidates.
class_name AbilityEvaluator
extends RefCounted

var target_evaluator: TargetEvaluator


func _init():
	target_evaluator = TargetEvaluator.new()


func evaluate_all(actor: EnemyUnit, context: AIContext) -> Array[ScoredAction]:
	var actions: Array[ScoredAction] = []

	for i in range(actor.abilities.size()):
		var ability = actor.abilities[i]

		# Check availability
		if not actor.is_ability_ready(i):
			continue
		if not ability.can_use(actor, context.game_state):
			continue

		# Get valid targets
		var targets = ability.get_valid_targets(actor, context.game_state)

		# Filter out targets that contain stealthed units (respect visibility)
		targets = _filter_targets_by_visibility(targets, ability, context)

		if targets.is_empty():
			continue

		# Create action for each valid target
		for target in targets:
			var action = ScoredAction.new()
			action.type = ScoredAction.Type.ABILITY
			action.ability = ability
			action.ability_index = i
			action.target_cell = target
			action.is_movement = (ability.execution_type == Ability.ExecutionType.MOVEMENT_REPLACEMENT)
			action.cost = 1
			action.metadata = _gather_metadata(ability, target, context)

			actions.append(action)

	return actions


func _gather_metadata(ability: Ability, target: Vector2, context: AIContext) -> Dictionary:
	var affected_cells = ability.get_affected_cells(target, context.actor.cell, context.game_state)
	var units_hit = _count_units_by_team(affected_cells, context.game_state)

	# Check if targets already have ally intents on them (synergy bonus!)
	var targets_with_ally_intents = _count_targets_with_ally_intents(affected_cells, context)

	# Calculate target priority bonuses
	var target_priority_bonus = _calculate_target_priority_bonus(affected_cells, context)

	return {
		"affected_cells": affected_cells,
		"players_hit": units_hit.player,
		"enemies_hit": units_hit.enemy,
		"tags": ability.tags,
		"priority": ability.ai_priority,
		"damage_potential": _estimate_damage(ability, units_hit.player),
		"distance": context.game_state.get_distance(context.actor.cell, target),
		"ally_hp_ratio": _get_lowest_ally_hp_ratio(affected_cells, context.game_state),
		"targets_with_ally_intents": targets_with_ally_intents,
		"target_priority_bonus": target_priority_bonus
	}


func _count_units_by_team(cells: Array, game_state: GameState) -> Dictionary:
	var count = {"player": 0, "enemy": 0}

	for cell in cells:
		var unit = game_state.get_unit_at(cell)
		if unit and unit.is_alive():
			if unit.team == Unit.Team.PLAYER:
				count.player += 1
			elif unit.team == Unit.Team.ENEMY:
				count.enemy += 1

	return count


func _estimate_damage(ability: Ability, targets_hit: int) -> int:
	var damage = 0

	for effect in ability.effects:
		if effect.has_method("get_damage_amount"):
			damage += effect.get_damage_amount() * targets_hit
		elif effect.get("amount") != null:
			damage += effect.amount * targets_hit

	return damage


func _get_lowest_ally_hp_ratio(cells: Array, game_state: GameState) -> float:
	var lowest_ratio = 1.0

	for cell in cells:
		var unit = game_state.get_unit_at(cell)
		if unit and unit.is_alive() and unit.team == Unit.Team.ENEMY:
			var ratio = float(unit.current_health) / float(unit.max_health)
			if ratio < lowest_ratio:
				lowest_ratio = ratio

	return lowest_ratio


func _count_targets_with_ally_intents(cells: Array, context: AIContext) -> int:
	if not context.intent_manager:
		return 0

	var count = 0

	for cell in cells:
		var target_unit = context.game_state.get_unit_at(cell)
		if not target_unit or target_unit.team != Unit.Team.PLAYER:
			continue

		# Check if any ally enemy has an intent targeting this cell
		for enemy in context.game_state.enemy_units:
			if enemy == context.actor:
				continue  # Don't count self

			if context.intent_manager.has_intent(enemy):
				var intent = context.intent_manager.get_intent(enemy)
				if intent and intent.target_cell == cell:
					count += 1
					break  # One ally intent is enough, don't double-count

	return count


## Calculate bonus score for hitting high-priority targets (low HP, controlled, etc.)
func _calculate_target_priority_bonus(cells: Array, context: AIContext) -> float:
	var bonus = 0.0

	# Collect player units in affected cells
	var player_targets: Array[Unit] = []
	for cell in cells:
		var unit = context.game_state.get_unit_at(cell)
		if unit and unit.is_alive() and unit.team == Unit.Team.PLAYER:
			player_targets.append(unit)

	if player_targets.is_empty():
		return 0.0

	# Score each target and sum bonuses
	for target in player_targets:
		var target_score = target_evaluator.score_target(context.actor, target, context)
		bonus += target_score * 0.5  # Scale down so it doesn't dominate ability priority

	return bonus


## Filters target cells to only include those that would hit visible enemies.
## Prevents targeting stealthed/invisible units with abilities.
func _filter_targets_by_visibility(target_cells: Array, ability: Ability, context: AIContext) -> Array:
	var filtered: Array = []

	for target_cell in target_cells:
		# Get affected cells for this target
		var affected = ability.get_affected_cells(target_cell, context.actor.cell, context.game_state)

		# Check if any affected cell contains a visible enemy
		var has_visible_target = false
		for cell in affected:
			var unit = context.game_state.get_unit_at(cell)
			if unit and unit.team == Unit.Team.PLAYER and unit in context.visible_enemies:
				has_visible_target = true
				break

		# Only include this target if it would hit at least one visible enemy
		if has_visible_target:
			filtered.append(target_cell)

	return filtered

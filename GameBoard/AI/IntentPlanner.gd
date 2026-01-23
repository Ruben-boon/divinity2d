## Decides which intents to telegraph to the player based on threat level.
class_name IntentPlanner
extends RefCounted

enum IntentPriority {
	CRITICAL = 1000,  # Multi-target, high damage, lethal threat
	HIGH = 500,       # Single-target damage, dangerous abilities
	MEDIUM = 250,     # Control effects, debuffs, positioning
	LOW = 100         # Buffs, minimal threat
}


func decide_intents(actor: EnemyUnit, context: AIContext, max_intents: int = 1) -> Array[Intent]:
	var candidates: Array[IntentCandidate] = []

	# Evaluate abilities that will be ready next turn
	candidates.append_array(_evaluate_ability_intents(actor, context))

	# Evaluate basic attack intents
	candidates.append_array(_evaluate_attack_intents(actor, context))

	# Score all candidates
	for candidate in candidates:
		candidate.score = _score_intent_candidate(candidate, context)

	# Sort by score (most threatening first)
	candidates.sort_custom(func(a, b): return a.score > b.score)

	# Select top N intents
	var selected_intents: Array[Intent] = []
	for i in range(min(max_intents, candidates.size())):
		var candidate = candidates[i]
		var intent = candidate.create_intent()
		if intent:
			selected_intents.append(intent)

	return selected_intents


func _score_intent_candidate(candidate: IntentCandidate, context: AIContext) -> float:
	var score = 0.0

	# Base score from priority
	score += candidate.priority

	# Damage threat score
	score += candidate.damage_potential * 20.0

	# Number of targets hit
	score += candidate.targets_hit * 30.0

	# Lethality bonus
	if candidate.can_kill:
		score += 200.0

	# Penalize control/utility if it has no damage
	if candidate.is_control and candidate.damage_potential == 0:
		score -= 100.0

	return score


func _evaluate_ability_intents(actor: EnemyUnit, context: AIContext) -> Array[IntentCandidate]:
	var candidates: Array[IntentCandidate] = []

	for i in range(actor.abilities.size()):
		var ability = actor.abilities[i]

		# Skip instant abilities - they don't show intent, they execute immediately
		if ability.execution_type == Ability.ExecutionType.INSTANT:
			continue

		# Will ability be ready next turn?
		var cooldown_next_turn = actor.ability_cooldowns.get(i, 0) - 1
		if cooldown_next_turn > 0:
			continue

		# Can ability be used?
		if not ability.can_use(actor, context.game_state):
			continue

		# Get valid targets
		var targets = ability.get_valid_targets(actor, context.game_state)
		if targets.is_empty():
			continue

		# Find best target
		var best_target = _find_best_target_for_intent(ability, targets, context)

		# Create candidate
		var candidate = IntentCandidate.new()
		candidate.type = IntentCandidate.Type.ABILITY
		candidate.caster = actor
		candidate.ability = ability
		candidate.ability_index = i
		candidate.target_cell = best_target
		candidate.priority = _classify_ability_priority(ability, context)
		candidate.damage_potential = _estimate_ability_damage(ability, best_target, context)
		candidate.targets_hit = _count_targets(ability, best_target, context)
		candidate.is_control = ("cc" in ability.tags or "control" in ability.tags)
		candidate.can_kill = _check_lethality(candidate.damage_potential, best_target, context)
		candidate.game_state = context.game_state
		candidate.game_board = context.game_board

		candidates.append(candidate)

	return candidates


func _evaluate_attack_intents(actor: EnemyUnit, context: AIContext) -> Array[IntentCandidate]:
	var candidates: Array[IntentCandidate] = []

	match actor.attack_type:
		EnemyUnit.AttackType.MELEE:
			var target = _find_adjacent_target(actor, context)
			if target != Vector2.ZERO:
				var candidate = IntentCandidate.new()
				candidate.type = IntentCandidate.Type.MELEE_ATTACK
				candidate.caster = actor
				candidate.target_cell = target
				candidate.priority = IntentPriority.HIGH
				candidate.damage_potential = actor.get_effective_attack()
				candidate.targets_hit = 1
				candidate.can_kill = _check_lethality(candidate.damage_potential, target, context)
				candidate.game_state = context.game_state
				candidates.append(candidate)

		EnemyUnit.AttackType.RANGED_DIRECT:
			var target = _find_ranged_target(actor, context, actor.attack_range)
			if target != Vector2.ZERO:
				var candidate = IntentCandidate.new()
				candidate.type = IntentCandidate.Type.RANGED_DIRECT
				candidate.caster = actor
				candidate.target_cell = target
				candidate.priority = IntentPriority.HIGH
				candidate.damage_potential = actor.get_effective_attack()
				candidate.targets_hit = 1
				candidate.can_kill = _check_lethality(candidate.damage_potential, target, context)
				candidate.game_state = context.game_state
				candidates.append(candidate)

		EnemyUnit.AttackType.RANGED_PROJECTILE:
			var target = _find_projectile_target(actor, context, actor.attack_range)
			if target != Vector2.ZERO:
				var candidate = IntentCandidate.new()
				candidate.type = IntentCandidate.Type.RANGED_PROJECTILE
				candidate.caster = actor
				candidate.target_cell = target
				candidate.priority = IntentPriority.HIGH
				candidate.damage_potential = actor.get_effective_attack()
				candidate.targets_hit = 1
				candidate.can_kill = _check_lethality(candidate.damage_potential, target, context)
				candidate.game_state = context.game_state
				candidates.append(candidate)

	return candidates


func _classify_ability_priority(ability: Ability, context: AIContext) -> int:
	var tags = ability.tags

	if "aoe" in tags or "explosive" in tags:
		return IntentPriority.CRITICAL

	if "damage" in tags or "attack" in tags:
		return IntentPriority.HIGH

	if "cc" in tags or "control" in tags or "debuff" in tags:
		return IntentPriority.MEDIUM

	if "buff" in tags or "heal" in tags:
		return IntentPriority.LOW

	# Fallback: use ai_priority
	if ability.ai_priority >= 80:
		return IntentPriority.CRITICAL
	elif ability.ai_priority >= 60:
		return IntentPriority.HIGH
	elif ability.ai_priority >= 40:
		return IntentPriority.MEDIUM
	else:
		return IntentPriority.LOW


func _find_best_target_for_intent(ability: Ability, targets: Array, context: AIContext) -> Vector2:
	var best_target = targets[0]
	var best_score = -999999.0

	for target in targets:
		var affected = ability.get_affected_cells(target, context.actor.cell, context.game_state)
		var hits = 0
		var damage = 0

		for cell in affected:
			var unit = context.game_state.get_unit_at(cell)
			if unit and unit.is_alive() and unit.team == Unit.Team.PLAYER:
				hits += 1
				damage += _estimate_ability_damage(ability, cell, context)

		var score = hits * 20.0 + damage * 5.0

		if score > best_score:
			best_score = score
			best_target = target

	return best_target


func _estimate_ability_damage(ability: Ability, target: Vector2, context: AIContext) -> int:
	var damage = 0

	for effect in ability.effects:
		if effect.has_method("get_damage_amount"):
			damage += effect.get_damage_amount()
		elif effect.get("amount") != null:
			damage += effect.amount

	return damage


func _count_targets(ability: Ability, target: Vector2, context: AIContext) -> int:
	var affected = ability.get_affected_cells(target, context.actor.cell, context.game_state)
	var count = 0

	for cell in affected:
		var unit = context.game_state.get_unit_at(cell)
		if unit and unit.is_alive() and unit.team == Unit.Team.PLAYER:
			count += 1

	return count


func _check_lethality(damage: int, target: Vector2, context: AIContext) -> bool:
	var unit = context.game_state.get_unit_at(target)
	if not unit:
		return false

	return damage >= unit.current_health


func _find_adjacent_target(actor: EnemyUnit, context: AIContext) -> Vector2:
	var adjacent_cells = [
		actor.cell + Vector2.LEFT,
		actor.cell + Vector2.RIGHT,
		actor.cell + Vector2.UP,
		actor.cell + Vector2.DOWN
	]

	for cell in adjacent_cells:
		if not context.game_state.grid.is_within_bounds(cell):
			continue

		var unit = context.game_state.get_unit_at(cell)
		# Check if unit is a visible enemy (respects stealth and other visibility effects)
		if unit and unit.team == Unit.Team.PLAYER and unit in context.visible_enemies:
			return cell

	return Vector2.ZERO


func _find_ranged_target(actor: EnemyUnit, context: AIContext, attack_range: int) -> Vector2:
	# Use visible_enemies to respect stealth and other visibility effects
	var nearest = context.game_state.find_nearest_unit(actor.cell, context.visible_enemies)
	if not nearest:
		return Vector2.ZERO

	var distance = context.game_state.get_distance(actor.cell, nearest.cell)
	var effective_range = attack_range

	# Diagonal penalty
	var dx = abs(nearest.cell.x - actor.cell.x)
	var dy = abs(nearest.cell.y - actor.cell.y)
	if dx == dy and dx > 0:
		effective_range = int(attack_range * 0.67)

	if distance <= effective_range:
		return nearest.cell

	return Vector2.ZERO


func _find_projectile_target(actor: EnemyUnit, context: AIContext, attack_range: int) -> Vector2:
	# Use visible_enemies to respect stealth and other visibility effects
	var nearest = context.game_state.find_nearest_unit(actor.cell, context.visible_enemies)
	if not nearest:
		return Vector2.ZERO

	var distance = context.game_state.get_diagonal_distance(actor.cell, nearest.cell)
	if distance <= attack_range:
		return nearest.cell

	return Vector2.ZERO

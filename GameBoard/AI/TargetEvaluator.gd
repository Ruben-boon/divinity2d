## Evaluates and scores potential targets for AI decision-making.
## Considers HP, distance, status effects, and tactical factors.
class_name TargetEvaluator
extends RefCounted


## Main entry point - finds best target from candidates.
func find_best_target(actor: EnemyUnit, candidates: Array[Unit], context: AIContext) -> Unit:
	if candidates.is_empty():
		return null

	var scored_targets: Array = []

	for target in candidates:
		if not target.is_alive():
			continue

		var score = score_target(actor, target, context)
		scored_targets.append({"unit": target, "score": score})

	if scored_targets.is_empty():
		return null

	# Sort by score descending
	scored_targets.sort_custom(func(a, b): return a.score > b.score)

	return scored_targets[0].unit


## Scores a single target based on multiple factors.
## Public so AbilityEvaluator can use it for target priority bonuses.
func score_target(actor: EnemyUnit, target: Unit, context: AIContext) -> float:
	var score = 0.0

	# Distance factor (closer is better)
	var distance = context.game_state.get_distance(actor.cell, target.cell)
	score += get_distance_score(distance)

	# HP factor (lower HP = higher priority)
	var hp_ratio = float(target.current_health) / float(target.max_health)
	score += get_low_hp_score(hp_ratio)

	# Can we kill this turn? MASSIVE bonus
	if _can_potentially_kill(actor, target, context):
		score += get_lethal_bonus()

	# Status effect priorities
	if _is_target_controlled(target):
		score += get_controlled_target_bonus()

	# Removed vulnerability check - no defense system yet
	# if _is_target_vulnerable(target):
	# 	score += get_vulnerable_target_bonus()

	# Ally focus fire bonus (other enemies already targeting this unit)
	var allies_targeting = _count_allies_targeting(target, context)
	if allies_targeting > 0:
		score += get_focus_fire_bonus() * allies_targeting

	return score


## Check if target has control status (stunned, rooted, etc.)
func _is_target_controlled(target: Unit) -> bool:
	for effect in target.status_effects:
		if effect.prevents_action or effect.prevents_movement:
			return true
	return false


## Check if target has vulnerability debuffs
## Currently unused - no defense system yet
func _is_target_vulnerable(target: Unit) -> bool:
	# Future: Check for defense-lowering debuffs
	# for effect in target.status_effects:
	# 	if effect.defense_modifier < 0:
	# 		return true
	return false


## Estimate if we can kill target this turn
func _can_potentially_kill(actor: EnemyUnit, target: Unit, context: AIContext) -> bool:
	var total_damage = 0

	# Sum damage from all ready abilities
	for i in range(actor.abilities.size()):
		if actor.is_ability_ready(i):
			var ability = actor.abilities[i]
			if _ability_can_hit(ability, actor.cell, target.cell, context):
				total_damage += _estimate_ability_damage(ability)

	# Add basic attack damage if in range
	if context.game_state.get_distance(actor.cell, target.cell) <= actor.attack_range:
		total_damage += actor.attack

	return total_damage >= target.current_health


## Check if ability can reach target
func _ability_can_hit(ability: Ability, from: Vector2, target: Vector2, context: AIContext) -> bool:
	var distance = context.game_state.get_distance(from, target)
	if distance > ability.range:
		return false

	# Check if target is in valid targets (uses targeting pattern)
	# We need a temporary unit at 'from' position to check this
	# For now, just use range check - targeting pattern validation is complex
	return true


## Estimate damage from an ability
func _estimate_ability_damage(ability: Ability) -> int:
	var damage = 0
	for effect in ability.effects:
		if effect.has_method("get_damage_amount"):
			damage += effect.get_damage_amount()
		elif effect.get("amount") != null:
			damage += effect.amount
	return damage


## Count how many allies already have intents on this target
func _count_allies_targeting(target: Unit, context: AIContext) -> int:
	if not context.intent_manager:
		return 0

	var count = 0
	for enemy in context.game_state.enemy_units:
		if enemy == context.actor:
			continue  # Don't count self

		if context.intent_manager.has_intent(enemy):
			var intent = context.intent_manager.get_intent(enemy)
			if intent and intent.target_cell == target.cell:
				count += 1

	return count


# =============================================================================
# SCORING PARAMETERS (override in subclasses for different targeting priorities)
# =============================================================================

## Distance scoring - closer is better
func get_distance_score(distance: int) -> float:
	return max(0.0, 50.0 - (distance * 3.0))


## Low HP priority - wounded targets are valuable
func get_low_hp_score(hp_ratio: float) -> float:
	return (1.0 - hp_ratio) * 80.0  # 0 HP = +80, full HP = 0


## Lethal bonus - prioritize kills
func get_lethal_bonus() -> float:
	return 200.0


## Controlled target bonus - easier to hit
func get_controlled_target_bonus() -> float:
	return 50.0


## Vulnerable target bonus - takes more damage
func get_vulnerable_target_bonus() -> float:
	return 30.0


## Focus fire bonus - coordinate with allies
func get_focus_fire_bonus() -> float:
	return 40.0

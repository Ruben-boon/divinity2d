## Base class for AI action scoring strategies.
## Override scoring methods to create different AI personalities.
class_name ActionScorer
extends RefCounted


## Main scoring entry point.
func score_action(action: ScoredAction, context: AIContext) -> float:
	match action.type:
		ScoredAction.Type.ABILITY:
			return _score_ability(action, context)
		ScoredAction.Type.MOVE:
			return _score_movement(action, context)
		ScoredAction.Type.WAIT:
			return _score_wait(action, context)
	return 0.0


## Score ability actions.
func _score_ability(action: ScoredAction, context: AIContext) -> float:
	var meta = action.metadata
	var score = 0.0

	# Check if this is a movement-replacement ability (Dig, Leap, etc.)
	var is_movement_ability = action.is_movement or ("movement" in meta.tags)

	# For movement abilities: ONLY use them if they hit enemies or get us much closer
	if is_movement_ability:
		# Must hit at least one player OR significantly close distance
		if meta.players_hit == 0:
			# No direct hits - only valuable if it closes distance significantly
			var distance_before = context.game_state.get_distance(
				context.actor.cell,
				_get_nearest_player_cell(context)
			)
			var distance_after = meta.get("distance_to_nearest_enemy", 999)
			var distance_saved = distance_before - distance_after

			# Only use movement ability if it saves at least 2 cells of distance
			if distance_saved < 2:
				return -999.0  # Extremely low score - don't use it!

	# Base priority (designer-set)
	score += meta.priority

	# Hits on player units
	score += meta.players_hit * get_player_hit_value()

	# Damage potential
	score += meta.damage_potential * get_damage_value()

	# Friendly fire penalty
	score -= meta.enemies_hit * get_friendly_fire_penalty()

	# Tag-based modifiers
	var tags = meta.tags as Array

	if "aoe" in tags:
		score += get_aoe_bonus() * meta.players_hit

	if "cc" in tags or "control" in tags:
		score += get_control_value()
		# SYNERGY BONUS: CC is much more valuable if allies already have intents on targets!
		var targets_with_intents = meta.get("targets_with_ally_intents", 0)
		if targets_with_intents > 0:
			score += get_cc_synergy_bonus() * targets_with_intents

	if "instant" in tags:
		score += get_instant_bonus()

	if "damage" in tags:
		score += meta.damage_potential * get_extra_damage_bonus()

	if "heal" in tags or "buff" in tags:
		var ally_hp_ratio = meta.get("ally_hp_ratio", 1.0)
		score += (1.0 - ally_hp_ratio) * get_heal_value()

	# Distance penalty (prefer closer targets)
	var distance = meta.get("distance", 0)
	score -= distance * get_distance_penalty()

	# Target priority bonus (low HP, controlled, etc.)
	var target_bonus = meta.get("target_priority_bonus", 0.0)
	score += target_bonus

	return score


## Score movement actions.
func _score_movement(action: ScoredAction, context: AIContext) -> float:
	var meta = action.metadata
	var score = 0.0

	# Staying put: only valuable if can attack or enemies are close
	if meta.is_current_pos:
		# Only give stay-put bonus if we can attack from here OR enemies are very close
		if meta.can_attack or meta.distance_to_nearest_enemy <= 1:
			score += get_stay_put_value()
		else:
			# Penalize staying put when enemies are far away
			score -= 20.0

	# Can attack from here?
	if meta.can_attack:
		score += get_attack_opportunity_value() * meta.num_attackable

	# Optimal range bonus (for ranged units)
	if meta.get("is_max_range", false):
		score += get_optimal_range_value()

	# Distance penalty (prefer getting closer)
	score -= meta.distance_to_nearest_enemy * get_distance_penalty()

	return score


## Score wait actions.
func _score_wait(action: ScoredAction, context: AIContext) -> float:
	return 0.0  # Waiting has no value by default


# =============================================================================
# SCORING PARAMETERS (override in subclasses for different personalities)
# =============================================================================

func get_player_hit_value() -> float:
	return 15.0

func get_damage_value() -> float:
	return 5.0

func get_friendly_fire_penalty() -> float:
	return 20.0

func get_aoe_bonus() -> float:
	return 10.0

func get_control_value() -> float:
	return 20.0

func get_instant_bonus() -> float:
	return 10.0

func get_extra_damage_bonus() -> float:
	return 2.0

func get_heal_value() -> float:
	return 50.0

func get_stay_put_value() -> float:
	return 10.0

func get_attack_opportunity_value() -> float:
	return 50.0

func get_optimal_range_value() -> float:
	return 30.0

func get_distance_penalty() -> float:
	return 2.0

func get_cc_synergy_bonus() -> float:
	return 100.0  # Huge bonus for coordinated CC!


## Helper: Find nearest player unit cell.
func _get_nearest_player_cell(context: AIContext) -> Vector2:
	var nearest_cell = Vector2.ZERO
	var min_distance = 9999

	for player in context.game_state.player_units:
		if not player.is_alive():
			continue

		var distance = context.game_state.get_distance(context.actor.cell, player.cell)
		if distance < min_distance:
			min_distance = distance
			nearest_cell = player.cell

	return nearest_cell

## Base class for all abilities (skills, spells, techniques).
## Extends both Action (for execution) and Resource (for data-driven design).
## Abilities are composed of TargetingPatterns and AbilityEffects.
class_name Ability
extends Resource

## ===== BASIC INFO =====
@export var ability_name: String = "Unnamed Ability"
@export_multiline var description: String = ""
@export var icon: Texture = null

## Tags for filtering/categorization (e.g., "fire", "ranged", "melee", "aoe")
## Used by relics for conditional effects: "+1 range to fire abilities"
@export var tags: Array[String] = []

## ===== RESOURCE COSTS =====
@export var action_point_cost: int = 2
@export var cooldown_turns: int = 0
var current_cooldown: int = 0

## ===== RANGE & TARGETING =====
@export var range: int = 1
@export var requires_line_of_sight: bool = false
@export var targeting_pattern: TargetingPattern = null

## ===== EFFECTS & CONDITIONS =====
@export var effects: Array[AbilityEffect] = []
@export var conditions: Array[AbilityCondition] = []
@export var modifiers: Array[AbilityModifier] = []

## ===== AI BEHAVIOR =====
@export var ai_priority: int = 50  ## Higher = AI prefers this ability (0-100)


## Checks if this ability can be used by the actor in the current game state.
func can_use(actor: Unit, game_state: GameState) -> bool:
	# Check if on cooldown (PlayerUnit uses current_cooldown, EnemyUnit has its own tracking)
	# For PlayerUnit: check current_cooldown on the ability resource
	# For EnemyUnit: cooldowns are tracked in EnemyUnit.ability_cooldowns dictionary
	# So we only check current_cooldown for PlayerUnit here
	if actor.has_method("can_afford"):  # PlayerUnit
		if current_cooldown > 0:
			return false
	# EnemyUnit cooldowns are checked in AIController before calling can_use()

	# Check if actor has enough action points (only for PlayerUnit)
	if actor.has_method("can_afford"):
		if not actor.can_afford(action_point_cost):
			return false
	# EnemyUnit doesn't use action points

	# Check custom conditions
	for condition in conditions:
		if not condition.is_met(actor, null, game_state):
			return false

	# Let the user attempt to use the ability even if no valid targets
	# The execute() method will handle the failure gracefully
	return true


## Returns all valid target cells for this ability from the actor's position.
func get_valid_targets(actor: Unit, game_state: GameState) -> Array[Vector2]:
	if not targeting_pattern:
		return []

	# Query effective range (relics can modify this!)
	var effective_range = _get_effective_range(actor)

	return targeting_pattern.get_valid_targets(actor.cell, actor, game_state, effective_range)


## Returns all cells that will be affected when targeting the specified cell.
func get_affected_cells(target_cell: Vector2, caster_cell: Vector2, game_state: GameState) -> Array[Vector2]:
	if not targeting_pattern:
		return [target_cell]

	return targeting_pattern.get_affected_cells(target_cell, caster_cell, game_state)


## Executes the ability from actor targeting the specified cell.
## For movement-based abilities (like Swipe), target_cell is where the actor should move to first.
## For normal abilities, target_cell is just the target to affect.
func execute(actor: Unit, target_cell: Vector2, game_board) -> void:
	# Build game state snapshot
	var game_state = GameState.new(game_board.get_all_units(), game_board.grid, game_board.turn_manager.round_number)

	# Check if can use
	if not can_use(actor, game_state):
		EventBus.ability_failed.emit(actor, self, "Cannot use ability")
		return

	# MOVEMENT PHASE: Check if this ability requires movement first
	# ✅ EXPLICIT INTERFACE: Use targeting_pattern.requires_movement_to() instead of heuristics
	var needs_movement = targeting_pattern and targeting_pattern.requires_movement_to(target_cell, actor.cell)

	if needs_movement:
		# This is a position-based ability (like Swipe) - move to target_cell first
		if OS.is_debug_build():
			print("[Ability] %s moving from %s to %s before executing %s" % [actor.unit_name, actor.cell, target_cell, ability_name])

		# Get walkable cells
		var walkable_cells: Array = game_board.get_walkable_cells(actor)

		# Verify target is walkable
		if target_cell not in walkable_cells:
			if OS.is_debug_build():
				print("[Ability] ERROR: Target cell %s not walkable!" % target_cell)
			EventBus.ability_failed.emit(actor, self, "Target position not reachable")
			return

		# Execute movement (this updates actor.cell)
		var move_succeeded = await game_board._execute_move(actor, target_cell, walkable_cells)

		if not move_succeeded:
			if OS.is_debug_build():
				print("[Ability] ERROR: Movement failed!")
			EventBus.ability_failed.emit(actor, self, "Movement blocked")
			return

		# Rebuild game state after movement
		game_state = GameState.new(game_board.get_all_units(), game_board.grid, game_board.turn_manager.round_number)

		# Brief pause after movement
		await game_board.get_tree().create_timer(0.3).timeout

	# Pay action point cost (only for PlayerUnit)
	if actor.has_method("spend_action_points"):
		actor.spend_action_points(action_point_cost)
	# EnemyUnit doesn't use action points

	# Set cooldown (only for PlayerUnit - EnemyUnit cooldowns handled by GameBoard)
	if actor.has_method("spend_action_points"):  # PlayerUnit
		current_cooldown = cooldown_turns
	# EnemyUnit cooldowns are set in GameBoard._execute_ai_turn()

	# Play attack animation (face target and animate)
	# Skip attack animation for self-buffs - they use flash animation in AbilityIntent.execute()
	var is_self_buff = (range == 0 and not _has_damage_effect())
	if not is_self_buff:
		# For movement-based abilities, we've already moved, so attack from current position
		await actor.play_attack(actor.cell if needs_movement else target_cell)

	# Get all affected cells
	# For movement-based abilities: actor has moved to target_cell, so use actor.cell for both
	# For normal abilities: target_cell is the target, actor.cell is where we're attacking from
	var attack_target = actor.cell if needs_movement else target_cell
	var affected_cells = get_affected_cells(attack_target, actor.cell, game_state)

	# Execute all effects on all affected targets
	var hit_units: Array[Unit] = []
	for cell in affected_cells:
		var target_unit = game_state.get_unit_at(cell)
		if target_unit:
			hit_units.append(target_unit)

			# Apply all effects to this target
			for effect in effects:
				effect.execute(actor, target_unit, game_state, game_board)

	# Emit event
	EventBus.ability_used.emit(actor, self, hit_units)

	# Debug
	if OS.is_debug_build():
		print("[Ability] ", actor.unit_name, " used ", ability_name, " on ", affected_cells.size(), " cells, hit ", hit_units.size(), " units")


## Reduces cooldown by 1 (called at turn start).
func tick_cooldown() -> void:
	if current_cooldown > 0:
		current_cooldown -= 1


## Helper to check if ability has any damage effects.
func _has_damage_effect() -> bool:
	for effect in effects:
		if effect is DamageEffect:
			return true
	return false


## Returns preview information for UI/tooltips.
func get_preview(actor: Unit, target_cell: Vector2, game_state: GameState) -> Dictionary:
	var preview = {
		"ability_name": ability_name,
		"description": description,
		"action_point_cost": action_point_cost,
		"cooldown": cooldown_turns,
		"current_cooldown": current_cooldown,
		"range": range,
		"can_use": can_use(actor, game_state),
		"affected_cells": get_affected_cells(target_cell, actor.cell, game_state),
		"effects": []
	}

	# Get effect previews
	for effect in effects:
		preview["effects"].append(effect.get_preview(actor, null, game_state))

	return preview


## Returns AI priority for this ability (0-100, higher = more preferred).
## NOTE: Only works with PlayerUnit (requires action points).
func get_ai_priority(actor: Unit, game_state: GameState) -> int:
	# Only PlayerUnit has action points
	if not actor is PlayerUnit:
		return 0

	# Base priority from export
	var priority = ai_priority

	# Reduce priority if on cooldown or can't afford
	if current_cooldown > 0 or actor.current_action_points < action_point_cost:
		return 0

	# Check conditions
	for condition in conditions:
		if not condition.is_met(actor, null, game_state):
			return 0

	return priority


## Returns effective range after applying modifiers from relics.
func _get_effective_range(actor: Unit) -> int:
	var context = {
		"owner": actor,
		"ability": self,
		"ability_tags": tags
	}

	var effective_range = ModifierSystem.query_value(
		ModifierQuery.Type.ABILITY_RANGE,
		float(range),
		context
	)

	return int(effective_range)

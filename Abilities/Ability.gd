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
@export var min_range: int = 0  ## Minimum range required (0 = no minimum, 1+ = must be at least this far)
@export var range: int = 1  ## Maximum range
@export var requires_line_of_sight: bool = false
@export var targeting_pattern: TargetingPattern = null

## ===== VISUALS =====
@export var projectile_sprite: SpriteFrames = null  ## Projectile animation that travels from caster to target
@export var projectile_size: Vector2 = Vector2(64, 64)  ## Size of projectile sprite in pixels
@export var impact_sprite: SpriteFrames = null  ## Impact animation that plays at target location (for non-projectile abilities)
@export var impact_size: Vector2 = Vector2(128, 128)  ## Size of impact sprite in pixels

## ===== EFFECTS & CONDITIONS =====
@export var effects: Array[AbilityEffect] = []
@export var conditions: Array[AbilityCondition] = []
@export var modifiers: Array[AbilityModifier] = []

## ===== AI BEHAVIOR =====
@export var ai_priority: int = 50  ## Higher = AI prefers this ability (0-100)

## ===== EXECUTION TYPE (for enemies) =====
enum ExecutionType {
	INSTANT,              ## Executes during action phase, costs 1 action (e.g., self-buff, net)
	MOVEMENT_REPLACEMENT, ## Replaces movement, costs 1 action (e.g., dig, teleport)
	FULL_TURN             ## Not used in simplified system - kept for compatibility
}

@export var execution_type: ExecutionType = ExecutionType.INSTANT  ## How this ability is executed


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
		var effective_cost = _get_effective_cost(actor)
		if not actor.can_afford(effective_cost):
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
	var effective_min_range = _get_effective_min_range(actor)

	return targeting_pattern.get_valid_targets(actor.cell, actor, game_state, effective_range, effective_min_range)


## Returns all cells that will be affected when targeting the specified cell.
## @param target_cell: The cell being targeted
## @param caster_cell: The cell where the caster is located
## @param game_state: Current game state snapshot
## @param caster: Optional - the unit casting the ability (for modifier queries like AoE size)
## @return: Array of Vector2 cells that will be affected
func get_affected_cells(target_cell: Vector2, caster_cell: Vector2, game_state: GameState, caster: Unit = null) -> Array[Vector2]:
	if not targeting_pattern:
		return [target_cell]

	return targeting_pattern.get_affected_cells(target_cell, caster_cell, game_state, caster, self)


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
		var effective_cost = _get_effective_cost(actor)
		actor.spend_action_points(effective_cost)
	# EnemyUnit doesn't use action points

	# Set cooldown (only for PlayerUnit - EnemyUnit cooldowns handled by GameBoard)
	if actor.has_method("spend_action_points"):  # PlayerUnit
		var effective_cooldown = _get_effective_cooldown(actor)
		current_cooldown = effective_cooldown
	# EnemyUnit cooldowns are set in GameBoard._execute_ai_turn()

	# Play attack animation (face target and animate)
	# Check if this is a defensive/utility ability (plays "defend" animation if available)
	var is_self_buff = (range == 0 and not _has_damage_effect())
	var is_defensive = "defense" in tags or "buff" in tags or "utility" in tags

	if is_self_buff and is_defensive:
		# Try to play defend animation for defensive/utility abilities (optional - not all units have it)
		if actor._sprite and actor._sprite.sprite_frames and actor._sprite.sprite_frames.has_animation("defend"):
			actor._sprite.play("defend")
			await actor._sprite.animation_finished
			actor.play_idle()
		# If no defend animation, fall through to flash animation below
	elif not is_self_buff:
		# Always play the caster's attack (wind-up) animation when activating an
		# ability, even when it also has its own projectile. play_attack() only
		# animates the "attack" sprite - it does not spawn a projectile - so there
		# is no double-projectile risk here.
		await actor.play_attack(actor.cell if needs_movement else target_cell)

	# Get all affected cells
	# For movement-based abilities: actor has moved to target_cell, so use actor.cell for both
	# For normal abilities: target_cell is the target, actor.cell is where we're attacking from
	var attack_target = actor.cell if needs_movement else target_cell
	var affected_cells = get_affected_cells(attack_target, actor.cell, game_state, actor)

	# Spawn visual effects if sprites are set
	if not is_self_buff:
		# Projectile sprite: travels from caster to target (e.g., arrow, fireball)
		if projectile_sprite:
			# Play unit's attack animation WITHOUT projectile (just the wind-up/throw)
			# Note: We need a way to play attack anim without spawning projectile
			# For now, spawn the ability's projectile directly
			await _spawn_projectile(actor, attack_target, game_board)

		# Impact sprite: plays at target location(s) after projectile arrives
		# Can be used with or without projectile (e.g., explosion after arrow, or just lightning strike)
		if impact_sprite:
			await _spawn_impact_effect(attack_target, affected_cells, game_board)

	# Execute all effects on all affected targets
	var hit_units: Array[Unit] = []

	print("\n=== [Ability_Execute] %s using %s ===" % [actor.unit_name, ability_name])
	print("[Ability_Execute] Target cell: %s" % attack_target)
	print("[Ability_Execute] Affected cells: %s (count: %d)" % [affected_cells, affected_cells.size()])

	for cell in affected_cells:
		var target_unit = game_state.get_unit_at(cell)
		if target_unit:
			hit_units.append(target_unit)
			print("[Ability_Execute] Found target at %s: %s (HP: %d/%d)" % [cell, target_unit.unit_name, target_unit.current_health, target_unit.max_health])

			# Apply all effects to this target
			for effect in effects:
				print("[Ability_Execute]   Applying effect: %s" % effect.get_effect_type())
				effect.execute(actor, target_unit, game_state, game_board)
		else:
			print("[Ability_Execute] No unit at cell %s" % cell)

	print("[Ability_Execute] Total units hit: %d" % hit_units.size())

	# Emit event
	EventBus.ability_used.emit(actor, self, hit_units)

	# Break stealth when using any ability (except Stealth itself)
	if actor.is_stealthed() and ability_name != "Stealth":
		if actor.remove_status_effect("Stealth"):
			if OS.is_debug_build():
				print("[Ability] ", actor.unit_name, " broke stealth by using ", ability_name)
			# Emit status effect removed event
			var dummy_effect = StatusEffect.new()
			dummy_effect.effect_name = "Stealth"
			EventBus.status_effect_removed.emit(actor, dummy_effect)

			# Restore full opacity if unit was faded
			if actor.has_node("PathFollow2D/Sprite"):
				var sprite = actor.get_node("PathFollow2D/Sprite")
				sprite.modulate.a = 1.0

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
	var effective_cost = _get_effective_cost(actor)
	var effective_cooldown = _get_effective_cooldown(actor)
	var effective_range = _get_effective_range(actor)
	var effective_min_range = _get_effective_min_range(actor)

	var preview = {
		"ability_name": ability_name,
		"description": description,
		"action_point_cost": effective_cost,
		"base_cost": action_point_cost,  # Show base for comparison
		"cooldown": effective_cooldown,
		"base_cooldown": cooldown_turns,  # Show base for comparison
		"current_cooldown": current_cooldown,
		"range": effective_range,
		"base_range": range,  # Show base for comparison
		"min_range": effective_min_range,
		"base_min_range": min_range,  # Show base for comparison
		"can_use": can_use(actor, game_state),
		"affected_cells": get_affected_cells(target_cell, actor.cell, game_state, actor),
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
	var effective_cost = _get_effective_cost(actor)
	if current_cooldown > 0 or actor.current_action_points < effective_cost:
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


## Returns effective minimum range after applying modifiers from relics.
func _get_effective_min_range(actor: Unit) -> int:
	var context = {
		"owner": actor,
		"ability": self,
		"ability_tags": tags
	}

	var effective_min_range = ModifierSystem.query_value(
		ModifierQuery.Type.ABILITY_MIN_RANGE,
		float(min_range),
		context
	)

	return max(0, int(effective_min_range))  # Clamp to 0 minimum


## Returns effective action point cost after applying modifiers from relics.
func _get_effective_cost(actor: Unit) -> int:
	var context = {
		"owner": actor,
		"ability": self,
		"ability_tags": tags
	}

	var effective_cost = ModifierSystem.query_value(
		ModifierQuery.Type.ABILITY_COST,
		float(action_point_cost),
		context
	)

	return max(0, int(effective_cost))  # Clamp to 0 minimum


## Returns effective cooldown duration after applying modifiers from relics.
func _get_effective_cooldown(actor: Unit) -> int:
	var context = {
		"owner": actor,
		"ability": self,
		"ability_tags": tags
	}

	var effective_cd = ModifierSystem.query_value(
		ModifierQuery.Type.ABILITY_COOLDOWN,
		float(cooldown_turns),
		context
	)

	return max(0, int(effective_cd))  # Clamp to 0 minimum


## Spawns a projectile visual from actor to target.
func _spawn_projectile(actor: Unit, target_cell: Vector2, game_board: Node) -> void:
	if not projectile_sprite:
		return

	# Get grid reference
	var grid = game_board.grid if game_board.has_method("get") else actor.grid
	if not grid:
		push_error("Ability._spawn_projectile: No grid reference available")
		return

	# Calculate world positions
	var start_pos = grid.calculate_map_position(actor.cell)
	var end_pos = grid.calculate_map_position(target_cell)

	# Instantiate projectile
	const ProjectileScene = preload("res://VFX/Projectile.tscn")
	var projectile = ProjectileScene.instantiate()

	# Add to scene tree
	if game_board:
		game_board.add_child(projectile)
	else:
		push_error("Ability._spawn_projectile: No game_board to spawn projectile")
		return

	# Determine path type based on ability tags
	var path_type = Projectile.PathType.STRAIGHT
	if "artillery" in tags:
		path_type = Projectile.PathType.ARC

	# Setup projectile
	projectile.setup(start_pos, end_pos, projectile_sprite, path_type)

	# Set fixed size
	var sprite_node = projectile.get_node("AnimatedSprite2D")
	if sprite_node:
		sprite_node.scale = projectile_size / Vector2(192, 192)  # Assuming base sprite is 192x192

	# Wait for projectile to reach target
	var distance = start_pos.distance_to(end_pos)
	var travel_time = distance / projectile.speed

	await actor.get_tree().create_timer(travel_time).timeout


## Spawns impact effect(s) at target location(s).
## For abilities like Nature's Wrath that don't have a traveling projectile.
func _spawn_impact_effect(target_cell: Vector2, affected_cells: Array[Vector2], game_board: Node) -> void:
	if not impact_sprite:
		return

	# Get grid reference
	var grid = game_board.grid
	if not grid:
		push_error("Ability._spawn_impact_effect: No grid reference available")
		return

	# Spawn impact effects at all affected cells (for AoE abilities)
	# For single target, affected_cells will just have one cell
	var max_duration: float = 0.0

	for cell in affected_cells:
		# Only spawn on cells with units (visual feedback for actual targets)
		var game_state = GameState.new(game_board.get_all_units(), grid, 0)
		var unit_at_cell = game_state.get_unit_at(cell)

		if unit_at_cell:
			var world_pos = grid.calculate_map_position(cell)

			# Create animated sprite for impact effect
			var impact = AnimatedSprite2D.new()
			impact.sprite_frames = impact_sprite
			impact.z_index = 25  # Above projectiles
			impact.scale = impact_size / Vector2(192, 192)  # Simple fixed size scaling

			# Calculate bottom-anchored position
			# Since AnimatedSprite2D is centered by default, we position it at:
			# bottom of tile - half of sprite height
			var bottom_of_tile = world_pos.y + (grid.cell_size.y / 2)
			var sprite_half_height = impact_size.y / 2
			impact.global_position = Vector2(world_pos.x, bottom_of_tile - sprite_half_height)

			# Add to scene tree
			game_board.add_child(impact)

			# Play the impact animation
			if impact_sprite.has_animation("impact"):
				impact.play("impact")
				# Calculate duration
				var frame_count = impact_sprite.get_frame_count("impact")
				var fps = impact_sprite.get_animation_speed("impact")
				var duration = frame_count / fps
				max_duration = max(max_duration, duration)
			elif impact_sprite.has_animation("default"):
				impact.play("default")
				var frame_count = impact_sprite.get_frame_count("default")
				var fps = impact_sprite.get_animation_speed("default")
				var duration = frame_count / fps
				max_duration = max(max_duration, duration)

			# Auto-destroy after animation completes
			impact.animation_finished.connect(func(): impact.queue_free())

	# Wait for the longest animation to complete
	if max_duration > 0:
		await game_board.get_tree().create_timer(max_duration).timeout
	else:
		# Fallback if no animation found
		await game_board.get_tree().create_timer(0.5).timeout

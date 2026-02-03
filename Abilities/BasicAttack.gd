## Basic attack for all units - no intent system, no opportunity attacks.
## This is the fallback attack when abilities are on cooldown or not in range.
## Executes immediately during action phase without telegraphing.
class_name BasicAttack
extends Resource

## Preload projectile scene
const ProjectileScene = preload("res://VFX/Projectile.tscn")

## Attack range in cells
@export var range: int = 1

## Damage scaling (multiplier of unit's attack stat)
@export var damage_multiplier: float = 1.0

## Attack type determines behavior
enum AttackType {
	MELEE,              # Adjacent attacks only
	RANGED_DIRECT,      # Line of sight, ignores blocking, uses arc projectile
	RANGED_PROJECTILE   # Physical projectile, blocked by first unit, uses straight projectile
}

@export var attack_type: AttackType = AttackType.MELEE

## Minimum range (for ranged attacks)
@export var min_range: int = 0


## Checks if this basic attack can target the given cell
func can_target(caster_cell: Vector2, target_cell: Vector2, game_state: GameState) -> bool:
	# Calculate distance
	var distance = _calculate_distance(caster_cell, target_cell)

	# Check range
	if distance < min_range or distance > range:
		return false

	# Check if target has a valid unit
	var target_unit = game_state.get_unit_at(target_cell)
	if not target_unit or not target_unit.is_alive():
		return false

	# Check if target is enemy
	var caster_unit = game_state.get_unit_at(caster_cell)
	if not caster_unit or target_unit.team == caster_unit.team:
		return false

	# Type-specific checks
	match attack_type:
		AttackType.MELEE:
			# Must be adjacent
			return distance == 1

		AttackType.RANGED_DIRECT:
			# No blocking check - ignores units in path
			return true

		AttackType.RANGED_PROJECTILE:
			# Check if path is clear or target is first blocking unit
			return _is_valid_projectile_target(caster_cell, target_cell, game_state)

	return false


## Execute the basic attack (no intent, no opportunity)
## Returns immediately for melee, awaits projectile animation for ranged
func execute(caster: Unit, target_cell: Vector2, game_state: GameState) -> void:
	if not can_target(caster.cell, target_cell, game_state):
		if OS.is_debug_build():
			print("[BasicAttack] Cannot target cell ", target_cell, " from ", caster.cell)
		return

	var target = game_state.get_unit_at(target_cell)
	if not target:
		if OS.is_debug_build():
			print("[BasicAttack] No target at cell ", target_cell)
		return

	# Spawn projectile for ranged attacks (before damage)
	if attack_type == AttackType.RANGED_DIRECT or attack_type == AttackType.RANGED_PROJECTILE:
		await _spawn_projectile(caster, target_cell)

	# Calculate damage
	var base_damage = int(caster.get_effective_attack() * damage_multiplier)

	# Roll for critical hit
	var is_crit = false
	var final_damage = base_damage

	if caster.crit_chance > 0:
		var crit_roll = randi() % 100
		if crit_roll < caster.crit_chance:
			is_crit = true
			final_damage = int(base_damage * 1.5)
			if OS.is_debug_build():
				print("[BasicAttack] CRITICAL HIT! ", base_damage, " → ", final_damage)

	# Apply damage (no modifier system for basic attacks - keep it simple!)
	target.take_damage(final_damage, caster, is_crit)
	EventBus.unit_damaged.emit(target, final_damage, caster, "physical")

	if OS.is_debug_build():
		print("[BasicAttack] ", caster.unit_name, " deals ", final_damage, " damage to ", target.unit_name)


## Get all valid targets for this basic attack
func get_valid_targets(caster_cell: Vector2, game_state: GameState) -> Array[Vector2]:
	var targets: Array[Vector2] = []
	var caster_unit = game_state.get_unit_at(caster_cell)
	if not caster_unit:
		return targets

	# Get enemy units
	var enemies: Array[Unit] = []
	if caster_unit.team == Unit.Team.PLAYER:
		enemies = game_state.enemy_units.duplicate()
	else:
		enemies = game_state.player_units.duplicate()

	# Filter by range and validity
	for enemy in enemies:
		if can_target(caster_cell, enemy.cell, game_state):
			targets.append(enemy.cell)

	return targets


## Calculate distance based on attack type
func _calculate_distance(from: Vector2, to: Vector2) -> int:
	match attack_type:
		AttackType.MELEE:
			# Manhattan distance
			return int(abs(to.x - from.x) + abs(to.y - from.y))

		AttackType.RANGED_DIRECT:
			# Manhattan distance with diagonal penalty
			var dx = abs(to.x - from.x)
			var dy = abs(to.y - from.y)
			return int(dx + dy)

		AttackType.RANGED_PROJECTILE:
			# Chebyshev distance for projectiles
			var dx = abs(to.x - from.x)
			var dy = abs(to.y - from.y)
			if dx == dy and dx > 0:
				return int(dx)
			else:
				return int(dx + dy)

	return 999


## Check if target is a valid projectile target (first blocking unit in path)
func _is_valid_projectile_target(from: Vector2, to: Vector2, game_state: GameState) -> bool:
	# Get direction
	var direction = (to - from).normalized()
	var step_x = round(direction.x)
	var step_y = round(direction.y)
	var step = Vector2(step_x, step_y)

	# Walk the path
	var current = from
	for i in range(range):
		current = current + step

		# Out of bounds
		if not game_state.grid.is_within_bounds(current):
			return false

		# Found a unit
		var unit_at_cell = game_state.get_unit_at(current)
		if unit_at_cell:
			# Is this our target?
			return current == to

	return false


## Spawns and animates a projectile from caster to target.
## Returns after projectile reaches target.
func _spawn_projectile(caster: Unit, target_cell: Vector2) -> void:
	# Get grid reference from caster
	var grid = caster.grid
	if not grid:
		push_error("[BasicAttack] Caster has no grid reference")
		return

	# Calculate world positions
	var start_pos = grid.calculate_map_position(caster.cell)
	var end_pos = grid.calculate_map_position(target_cell)

	# Get caster's sprite frames for projectile animation
	var sprite_frames = caster.sprite_frames
	if not sprite_frames or not sprite_frames.has_animation("projectile"):
		if OS.is_debug_build():
			print("[BasicAttack] Warning: ", caster.unit_name, " has no 'projectile' animation, skipping visual")
		return

	# Instantiate projectile
	var projectile = ProjectileScene.instantiate()

	# Add to scene tree (find GameBoard)
	var game_board = _get_game_board(caster)
	if game_board:
		game_board.add_child(projectile)
	else:
		push_error("[BasicAttack] Could not find GameBoard to spawn projectile")
		return

	# Setup projectile with appropriate path type
	var path_type = Projectile.PathType.STRAIGHT
	if attack_type == AttackType.RANGED_DIRECT:
		path_type = Projectile.PathType.ARC  # Arc for direct attacks

	projectile.setup(start_pos, end_pos, sprite_frames, path_type)

	# Wait for projectile to reach target
	var distance = start_pos.distance_to(end_pos)
	var travel_time = distance / projectile.speed

	await caster.get_tree().create_timer(travel_time).timeout


## Helper to get GameBoard node.
func _get_game_board(caster: Unit) -> Node:
	var tree = Engine.get_main_loop() as SceneTree
	if tree:
		var root = tree.root
		return root.get_node_or_null("Main/GameBoard")
	return null

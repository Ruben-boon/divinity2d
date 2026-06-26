## Shield Throw: Hurl the shield at a primary enemy, then it ricochets to the
## nearest other enemy within range. The second target is hit with a slight
## delay and the projectile visibly travels from the first target to the second.
class_name ShieldThrowAbility
extends Ability

## How far the shield can ricochet from the primary target to find a second enemy.
@export var ricochet_radius: int = 3

## Delay (seconds) between the primary hit and the ricochet hit.
@export var ricochet_delay: float = 0.25


func execute(actor: Unit, target_cell: Vector2, game_board) -> void:
	var game_state = GameState.new(game_board.get_all_units(), game_board.grid, game_board.turn_manager.round_number)

	if not can_use(actor, game_state):
		EventBus.ability_failed.emit(actor, self, "Cannot use ability")
		return

	# The shield can be thrown at any cell. If a unit is there it gets hit; the
	# projectile still flies and impacts even on an empty cell.
	var primary = game_state.get_unit_at(target_cell)

	# Pay costs.
	if actor.has_method("spend_action_points"):
		actor.spend_action_points(_get_effective_cost(actor))
		current_cooldown = _get_effective_cooldown(actor)

	# Wind-up animation (face the targeted cell). The projectile itself is
	# spawned separately so we control the caster -> primary -> secondary path.
	await actor.play_attack(target_cell)

	# --- First throw: caster -> target cell ---
	await _throw_projectile(actor.cell, target_cell, game_board)
	await _spawn_impact_effect(target_cell, [target_cell], game_board)

	var hit_units: Array[Unit] = []
	if primary:
		hit_units.append(primary)
		_apply_effects(actor, primary, game_state, game_board)

	# --- Find the ricochet target: nearest other enemy within radius ---
	# Ricochet only happens when the shield actually struck a unit to bounce off.
	var secondary: Unit = _find_ricochet_target(actor, primary, game_state) if primary else null

	if secondary:
		# Slight delay before the shield bounces onward.
		await game_board.get_tree().create_timer(ricochet_delay).timeout

		# --- Second throw: primary -> secondary ---
		await _throw_projectile(primary.cell, secondary.cell, game_board)
		await _spawn_impact_effect(secondary.cell, [secondary.cell], game_board)

		# Rebuild state in case the first hit killed/removed a unit.
		game_state = GameState.new(game_board.get_all_units(), game_board.grid, game_board.turn_manager.round_number)
		_apply_effects(actor, secondary, game_state, game_board)
		hit_units.append(secondary)

	EventBus.ability_used.emit(actor, self, hit_units)

	# Break stealth like the base implementation does.
	if actor.is_stealthed() and ability_name != "Stealth":
		if actor.remove_status_effect("Stealth"):
			var dummy_effect = StatusEffect.new()
			dummy_effect.effect_name = "Stealth"
			EventBus.status_effect_removed.emit(actor, dummy_effect)
			if actor.has_node("PathFollow2D/Sprite"):
				actor.get_node("PathFollow2D/Sprite").modulate.a = 1.0


## Returns the nearest enemy (other than the primary) within ricochet_radius of
## the primary target. Allies are never selected. Returns null if none exist.
func _find_ricochet_target(actor: Unit, primary: Unit, game_state: GameState) -> Unit:
	var best: Unit = null
	var best_distance := ricochet_radius + 1

	for unit in game_state.get_units_in_range(primary.cell, ricochet_radius):
		if unit == primary or unit == actor:
			continue
		if not unit.is_alive():
			continue
		if unit.team == actor.team:  # Never hit friendlies.
			continue

		var distance := game_state.get_distance(primary.cell, unit.cell)
		if distance < best_distance:
			best = unit
			best_distance = distance

	return best


## Applies all of this ability's effects to a single target.
func _apply_effects(actor: Unit, target: Unit, game_state: GameState, game_board) -> void:
	for effect in effects:
		effect.execute(actor, target, game_state, game_board)


## Spawns a projectile that flies between two cells and waits for it to arrive.
func _throw_projectile(from_cell: Vector2, to_cell: Vector2, game_board) -> void:
	if not projectile_sprite:
		return

	var grid = game_board.grid
	if not grid:
		return

	var start_pos = grid.calculate_map_position(from_cell)
	var end_pos = grid.calculate_map_position(to_cell)

	const ProjectileScene = preload("res://VFX/Projectile.tscn")
	var projectile = ProjectileScene.instantiate()
	game_board.add_child(projectile)

	projectile.setup(start_pos, end_pos, projectile_sprite, Projectile.PathType.STRAIGHT)

	var sprite_node = projectile.get_node("AnimatedSprite2D")
	if sprite_node:
		sprite_node.scale = projectile_size / Vector2(192, 192)

	var distance = start_pos.distance_to(end_pos)
	var travel_time = distance / projectile.speed
	await game_board.get_tree().create_timer(travel_time).timeout

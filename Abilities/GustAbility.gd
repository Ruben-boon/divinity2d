## Custom ability script for Gust.
## Handles pushing units on adjacent tiles away from the center.
class_name GustAbility
extends Ability

## Used by GameBoard to detect this is a gust-type push ability
var push_type: String = "gust"
var push_distance: int = 1


## Override execute to properly handle center-based pushing.
func execute(actor: Unit, target_cell: Vector2, game_board) -> void:
	print("\n╔════════════════════════════════════════════════")
	print("║ [GUST] EXECUTION START")
	print("║ Actor: %s at %s" % [actor.unit_name, actor.cell])
	print("║ Target center: %s" % [target_cell])
	print("╚════════════════════════════════════════════════")

	# Build game state snapshot
	var game_state = GameState.new(game_board.get_all_units(), game_board.grid, game_board.turn_manager.round_number)

	# Check if can use
	if not can_use(actor, game_state):
		print("[GUST] ❌ Cannot use ability")
		EventBus.ability_failed.emit(actor, self, "Cannot use ability")
		return

	print("[GUST] ✓ Can use ability")

	# Pay action point cost (only for PlayerUnit)
	if actor.has_method("spend_action_points"):
		var effective_cost = _get_effective_cost(actor)
		actor.spend_action_points(effective_cost)
		print("[GUST] Spent %d AP" % effective_cost)

	# Set cooldown (only for PlayerUnit)
	if actor.has_method("spend_action_points"):
		var effective_cooldown = _get_effective_cooldown(actor)
		current_cooldown = effective_cooldown
		print("[GUST] Set cooldown to %d turns" % effective_cooldown)

	# Play the caster's attack animation toward the targeted area.
	await actor.play_attack(target_cell)

	# Play impact animation at center
	if impact_sprite:
		print("[GUST] Playing impact animation at center")
		await _spawn_impact_effect_at_center(target_cell, game_board)

	# Get the 4 adjacent cells (affected cells)
	var affected_cells = get_affected_cells(target_cell, actor.cell, game_state, actor)

	print("\n[GUST] Center cell: %s" % [target_cell])
	print("[GUST] Affected cells (4 adjacent): %s" % [affected_cells])

	# For each adjacent cell with a unit, push them away from center
	var hit_units: Array[Unit] = []

	print("\n[GUST] Processing %d affected cells..." % affected_cells.size())
	for cell in affected_cells:
		print("\n[GUST] ─── Checking cell %s ───" % [cell])
		var target_unit = game_state.get_unit_at(cell)
		if not target_unit:
			print("[GUST]   ⊘ No unit at cell")
			continue
		if not target_unit.is_alive():
			print("[GUST]   ⊘ Unit is dead")
			continue

		print("[GUST]   ✓ Unit found: %s (HP: %d/%d)" % [target_unit.unit_name, target_unit.current_health, target_unit.max_health])
		hit_units.append(target_unit)

		# Calculate push direction: away from center
		var direction = (cell - target_cell).normalized()
		var push_vector = Vector2(round(direction.x), round(direction.y))
		var destination = cell + push_vector  # Push 1 cell

		print("[GUST]   Direction: %s → normalized: %s → rounded: %s" % [cell - target_cell, direction, push_vector])
		print("[GUST]   Pushing %s: %s → %s" % [target_unit.unit_name, cell, destination])

		# Trace movement path to find actual stopping point (handles collisions)
		var actual_destination = game_board.collision_system.trace_movement_path(
			cell,
			destination,
			game_board._units
		)

		print("[GUST]   Traced path: intended=%s, actual=%s" % [destination, actual_destination])

		# Check if path was blocked and apply collision damage
		if actual_destination != destination:
			print("[GUST]   ⚠️ Path blocked! Collision detected")

			# Calculate collision cell
			var collision_cell = cell + push_vector

			# Check and resolve collision
			var collision = game_board.collision_system.check_collision(
				target_unit,
				collision_cell,
				game_board._units,
				true
			)

			if collision.has_collision:
				print("[GUST]   💥 Applying collision damage at %s" % [collision_cell])
				print("[GUST]   Collision type: %s" % [collision.collision_type])
				game_board.collision_system.resolve_collision(target_unit, collision)
		else:
			print("[GUST]   ✓ Path clear, no collision")

		# Execute the push movement only if the unit actually moves
		if actual_destination != cell:
			print("[GUST]   Moving unit to %s..." % [actual_destination])
			await game_board.move_unit_to_cell(
				target_unit,
				actual_destination,
				"push",
				true,  # is_forced
				false  # instant
			)
			print("[GUST]   ✓ Unit moved successfully")
		else:
			print("[GUST]   ✓ Unit blocked, staying at current position")

	# Emit event
	EventBus.ability_used.emit(actor, self, hit_units)

	print("\n[GUST] ═══ EXECUTION COMPLETE ═══")
	print("[GUST] Total units hit: %d" % hit_units.size())
	print("[GUST] Units: %s\n" % [hit_units.map(func(u): return u.unit_name)])


## Spawns impact effect at the center cell only.
func _spawn_impact_effect_at_center(center_cell: Vector2, game_board: Node) -> void:
	if not impact_sprite:
		return

	var grid = game_board.grid
	if not grid:
		push_error("GustAbility._spawn_impact_effect_at_center: No grid reference")
		return

	var world_pos = grid.calculate_map_position(center_cell)

	# Create animated sprite for impact effect
	var impact = AnimatedSprite2D.new()
	impact.sprite_frames = impact_sprite
	impact.global_position = world_pos
	impact.z_index = 25  # Above projectiles
	impact.scale = impact_size / Vector2(192, 192)

	# Add to scene tree
	game_board.add_child(impact)

	# Play the impact animation
	if impact_sprite.has_animation("impact"):
		impact.play("impact")
		var frame_count = impact_sprite.get_frame_count("impact")
		var fps = impact_sprite.get_animation_speed("impact")
		var duration = frame_count / fps
		await game_board.get_tree().create_timer(duration).timeout
	elif impact_sprite.has_animation("default"):
		impact.play("default")
		var frame_count = impact_sprite.get_frame_count("default")
		var fps = impact_sprite.get_animation_speed("default")
		var duration = frame_count / fps
		await game_board.get_tree().create_timer(duration).timeout
	else:
		await game_board.get_tree().create_timer(0.5).timeout

	# Auto-destroy
	impact.queue_free()

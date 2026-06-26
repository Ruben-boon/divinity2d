## Custom ability for Teleport Strike.
## Allows player to select a tile adjacent to enemies, teleports there, then strikes an adjacent enemy.
class_name TeleportStrikeAbility
extends Ability


## Override execute to handle teleporting to empty cells and striking adjacent enemies.
func execute(actor: Unit, target_cell: Vector2, game_board) -> void:
	# Build game state snapshot
	var game_state = GameState.new(game_board.get_all_units(), game_board.grid, game_board.turn_manager.round_number)

	# Check if can use
	if not can_use(actor, game_state):
		EventBus.ability_failed.emit(actor, self, "Cannot use ability")
		return

	# Landing cell must be empty (the caster physically teleports onto it).
	if game_state.is_cell_occupied(target_cell):
		EventBus.ability_failed.emit(actor, self, "Cell is occupied")
		return

	# Collect any units adjacent to the landing cell (we'll strike one if present,
	# but the teleport works even with nothing nearby).
	var targeting_pattern = self.targeting_pattern as AdjacentToEnemyPattern
	var adjacent_enemies: Array[Unit] = []
	if targeting_pattern:
		adjacent_enemies = targeting_pattern.get_adjacent_enemies(target_cell, actor, game_state)

	# Pay action point cost (only for PlayerUnit)
	if actor.has_method("spend_action_points"):
		actor.spend_action_points(action_point_cost)

	# Set cooldown (only for PlayerUnit - EnemyUnit cooldowns handled by GameBoard)
	if actor.has_method("spend_action_points"):
		current_cooldown = cooldown_turns

	# STEP 1: Teleport to the target cell
	var teleport_success = await game_board.move_unit_to_cell(actor, target_cell, "teleport", false, false)

	if not teleport_success:
		EventBus.ability_failed.emit(actor, self, "Teleport blocked")
		# Refund AP and cooldown (only for PlayerUnit)
		if actor.has_method("spend_action_points"):
			actor.current_action_points += action_point_cost
			current_cooldown = 0
		return

	# Brief pause after teleport
	await game_board.get_tree().create_timer(0.2).timeout

	# STEP 2: Strike an adjacent unit if there is one (otherwise just relocate).
	var hit_units: Array[Unit] = []
	if not adjacent_enemies.is_empty():
		var target_enemy = adjacent_enemies[0]

		# Play attack animation facing the target
		await actor.play_attack(target_enemy.cell)

		# Rebuild game state after teleport
		game_state = GameState.new(game_board.get_all_units(), game_board.grid, game_board.turn_manager.round_number)

		# Execute damage effect
		for effect in effects:
			if effect is DamageEffect:
				effect.execute(actor, target_enemy, game_state, game_board)

		hit_units.append(target_enemy)

		if OS.is_debug_build():
			print("[TeleportStrike] ", actor.unit_name, " teleported to ", target_cell, " and struck ", target_enemy.unit_name)
			if adjacent_enemies.size() > 1:
				print("[TeleportStrike] Note: Multiple enemies adjacent, struck first one (TODO: add selection UI)")
	else:
		# No one to hit - just play the attack animation toward the move direction.
		await actor.play_attack(target_cell)
		if OS.is_debug_build():
			print("[TeleportStrike] ", actor.unit_name, " teleported to ", target_cell, " (no adjacent target)")

	# Emit event
	EventBus.ability_used.emit(actor, self, hit_units)

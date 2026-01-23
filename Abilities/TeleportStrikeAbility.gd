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

	# Get adjacent enemies using the targeting pattern
	var targeting_pattern = self.targeting_pattern as AdjacentToEnemyPattern
	if not targeting_pattern:
		push_error("[TeleportStrike] Invalid targeting pattern!")
		return

	var adjacent_enemies = targeting_pattern.get_adjacent_enemies(target_cell, actor, game_state)

	# If no enemies adjacent, fail
	if adjacent_enemies.is_empty():
		EventBus.ability_failed.emit(actor, self, "No enemies adjacent to target cell")
		return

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

	# STEP 2: Strike adjacent enemy
	# For now, attack the first enemy (TODO: allow player to choose if multiple)
	var target_enemy = adjacent_enemies[0]

	# Brief pause after teleport
	await game_board.get_tree().create_timer(0.2).timeout

	# Play attack animation facing the target
	await actor.play_attack(target_enemy.cell)

	# Rebuild game state after teleport
	game_state = GameState.new(game_board.get_all_units(), game_board.grid, game_board.turn_manager.round_number)

	# Execute damage effect
	for effect in effects:
		if effect is DamageEffect:
			effect.execute(actor, target_enemy, game_state, game_board)

	# Emit event
	EventBus.ability_used.emit(actor, self, [target_enemy])

	# Debug
	if OS.is_debug_build():
		print("[TeleportStrike] ", actor.unit_name, " teleported to ", target_cell, " and struck ", target_enemy.unit_name)
		if adjacent_enemies.size() > 1:
			print("[TeleportStrike] Note: Multiple enemies adjacent, struck first one (TODO: add selection UI)")

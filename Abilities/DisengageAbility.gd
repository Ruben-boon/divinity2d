## Disengage: Move 1 space, remove immobilize effects, and avoid opportunity attacks.
## Demonstrates: Tactical escape ability with status cleanse
class_name DisengageAbility
extends Ability

func _init() -> void:
	ability_name = "Disengage"
	description = "Move 1 space without triggering opportunity attacks. Removes Rooted and Stun effects."
	action_point_cost = 1
	range = 1
	cooldown_turns = 0
	ai_priority = 30
	tags = ["movement", "utility", "escape"]


func execute(actor: Unit, target_cell: Vector2, game_board) -> void:
	var game_state = GameState.new(game_board.get_all_units(), game_board.grid, game_board.turn_manager.round_number)

	if not can_use(actor, game_state):
		EventBus.ability_failed.emit(actor, self, "Cannot use ability")
		return

	# Check if target cell is adjacent (exactly 1 cell away)
	var distance = abs(target_cell.x - actor.cell.x) + abs(target_cell.y - actor.cell.y)
	if distance != 1:
		EventBus.ability_failed.emit(actor, self, "Target must be adjacent (1 cell away)")
		return

	# Check if target cell is empty
	if game_state.is_cell_occupied(target_cell):
		EventBus.ability_failed.emit(actor, self, "Cell is occupied")
		return

	# Check if target cell is within grid bounds
	if not game_state.grid.is_within_bounds(target_cell):
		EventBus.ability_failed.emit(actor, self, "Target cell out of bounds")
		return

	# Pay costs
	if actor.has_method("spend_action_points"):
		actor.spend_action_points(action_point_cost)
	current_cooldown = cooldown_turns

	print("[Disengage] ", actor.unit_name, " disengages to ", target_cell)

	# STEP 1: Remove immobilizing effects (Rooted, Stun)
	var removed_rooted = actor.remove_status_effect("Rooted")
	var removed_stun = actor.remove_status_effect("Stun")

	if removed_rooted or removed_stun:
		print("[Disengage] Removed immobilizing effects:")
		if removed_rooted:
			print("  - Rooted")
			var dummy_effect = StatusEffect.new()
			dummy_effect.effect_name = "Rooted"
			EventBus.status_effect_removed.emit(actor, dummy_effect)
		if removed_stun:
			print("  - Stun")
			var dummy_effect = StatusEffect.new()
			dummy_effect.effect_name = "Stun"
			EventBus.status_effect_removed.emit(actor, dummy_effect)

	# STEP 2: Perform the disengage movement (using "teleport" type to avoid opportunity attacks)
	# The move_unit_to_cell with "teleport" movement_type uses MovementType.Type.ABILITY
	# which doesn't trigger opportunity attacks (see IntentManager._check_opportunity_attacks)

	# Note: We use "walk" but mark as ABILITY movement type instead
	# Actually, let's use a direct approach to avoid opportunity attacks
	var from_cell = actor.cell

	# Update spatial index in GameBoard
	game_board._units.erase(from_cell)
	game_board._units[target_cell] = actor

	# Update unit position
	actor.cell = target_cell

	# Emit movement event with ABILITY type (no opportunity attacks)
	var path = PackedVector2Array([from_cell, target_cell])
	EventBus.emit_signal("unit_moved", actor, from_cell, target_cell, MovementType.Type.ABILITY, path)

	# Emit tile events
	var movement_type_enum = MovementType.Type.ABILITY
	var exit_event = MovementEvent.new(actor, from_cell, target_cell, movement_type_enum)
	EventBus.tile_exited.emit(exit_event)
	var enter_event = MovementEvent.new(actor, from_cell, target_cell, movement_type_enum)
	EventBus.tile_entered.emit(enter_event)

	# Animate with quick fade (disengage style)
	var tween = game_board.create_tween()
	tween.set_parallel(false)

	# Quick fade out (0.1 seconds)
	tween.tween_property(actor, "modulate:a", 0.3, 0.1)

	# Move to new position
	tween.tween_callback(func():
		actor.position = game_board.grid.calculate_map_position(target_cell)
	)

	# Fade back in (0.1 seconds)
	tween.tween_property(actor, "modulate:a", 1.0, 0.1)

	await tween.finished

	EventBus.ability_used.emit(actor, self, [])
	print("[Disengage] Complete! No opportunity attacks triggered.")


func get_valid_targets(actor: Unit, game_state: GameState) -> Array[Vector2]:
	var targets: Array[Vector2] = []

	# Get all adjacent cells (1 space away)
	var adjacent_cells = [
		actor.cell + Vector2.RIGHT,
		actor.cell + Vector2.LEFT,
		actor.cell + Vector2.UP,
		actor.cell + Vector2.DOWN
	]

	for cell in adjacent_cells:
		if not game_state.grid.is_within_bounds(cell):
			continue

		# Must be empty
		if not game_state.is_cell_occupied(cell):
			targets.append(cell)

	return targets


func get_affected_cells(target_cell: Vector2, caster_cell: Vector2, game_state: GameState, caster: Unit = null) -> Array[Vector2]:
	return [target_cell]

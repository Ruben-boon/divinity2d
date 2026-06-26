## Dash Strike: Shoots in a straight line, dashes to the first enemy hit, deals damage.
## Works like a projectile - blocked by units in the way.
class_name DashStrikeAbility
extends Ability

@export var damage_amount: int = 3


func _init() -> void:
	ability_name = "Dash Strike"
	description = "Dash in a straight line to the first enemy hit and strike them for 3 damage"
	action_point_cost = 5
	range = 8
	cooldown_turns = 4
	ai_priority = 75


func execute(actor: Unit, target_cell: Vector2, game_board) -> void:
	var game_state = GameState.new(game_board.get_all_units(), game_board.grid, game_board.turn_manager.round_number)

	if not can_use(actor, game_state):
		EventBus.ability_failed.emit(actor, self, "Cannot use ability")
		return

	if target_cell == actor.cell:
		EventBus.ability_failed.emit(actor, self, "Cannot dash onto own cell")
		return

	# Rush toward the targeted cell along a cardinal line. We charge as far as the
	# path allows: if a unit blocks the way we stop adjacent to it and strike it;
	# otherwise we rush all the way to the targeted (empty) cell.
	var dash_direction = CollisionSystem.get_push_direction(actor.cell, target_cell)
	var requested_distance = int(abs(target_cell.x - actor.cell.x) + abs(target_cell.y - actor.cell.y))
	var max_distance = min(requested_distance, range)

	# Walk the line outward to find where the charge ends and whom (if anyone) it hits.
	var destination = actor.cell
	var target: Unit = null
	for step in range(1, max_distance + 1):
		var cell = actor.cell + dash_direction * step
		if not game_state.grid.is_within_bounds(cell):
			break
		var unit_at_cell = game_state.get_unit_at(cell)
		if unit_at_cell:
			# Stop adjacent to the first unit hit and strike it.
			target = unit_at_cell
			break
		# Clear cell - keep rushing through it.
		destination = cell

	# Pay costs (only after validation passes)
	actor.spend_action_points(action_point_cost)
	current_cooldown = cooldown_turns

	# Face the destination and play attack animation
	await actor.play_attack(target.cell if target else target_cell)

	# Charge to the destination (using charge movement type for visual flair)
	if destination != actor.cell:
		print("[DashStrike] Charging ", actor.unit_name, " from ", actor.cell, " to ", destination)
		await game_board.move_unit_to_cell(actor, destination, "charge", false, false)

	# Deal damage to the struck unit, if any
	var hit_units: Array[Unit] = []
	if target and target.is_alive():
		target.take_damage(damage_amount)
		EventBus.unit_damaged.emit(target, damage_amount, actor, "physical")
		hit_units.append(target)
		if OS.is_debug_build():
			print("[DashStrike] ", actor.unit_name, " deals ", damage_amount, " damage to ", target.unit_name)

	# Hook for subclasses (e.g. Bull Rush knockback) to react after the hit lands.
	await _on_dash_hit(actor, target, game_board)

	EventBus.ability_used.emit(actor, self, hit_units)
	print("[DashStrike] ", actor.unit_name, " charged to ", destination)


## Override point called right after the dash damage is applied. Base does nothing.
func _on_dash_hit(_actor: Unit, _target: Unit, _game_board) -> void:
	pass


func get_valid_targets(actor: Unit, game_state: GameState) -> Array[Vector2]:
	# Delegate to targeting pattern
	if targeting_pattern:
		return targeting_pattern.get_valid_targets(actor.cell, actor, game_state, range)
	return []


func get_affected_cells(target_cell: Vector2, caster_cell: Vector2, game_state: GameState, caster: Unit = null) -> Array[Vector2]:
	# Delegate to targeting pattern (shows the projectile line)
	if targeting_pattern:
		return targeting_pattern.get_affected_cells(target_cell, caster_cell, game_state, caster)
	return [target_cell]

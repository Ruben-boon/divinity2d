## Shield Bash: Melee attack that pushes the target 1 cell away.
## Demonstrates: Attack + Push combo ability
class_name ShieldBashAbility
extends Ability

@export var base_damage: int = 15
@export var push_distance: int = 1


func _init() -> void:
	ability_name = "Shield Bash"
	description = "Strike an enemy and push them back 1 cell"
	action_point_cost = 2
	range = 1
	cooldown_turns = 1
	ai_priority = 60


## Override execute to use our custom Actions
func execute(actor: Unit, target_cell: Vector2, game_board) -> void:
	# Build game state
	var game_state = GameState.new(game_board.get_all_units(), game_board.grid, game_board.turn_manager.round_number)

	# Check if can use
	if not can_use(actor, game_state):
		EventBus.ability_failed.emit(actor, self, "Cannot use ability")
		return

	# Pay costs
	actor.spend_action_points(action_point_cost)
	current_cooldown = cooldown_turns

	# Face target and play attack animation (always plays, even on an empty cell)
	await actor.play_attack(target_cell)

	# Apply damage + push only if there's actually a unit on the targeted cell.
	var target = game_state.get_unit_at(target_cell)
	var hit_units: Array[Unit] = []
	if target:
		target.take_damage(base_damage, actor)
		EventBus.attack_hit.emit(actor, target, base_damage, false)

		# Then push (if target still alive) - centralized move handles collision damage + spatial sync
		if target.is_alive():
			var destination = CollisionSystem.calculate_push_destination(actor.cell, target_cell, push_distance)
			await game_board.move_unit_to_cell(target, destination, "push", true, false)

		hit_units.append(target)
		print("[ShieldBash] ", actor.unit_name, " bashed ", target.unit_name, " for ", base_damage, " damage and pushed!")

	# Emit event
	EventBus.ability_used.emit(actor, self, hit_units)


func get_valid_targets(actor: Unit, game_state: GameState) -> Array[Vector2]:
	var targets: Array[Vector2] = []

	# Get all cells in range
	for x in range(-range, range + 1):
		for y in range(-range, range + 1):
			var cell = actor.cell + Vector2(x, y)

			# Must be in bounds and not the caster's own cell
			if not game_state.grid.is_within_bounds(cell):
				continue
			if cell == actor.cell:
				continue

			# Any cell in range is targetable (empty, friendly, or enemy).
			targets.append(cell)

	return targets


func get_affected_cells(target_cell: Vector2, caster_cell: Vector2, game_state: GameState, caster: Unit = null) -> Array[Vector2]:
	return [target_cell]

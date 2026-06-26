## Whirlwind: Push all adjacent enemies 1 cell away in all directions.
## Demonstrates: AoE push ability
class_name WhirlwindAbility
extends Ability

@export var push_distance: int = 1


func _init() -> void:
	ability_name = "Whirlwind"
	description = "Push all adjacent enemies away 1 cell"
	action_point_cost = 3
	range = 1
	cooldown_turns = 3
	ai_priority = 70


func execute(actor: Unit, target_cell: Vector2, game_board) -> void:
	var game_state = GameState.new(game_board.get_all_units(), game_board.grid, game_board.turn_manager.round_number)

	if not can_use(actor, game_state):
		EventBus.ability_failed.emit(actor, self, "Cannot use ability")
		return

	# Pay costs
	actor.spend_action_points(action_point_cost)
	current_cooldown = cooldown_turns

	print("[Whirlwind] ", actor.unit_name, " unleashes a whirlwind!")

	# Play attack animation
	await actor.play_attack()

	# Find all adjacent enemies
	var adjacent_cells = [
		actor.cell + Vector2.RIGHT,
		actor.cell + Vector2.LEFT,
		actor.cell + Vector2.UP,
		actor.cell + Vector2.DOWN
	]

	var hit_units: Array[Unit] = []

	# Push each adjacent enemy
	for cell in adjacent_cells:
		var unit = game_state.get_unit_at(cell)
		if unit and unit.team != actor.team and unit.is_alive():
			hit_units.append(unit)

			# Push away from actor (centralized move handles collision damage + spatial sync)
			var destination = CollisionSystem.calculate_push_destination(actor.cell, cell, push_distance)
			await game_board.move_unit_to_cell(unit, destination, "push", true, false)

			# Small delay between pushes for visual clarity
			await game_board.get_tree().create_timer(0.1).timeout

	EventBus.ability_used.emit(actor, self, hit_units)
	print("[Whirlwind] Pushed ", hit_units.size(), " enemies!")


func get_valid_targets(actor: Unit, game_state: GameState) -> Array[Vector2]:
	# Can always target self (ability is centered on caster)
	return [actor.cell]


func get_affected_cells(target_cell: Vector2, caster_cell: Vector2, game_state: GameState, caster: Unit = null) -> Array[Vector2]:
	# Show all adjacent cells
	return [
		caster_cell + Vector2.RIGHT,
		caster_cell + Vector2.LEFT,
		caster_cell + Vector2.UP,
		caster_cell + Vector2.DOWN
	]

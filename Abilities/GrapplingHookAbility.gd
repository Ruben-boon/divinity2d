## Grappling Hook: Shoots in a straight line, hooks the first enemy hit, pulls them toward you.
## Works like a projectile - blocked by units in the way.
class_name GrapplingHookAbility
extends Ability

@export var pull_distance: int = 2


func _init() -> void:
	ability_name = "Grappling Hook"
	description = "Shoot a hook in a straight line, pull the first unit hit 2 cells toward you"
	action_point_cost = 2
	range = 6
	cooldown_turns = 2
	ai_priority = 55


func execute(actor: Unit, target_cell: Vector2, game_board) -> void:
	var game_state = GameState.new(game_board.get_all_units(), game_board.grid, game_board.turn_manager.round_number)

	if not can_use(actor, game_state):
		EventBus.ability_failed.emit(actor, self, "Cannot use ability")
		return

	# Get the targeting pattern
	var line_pattern = targeting_pattern as LineProjectilePattern
	if not line_pattern:
		push_error("[GrapplingHook] Invalid targeting pattern - must be LineProjectilePattern!")
		return

	# Find the first unit hit in the line (any team - friend or foe can be hooked).
	var target = line_pattern.get_first_unit_in_line(actor.cell, target_cell, actor, game_state, range)

	# A hook needs something to grab - if the line is empty there's nothing to pull.
	if not target:
		EventBus.ability_failed.emit(actor, self, "No target hit by grappling hook")
		return

	# Don't hook yourself
	if target == actor:
		EventBus.ability_failed.emit(actor, self, "Cannot hook yourself")
		return

	# Calculate current distance to target
	var current_distance = int(abs(target.cell.x - actor.cell.x) + abs(target.cell.y - actor.cell.y))

	# If target is already adjacent (distance 1), don't pull
	if current_distance <= 1:
		EventBus.ability_failed.emit(actor, self, "Target is already adjacent")
		print("[GrapplingHook] Target is already adjacent, no pull needed")
		return

	# Pay costs (only after validation passes)
	actor.spend_action_points(action_point_cost)
	current_cooldown = cooldown_turns

	# Face target and play attack animation (throwing hook)
	await actor.play_attack(target.cell)

	# Pull enemy - use game_board's centralized movement system
	var pull_direction = CollisionSystem.get_pull_direction(actor.cell, target.cell)

	# Calculate actual pull distance: pull them close but not ON TOP of the player
	# We want them to end up adjacent (distance 1), not overlapping (distance 0)
	var actual_pull_distance = min(pull_distance, current_distance - 1)
	var destination = target.cell + (pull_direction * actual_pull_distance)

	print("[GrapplingHook] Pulling ", target.unit_name, " from ", target.cell, " to ", destination, " (distance: ", actual_pull_distance, ")")
	await game_board.move_unit_to_cell(target, destination, "pull", true, false)

	EventBus.ability_used.emit(actor, self, [target])
	print("[GrapplingHook] ", actor.unit_name, " hooked ", target.unit_name, " and pulled them closer!")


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

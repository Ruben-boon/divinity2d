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

	# Get the targeting pattern
	var line_pattern = targeting_pattern as LineProjectilePattern
	if not line_pattern:
		push_error("[DashStrike] Invalid targeting pattern - must be LineProjectilePattern!")
		return

	# Find the first unit hit in the line
	var target = line_pattern.get_first_unit_in_line(actor.cell, target_cell, actor, game_state, range)

	if not target:
		EventBus.ability_failed.emit(actor, self, "No target hit by dash")
		return

	# Check team (should only hit enemies)
	if target.team == actor.team:
		EventBus.ability_failed.emit(actor, self, "Cannot dash to allies")
		return

	# Calculate current distance to target
	var current_distance = int(abs(target.cell.x - actor.cell.x) + abs(target.cell.y - actor.cell.y))

	# If target is already adjacent (distance 1), can't dash
	if current_distance <= 1:
		EventBus.ability_failed.emit(actor, self, "Target is too close for dash")
		print("[DashStrike] Target is already adjacent, can't dash")
		return

	# Pay costs (only after validation passes)
	actor.spend_action_points(action_point_cost)
	current_cooldown = cooldown_turns

	# Face target and play attack animation
	await actor.play_attack(target.cell)

	# Dash to enemy - move caster adjacent to target
	var dash_direction = CollisionSystem.get_push_direction(actor.cell, target.cell)

	# Move to cell adjacent to target (distance 1), not ON TOP of target
	var destination = target.cell - dash_direction

	print("[DashStrike] Dashing ", actor.unit_name, " from ", actor.cell, " to ", destination, " (adjacent to ", target.unit_name, ")")

	# Move the caster (using charge movement type for visual flair)
	await game_board.move_unit_to_cell(actor, destination, "charge", false, false)

	# Deal damage to target
	target.take_damage(damage_amount)
	EventBus.unit_damaged.emit(target, damage_amount, actor, "physical")

	if OS.is_debug_build():
		print("[DashStrike] ", actor.unit_name, " deals ", damage_amount, " damage to ", target.unit_name)

	EventBus.ability_used.emit(actor, self, [target])
	print("[DashStrike] ", actor.unit_name, " dashed to ", target.unit_name, " and struck them!")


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

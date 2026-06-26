## Angelic Force: Strikes a plus-shaped area (center + 4 cardinal arms) with holy
## power. Every enemy in the plus takes holy damage. Enemies caught on one of the
## arm cells are also shoved 1 cell outward (in that arm's direction); an enemy on
## the center cell is hit but not pushed.
class_name AngelicForceAbility
extends Ability

## Holy damage dealt to every enemy in the plus.
@export var damage_amount: int = 3
## How far an arm-cell hit shoves the target outward from the center.
@export var push_distance: int = 1


func execute(actor: Unit, target_cell: Vector2, game_board) -> void:
	var game_state = GameState.new(game_board.get_all_units(), game_board.grid, game_board.turn_manager.round_number)

	if not can_use(actor, game_state):
		EventBus.ability_failed.emit(actor, self, "Cannot use ability")
		return

	# Pay costs (only after validation passes).
	if actor.has_method("spend_action_points"):
		actor.spend_action_points(_get_effective_cost(actor))
		current_cooldown = _get_effective_cooldown(actor)

	# Face and wind up toward the center of the plus.
	await actor.play_attack(target_cell)

	# Play the angelic wings effect over the targeted area.
	if impact_sprite:
		await _spawn_impact_effect(target_cell, [target_cell], game_board)

	# The four cardinal arms of the plus, each with its outward push direction.
	var arms := {
		Vector2.RIGHT: Vector2.RIGHT,
		Vector2.LEFT: Vector2.LEFT,
		Vector2.UP: Vector2.UP,
		Vector2.DOWN: Vector2.DOWN,
	}

	var hit_units: Array[Unit] = []

	# Center cell: damage only, no push.
	var center_unit := game_state.get_unit_at(target_cell)
	if center_unit and center_unit.team != actor.team and center_unit.is_alive():
		_strike(actor, center_unit)
		hit_units.append(center_unit)

	# Arm cells: damage, then shove outward.
	for offset in arms:
		var cell: Vector2 = target_cell + offset
		if not game_board.grid.is_within_bounds(cell):
			continue

		var unit := game_state.get_unit_at(cell)
		if not unit or unit.team == actor.team or not unit.is_alive():
			continue

		_strike(actor, unit)
		hit_units.append(unit)

		# Shove outward along this arm's direction (collision-safe).
		if game_board.has_method("move_unit_to_cell"):
			var destination: Vector2 = unit.cell + (arms[offset] * push_distance)
			await game_board.move_unit_to_cell(unit, destination, "push", true, false)

	# Even if nothing was caught, the ability still fired (animation played, costs paid).
	EventBus.ability_used.emit(actor, self, hit_units)


## Applies the holy damage to a single target.
func _strike(actor: Unit, target: Unit) -> void:
	target.take_damage(damage_amount)
	EventBus.unit_damaged.emit(target, damage_amount, actor, "holy")


func get_valid_targets(actor: Unit, game_state: GameState) -> Array[Vector2]:
	if targeting_pattern:
		return targeting_pattern.get_valid_targets(actor.cell, actor, game_state, _get_effective_range(actor))
	return []


func get_affected_cells(target_cell: Vector2, caster_cell: Vector2, game_state: GameState, caster: Unit = null) -> Array[Vector2]:
	if targeting_pattern:
		return targeting_pattern.get_affected_cells(target_cell, caster_cell, game_state, caster, self)
	return [target_cell]

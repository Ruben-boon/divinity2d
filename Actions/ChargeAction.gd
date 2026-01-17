## Action that charges the caster toward a target cell in a straight line.
## Stops at the first collision (enemy, ally, or terrain).
## Deals damage to the first enemy hit.
class_name ChargeAction
extends Action

## Damage dealt on collision with enemy
var charge_damage: int = 15

## Maximum charge distance
var max_distance: int = 3


func _init(_charge_damage: int = 15, _max_distance: int = 3) -> void:
	charge_damage = _charge_damage
	max_distance = _max_distance


## Executes the charge action.
## Returns true if charge succeeded (moved at least 1 cell), false otherwise.
func execute(caster: Unit, target_cell: Vector2, game_board: GameBoard) -> bool:
	if not caster or not caster.is_alive():
		print("[ChargeAction] Caster is invalid or dead!")
		return false

	var start_cell = caster.cell
	var direction = _get_direction(start_cell, target_cell)

	if direction == Vector2.ZERO:
		print("[ChargeAction] Cannot charge to same cell!")
		return false

	print("[ChargeAction] ", caster.unit_name, " charges toward ", target_cell)

	# Trace path until collision or max distance
	var current_cell = start_cell
	var moved = false
	var hit_enemy: Unit = null

	for i in range(1, max_distance + 1):
		var next_cell = start_cell + (direction * i)

		# Check bounds
		if not game_board.grid.is_within_bounds(next_cell):
			print("[ChargeAction] Hit map boundary at ", next_cell)
			break

		# Check terrain
		if game_board.terrain_layer and not game_board.terrain_layer.is_walkable(next_cell):
			print("[ChargeAction] Hit terrain at ", next_cell)
			break

		# Check unit collision
		if game_board.is_occupied(next_cell):
			var occupant = game_board._units[next_cell]
			print("[ChargeAction] Collided with ", occupant.unit_name, " at ", next_cell)

			# Deal damage if enemy
			if occupant.team != caster.team:
				hit_enemy = occupant
				occupant.take_damage(charge_damage, caster)
				print("[ChargeAction] Hit enemy for ", charge_damage, " damage!")

			# Stop charging (can't move through units)
			break

		# No collision - move to this cell
		current_cell = next_cell
		moved = true

	# Move caster to final position
	if moved and current_cell != start_cell:
		var success = await game_board.move_unit_to_cell(caster, current_cell, "charge", false, false)

		if success:
			print("[ChargeAction] Charge succeeded! Moved to ", current_cell)
			if hit_enemy:
				EventBus.emit_signal("attack_hit", caster, hit_enemy, charge_damage, false)
			return true
		else:
			print("[ChargeAction] Movement failed!")
			return false
	else:
		print("[ChargeAction] Could not move!")
		return false


## Calculates the cardinal direction from start to target (normalized).
func _get_direction(from_cell: Vector2, to_cell: Vector2) -> Vector2:
	var diff = to_cell - from_cell

	# Normalize to cardinal direction (prefer horizontal if diagonal)
	if abs(diff.x) > abs(diff.y):
		return Vector2(sign(diff.x), 0)
	elif abs(diff.y) > abs(diff.x):
		return Vector2(0, sign(diff.y))
	elif abs(diff.x) == abs(diff.y) and diff.x != 0:
		# Exactly diagonal - prefer horizontal
		return Vector2(sign(diff.x), 0)
	else:
		return Vector2.ZERO

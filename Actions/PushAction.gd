## Action that pushes a target unit away from the caster.
## Can push both allies and enemies.
## Pushed units take collision damage if blocked by terrain or other units.
class_name PushAction
extends Action

## Target unit to push
var target_unit: Unit

## Direction to push (calculated from caster position to target)
var push_direction: Vector2

## Number of cells to push
var push_distance: int = 1


func _init(_target_unit: Unit = null, _push_distance: int = 1) -> void:
	target_unit = _target_unit
	push_distance = _push_distance


## Executes the push action.
## Returns true if push succeeded, false if blocked.
func execute(caster: Unit, _target_cell: Vector2, game_board: GameBoard) -> bool:
	if not target_unit or not target_unit.is_alive():
		print("[PushAction] Target unit is invalid or dead!")
		return false

	# Calculate push direction (from caster toward target)
	push_direction = CollisionSystem.get_push_direction(caster.cell, target_unit.cell)

	# Calculate destination
	var destination = target_unit.cell + (push_direction * push_distance)

	print("[PushAction] ", caster.unit_name, " pushes ", target_unit.unit_name, " ", push_distance, " cells toward ", destination)

	# Use centralized movement (handles collision, damage, events)
	var success = await game_board.move_unit_to_cell(target_unit, destination, "push", true, false)

	if success:
		EventBus.emit_signal("unit_pushed", caster, target_unit, destination, push_distance)
		print("[PushAction] Push succeeded!")
	else:
		print("[PushAction] Push blocked by collision!")

	return success

## Action that instantly teleports the caster to a target cell.
## Does not trigger opportunity attacks (since it's instant).
## Blocked by occupied cells (can't teleport into units).
class_name TeleportAction
extends Action

## Whether to allow teleporting onto occupied cells (default: false)
var allow_occupied: bool = false


func _init(_allow_occupied: bool = false) -> void:
	allow_occupied = _allow_occupied


## Executes the teleport action.
## Returns true if teleport succeeded, false if blocked.
func execute(caster: Unit, target_cell: Vector2, game_board: GameBoard) -> bool:
	if not caster or not caster.is_alive():
		print("[TeleportAction] Caster is invalid or dead!")
		return false

	# Check if target is occupied (unless allowed)
	if not allow_occupied and game_board.is_occupied(target_cell):
		print("[TeleportAction] Cannot teleport to occupied cell!")
		return false

	print("[TeleportAction] ", caster.unit_name, " teleports to ", target_cell)

	# Use centralized movement (instant, no animation for now)
	var success = await game_board.move_unit_to_cell(caster, target_cell, "teleport", false, false)

	if success:
		EventBus.emit_signal("unit_teleported", caster, caster.cell, target_cell)
		print("[TeleportAction] Teleport succeeded!")
	else:
		print("[TeleportAction] Teleport blocked!")

	return success

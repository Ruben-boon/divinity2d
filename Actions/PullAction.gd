## Action that pulls a target unit toward the caster.
## Can pull both allies and enemies.
## Pulled units take collision damage if blocked by terrain or other units.
class_name PullAction
extends Action

## Target unit to pull
var target_unit: Unit

## Direction to pull (calculated from target position toward caster)
var pull_direction: Vector2

## Number of cells to pull
var pull_distance: int = 1


func _init(_target_unit: Unit = null, _pull_distance: int = 1) -> void:
	target_unit = _target_unit
	pull_distance = _pull_distance


## Executes the pull action.
## Returns true if pull succeeded, false if blocked.
func execute(caster: Unit, _target_cell: Vector2, game_board: GameBoard) -> bool:
	if not target_unit or not target_unit.is_alive():
		print("[PullAction] Target unit is invalid or dead!")
		return false

	# Calculate pull direction (from target toward caster)
	pull_direction = CollisionSystem.get_pull_direction(target_unit.cell, caster.cell)

	# Calculate destination
	var destination = target_unit.cell + (pull_direction * pull_distance)

	print("[PullAction] ", caster.unit_name, " pulls ", target_unit.unit_name, " ", pull_distance, " cells toward ", destination)

	# Use centralized movement (handles collision, damage, events)
	var success = await game_board.move_unit_to_cell(target_unit, destination, "pull", true, false)

	if success:
		EventBus.emit_signal("unit_pulled", caster, target_unit, destination)
		print("[PullAction] Pull succeeded!")
	else:
		print("[PullAction] Pull blocked by collision!")

	return success

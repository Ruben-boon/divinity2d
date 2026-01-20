## Event fired when a unit moves.
## Used for opportunity attacks, tile effects, and position-based triggers.
class_name MovementEvent
extends GameEvent

## The unit that is moving
var unit: Unit

## Starting cell
var from_cell: Vector2

## Ending cell
var to_cell: Vector2

## Type of movement (VOLUNTARY, FORCED, TELEPORT, ABILITY)
var movement_type: int  # MovementType.Type enum

## Path taken (for opportunity attack checking)
var path: Array[Vector2] = []

## Additional context
var context: Dictionary = {}


func _init(p_unit: Unit, p_from: Vector2, p_to: Vector2, p_type: int = 0):
	super._init()
	unit = p_unit
	from_cell = p_from
	to_cell = p_to
	movement_type = p_type


## Returns the distance moved (Manhattan).
func get_distance() -> int:
	return int(abs(to_cell.x - from_cell.x) + abs(to_cell.y - from_cell.y))


## Checks if movement is voluntary (triggers opportunity attacks).
func is_voluntary() -> bool:
	return movement_type == 0  # MovementType.Type.VOLUNTARY


func get_debug_string() -> String:
	var unit_name = unit.unit_name if unit else "unknown"
	var type_names = ["VOLUNTARY", "FORCED", "TELEPORT", "ABILITY"]
	var type_str = type_names[movement_type] if movement_type < 4 else "UNKNOWN"
	return "[MovementEvent] %s moved from %s to %s (%s)" % [unit_name, from_cell, to_cell, type_str]

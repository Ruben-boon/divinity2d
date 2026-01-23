## Targets only the caster (self-buff abilities).
class_name SelfTargetPattern
extends TargetingPattern


func get_valid_targets(caster_cell: Vector2, caster: Unit, game_state: GameState, max_range: int) -> Array[Vector2]:
	# Only valid target is caster's own cell
	return [caster_cell]


func get_affected_cells(target_cell: Vector2, caster_cell: Vector2, game_state: GameState, caster: Unit = null, ability = null) -> Array[Vector2]:
	# Only affects caster
	return [caster_cell]

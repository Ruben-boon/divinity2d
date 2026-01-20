## Rooted status effect - prevents movement but allows actions.
class_name RootedEffect
extends StatusEffect


func _init(turns: int = 1) -> void:
	effect_name = "Rooted"
	description = "Cannot move"
	duration = turns
	is_buff = false
	prevents_movement = true

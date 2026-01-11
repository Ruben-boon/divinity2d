## Haste status effect - increases speed.
class_name HasteEffect
extends StatusEffect


func _init(speed_bonus: int = 3, turns: int = 3) -> void:
	effect_name = "Haste"
	description = "Increased speed"
	duration = turns
	is_buff = true
	speed_modifier = speed_bonus

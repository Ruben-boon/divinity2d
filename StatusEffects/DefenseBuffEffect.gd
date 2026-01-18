## Attack buff status effect - increases attack temporarily.
## (Converted from DefenseBuffEffect after removing defense stat)
class_name DefenseBuffEffect
extends StatusEffect


func _init(attack_bonus: int = 1, turns: int = 3) -> void:
	effect_name = "Power Boost"
	description = "Increased attack power"
	duration = turns
	is_buff = true
	attack_modifier = attack_bonus

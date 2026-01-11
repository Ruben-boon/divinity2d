## Stun status effect - prevents all actions.
class_name StunEffect
extends StatusEffect


func _init(turns: int = 1) -> void:
	effect_name = "Stun"
	description = "Cannot act"
	duration = turns
	is_buff = false
	prevents_action = true

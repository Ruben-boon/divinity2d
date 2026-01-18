## Poison status effect - deals damage each turn.
class_name PoisonEffect
extends StatusEffect


func _init(damage: int = 1, turns: int = 3) -> void:
	effect_name = "Poison"
	description = "Takes damage each turn"
	duration = turns
	is_buff = false
	damage_per_turn = damage

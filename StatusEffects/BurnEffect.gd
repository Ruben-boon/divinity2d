## Burn status effect - deals fire damage each turn.
class_name BurnEffect
extends StatusEffect


func _init(damage: int = 5, turns: int = 3) -> void:
	effect_name = "Burn"
	description = "Taking fire damage over time"
	duration = turns
	is_buff = false
	damage_per_turn = damage

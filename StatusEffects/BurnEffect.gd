## Burn status effect - deals fire damage each turn.
class_name BurnEffect
extends StatusEffect


func _init(damage: int = 1, turns: int = 3) -> void:
	effect_name = "Burn"
	description = "Taking fire damage over time"
	duration = turns
	is_buff = false
	damage_per_turn = damage

	# Set icon (choose any icon from UI Elements/Icons/)
	icon = load("res://UI Elements/Icons/Icon_09.png")

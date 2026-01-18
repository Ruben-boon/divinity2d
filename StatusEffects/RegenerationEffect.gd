## Regeneration status effect - heals each turn.
class_name RegenerationEffect
extends StatusEffect


func _init(heal: int = 1, turns: int = 5) -> void:
	effect_name = "Regeneration"
	description = "Restores HP each turn"
	duration = turns
	is_buff = true
	heal_per_turn = heal

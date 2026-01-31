## Strength status effect - increases attack power.
## Stacks with multiple applications, can be dispelled.
class_name StrengthEffect
extends StatusEffect


func _init(stacks: int = 1, turns: int = -1) -> void:
	effect_name = "Strength"
	description = "+%d Attack" % stacks
	duration = turns  # -1 = permanent for combat
	is_buff = true
	attack_modifier = stacks


## Update description when stacks change
func set_stacks(new_stacks: int) -> void:
	attack_modifier = new_stacks
	description = "+%d Attack" % new_stacks

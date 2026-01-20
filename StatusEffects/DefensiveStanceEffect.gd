## Defensive Stance status effect - reduces incoming damage.
## Units in defensive stance take reduced damage for a few turns.
class_name DefensiveStanceEffect
extends StatusEffect


## Damage reduction percentage (0-100). Default 50% damage reduction.
@export_range(0, 100) var damage_reduction_percent: int = 50


func _init(reduction: int = 50, turns: int = 3) -> void:
	effect_name = "Defensive Stance"
	description = "Taking " + str(reduction) + "% less damage"
	duration = turns
	is_buff = true
	damage_reduction_percent = reduction

	# Set default shield icon (Icon_04 is typically a shield)
	# You can change this to any icon in UI Elements/Icons/
	icon = load("res://UI Elements/Icons/Icon_04.png")


## Returns the amount of damage that should be blocked.
## Call this when unit takes damage to reduce incoming damage.
func calculate_damage_reduction(incoming_damage: int) -> int:
	var reduction = int(incoming_damage * damage_reduction_percent / 100.0)
	return reduction


## Override get_tooltip to show damage reduction.
func get_tooltip() -> String:
	var text = effect_name + "\n" + description

	if duration > 0:
		text += "\nDuration: " + str(duration) + " turns"
	elif duration == -1:
		text += "\nPermanent"

	text += "\nBlocks " + str(damage_reduction_percent) + "% of incoming damage"

	return text

## Defense status effect - grants temporary defense points that absorb damage.
## Defense points are consumed before HP when taking damage.
class_name DefenseEffect
extends StatusEffect


## Defense points granted by this effect.
@export var defense_amount: int = 3


func _init(defense: int = 3, turns: int = 1) -> void:
	effect_name = "Defense"
	description = "Blocking " + str(defense) + " damage"
	duration = turns
	is_buff = true
	defense_amount = defense

	# Set shield icon
	icon = load("res://UI Elements/Icons/Icon_04.png")


## Called when effect is first applied to unit.
## Grants defense points to the unit.
func on_applied(unit: Unit) -> void:
	super.on_applied(unit)

	# Grant defense points
	unit.current_defense += defense_amount

	# Show floating protect number
	unit.spawn_protect_number(defense_amount)

	if OS.is_debug_build():
		print("[DefenseEffect] Granted ", defense_amount, " defense to ", unit.unit_name, " (total defense: ", unit.current_defense, ")")


## Called at the end of unit's turn.
## Removes defense points if the effect is about to expire.
func on_turn_end(unit: Unit) -> void:
	# Call parent to handle duration
	super.on_turn_end(unit)

	# If this is the last turn (about to expire), remove any remaining defense
	if is_expired():
		# Remove up to the amount this effect granted (clamped by current defense)
		var defense_to_remove = min(unit.current_defense, defense_amount)
		unit.current_defense -= defense_to_remove

		if OS.is_debug_build():
			print("[DefenseEffect] Expired! Removed ", defense_to_remove, " defense from ", unit.unit_name, " (defense: ", unit.current_defense + defense_to_remove, " → ", unit.current_defense, ")")


## Override get_tooltip to show defense amount.
func get_tooltip() -> String:
	var text = effect_name + "\n" + description

	if duration > 0:
		text += "\nDuration: " + str(duration) + " turns"
	elif duration == -1:
		text += "\nPermanent"

	text += "\nBlocks up to " + str(defense_amount) + " damage"

	return text

## Stealth status effect - unit cannot be targeted by enemy AI.
## Unit can still be attacked if in the way, but won't be prioritized.
class_name StealthEffect
extends StatusEffect


func _init(turns: int = 3) -> void:
	effect_name = "Stealth"
	description = "Hidden from enemy targeting"
	duration = turns
	is_buff = true


## Called when effect is first applied - fade the unit slightly.
func on_applied(unit: Unit) -> void:
	super.on_applied(unit)  # Call base implementation

	# Fade unit to 60% opacity to show stealth
	if unit.has_node("PathFollow2D/Sprite"):
		var sprite = unit.get_node("PathFollow2D/Sprite")
		sprite.modulate.a = 0.6
		if OS.is_debug_build():
			print("[StealthEffect] Faded ", unit.unit_name, " to 60% opacity")

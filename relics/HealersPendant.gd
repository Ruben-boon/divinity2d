## Healer's Pendant - Increases all healing by 30%.
## Example relic demonstrating healing modifier.
class_name HealersPendant
extends Relic


func _on_activate() -> void:
	# +30% healing to all healing abilities
	add_percent_modifier(
		ModifierQuery.Type.HEALING,
		30.0
	)

	if OS.is_debug_build():
		print("[HealersPendant] +30% healing to all abilities activated")

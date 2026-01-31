## Iron Skin - Reduces all incoming damage by 20%.
## Example relic demonstrating defensive damage reduction modifier.
class_name IronSkin
extends Relic


func _on_activate() -> void:
	# Reduce incoming damage by 20% (multiply by 0.8)
	add_percent_modifier(
		ModifierQuery.Type.DAMAGE_TAKEN,
		-25.0  # Negative percent = reduction
	)

	if OS.is_debug_build():
		print("[IronSkin] -20% damage taken activated")

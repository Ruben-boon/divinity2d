## Efficient Caster - Reduces action point cost of all abilities by 1.
## Example relic demonstrating cost reduction modifier.
class_name EfficientCaster
extends Relic


func _on_activate() -> void:
	# Reduce AP cost of all abilities by 1 (minimum 0)
	add_flat_modifier(
		ModifierQuery.Type.ABILITY_COST,
		-1.0
	)

	if OS.is_debug_build():
		print("[EfficientCaster] -1 AP cost to all abilities activated")

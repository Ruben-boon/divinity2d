## Quick Recharge - Reduces cooldown of all abilities by 1 turn.
## Example relic demonstrating cooldown reduction modifier.
class_name QuickRecharge
extends Relic


func _on_activate() -> void:
	# Reduce cooldown of all abilities by 1 turn (minimum 0)
	add_flat_modifier(
		ModifierQuery.Type.ABILITY_COOLDOWN,
		-1.0
	)

	if OS.is_debug_build():
		print("[QuickRecharge] -1 turn cooldown to all abilities activated")

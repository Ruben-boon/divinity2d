## Cloak of Shadows - Grants Stealth at the start of the first turn.
## Example relic demonstrating combat_started event listener.
class_name CloakOfShadows
extends Relic


func _on_activate() -> void:
	# Connect to combat_started event
	connect_event(EventBus.combat_started, _on_combat_started)

	if OS.is_debug_build():
		print("[CloakOfShadows] Ready to grant Stealth on first turn")


func _on_combat_started() -> void:
	if not owner:
		return

	# Apply Stealth status effect for 2 turns
	var stealth_effect = StealthEffect.new(2)
	owner.add_status_effect(stealth_effect)

	if OS.is_debug_build():
		print("[CloakOfShadows] Granted Stealth (2 turns) to ", owner.unit_name)

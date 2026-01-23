## Vajra - At the start of each combat, gain 1 Strength.
## Classic StS relic demonstrating combat start stat bonus.
class_name Vajra
extends Relic


func _on_activate() -> void:
	connect_event(EventBus.combat_started, _on_combat_started)


func _on_combat_started() -> void:
	# Add +1 Attack at combat start
	add_flat_modifier(ModifierQuery.Type.ATTACK, 1.0)

	if OS.is_debug_build():
		print("[Vajra] %s gains +1 Attack at combat start" % owner.unit_name)

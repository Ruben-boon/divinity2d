## Vajra - At the start of each combat, gain 1 Strength.
## Classic StS relic demonstrating combat start stat bonus.
class_name Vajra
extends Relic


func _on_activate() -> void:
	connect_event(EventBus.combat_started, _on_combat_started)


func _on_combat_started() -> void:
	if not owner:
		return

	# Apply Strength status effect (+1 Attack, permanent for combat)
	var strength_effect = StrengthEffect.new(1, -1)  # 1 stack, -1 = permanent
	owner.add_status_effect(strength_effect)

	if OS.is_debug_build():
		print("[Vajra] %s gains Strength (+1 Attack) at combat start" % owner.unit_name)

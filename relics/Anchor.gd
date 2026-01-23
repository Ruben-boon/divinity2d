## Anchor - Start each combat with 10 Block.
## Adapted for tactical RPG: Applies defensive stance (damage reduction) for 1 turn.
class_name Anchor
extends Relic


func _on_activate() -> void:
	connect_event(EventBus.combat_started, _on_combat_started)


func _on_combat_started() -> void:
	# Apply defensive stance (30% damage reduction for 1 turn)
	# This is equivalent to "Block" in StS - temporary damage absorption
	var defensive_stance = DefensiveStanceEffect.new(30, 1)
	owner.add_status_effect(defensive_stance)

	if OS.is_debug_build():
		print("[Anchor] %s gains Defensive Stance (30%% DR for 1 turn) at combat start" % owner.unit_name)

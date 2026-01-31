## Blessed Amulet - Heal 1 HP at the start of each turn.
## Example relic demonstrating turn-based healing.
class_name BlessedAmulet
extends Relic


func _on_activate() -> void:
	# Connect to turn_started event
	connect_event(EventBus.turn_started, _on_turn_started)

	if OS.is_debug_build():
		print("[BlessedAmulet] Ready to heal at turn start")


func _on_turn_started(unit: Unit) -> void:
	# Only trigger for the owner of this relic
	if unit != owner:
		return

	# Heal 1 HP
	var healed = owner.heal(1)

	if OS.is_debug_build() and healed > 0:
		print("[BlessedAmulet] %s healed 1 HP (%d/%d)" % [owner.unit_name, owner.current_health, owner.max_health])

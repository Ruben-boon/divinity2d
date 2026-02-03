## Condition: Check if actor doesn't already have a specific buff.
## Use this to prevent wasting buffs (e.g., don't cast Haste if already hasted).
class_name BuffAbsentCondition
extends Condition

## Name of the buff status effect to check for
@export var buff_name: String = ""


func check(actor: Unit, ability: Ability, game_state: GameState) -> bool:
	if buff_name.is_empty():
		return true

	# Check if actor has this status effect
	var has_buff = actor.has_status_effect(buff_name)

	if OS.is_debug_build():
		print("[BuffAbsentCondition] %s has '%s' buff: %s" % [
			actor.unit_name, buff_name, "YES" if has_buff else "NO"
		])

	return not has_buff  # Condition passes if buff is ABSENT


func get_description() -> String:
	return "Don't have '%s' buff" % buff_name

## Condition: Check if at least one valid target is in range.
## Useful for preventing movement when no targets are reachable.
class_name TargetInRangeCondition
extends Condition


func check(actor: Unit, ability: Ability, game_state: GameState) -> bool:
	if not ability:
		return false

	var valid_targets = ability.get_valid_targets(actor, game_state)
	var has_targets = not valid_targets.is_empty()

	if OS.is_debug_build():
		print("[TargetInRangeCondition] %s has %d valid targets" % [
			ability.ability_name, valid_targets.size()
		])

	return has_targets


func get_description() -> String:
	return "Has valid targets in range"

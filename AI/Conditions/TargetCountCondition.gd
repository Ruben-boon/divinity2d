## Condition: Check if ability can hit minimum number of targets.
class_name TargetCountCondition
extends Condition

## Minimum number of targets required
@export var min_targets: int = 2


func check(actor: Unit, ability: Ability, game_state: GameState) -> bool:
	if not ability:
		return false

	var valid_targets = ability.get_valid_targets(actor, game_state)
	var target_count = valid_targets.size()

	if OS.is_debug_build():
		print("[TargetCountCondition] %s can hit %d targets (need %d)" % [
			ability.ability_name, target_count, min_targets
		])

	return target_count >= min_targets


func get_description() -> String:
	return "Can hit %d+ targets" % min_targets

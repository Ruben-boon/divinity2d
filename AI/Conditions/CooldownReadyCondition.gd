## Condition: Check if ability is off cooldown.
class_name CooldownReadyCondition
extends Condition

## Index of the ability to check (in EnemyUnit.abilities array)
@export var ability_index: int = 0


func check(actor: Unit, ability: Ability, game_state: GameState) -> bool:
	if not actor is EnemyUnit:
		return true  # Players don't have cooldown system yet

	var enemy = actor as EnemyUnit
	return enemy.is_ability_ready(ability_index)


func get_description() -> String:
	return "Ability cooldown is ready"

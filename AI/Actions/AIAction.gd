## Base class for AI actions.
## Represents a single action an enemy can take during their turn.
class_name AIAction
extends RefCounted

enum Type {
	MOVE,
	BASIC_ATTACK,
	ABILITY,
	WAIT
}

## Type of action
var type: Type = Type.WAIT

## Priority of this action (100 = highest, 10 = lowest)
var priority: int = 50

## Action point cost
var cost: int = 1

## Target cell for this action
var target_cell: Vector2 = Vector2.INF

## Movement cell (if action requires moving first)
var move_to_cell: Vector2 = Vector2.INF

## Associated ability (for ABILITY type)
var ability: Ability = null

## Ability index in EnemyUnit.abilities (for cooldown tracking)
var ability_index: int = -1

## Associated basic attack (for BASIC_ATTACK type)
var basic_attack: BasicAttack = null

## Metadata for debugging and logging
var metadata: Dictionary = {}


## Check if this action requires movement
func requires_movement() -> bool:
	return move_to_cell != Vector2.INF and move_to_cell != target_cell


## Get debug description
func get_description() -> String:
	match type:
		Type.MOVE:
			return "Move to %s" % move_to_cell
		Type.BASIC_ATTACK:
			return "Basic Attack at %s" % target_cell
		Type.ABILITY:
			if ability:
				return "%s at %s" % [ability.ability_name, target_cell]
			return "Ability at %s" % target_cell
		Type.WAIT:
			return "Wait"
	return "Unknown Action"

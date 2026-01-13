## Action wrapper for the Ability system.
## Integrates abilities with the Command Pattern action system.
## Allows abilities to work alongside MoveAction, AttackAction, WaitAction, etc.
class_name AbilityAction
extends Action

## The ability this action represents.
var ability: Ability


## Constructor that takes an Ability.
func _init(p_ability: Ability) -> void:
	ability = p_ability
	action_name = ability.ability_name if ability else "Unknown Ability"
	description = ability.description if ability else ""
	icon = ability.icon if ability else null


## Checks if the ability can be executed.
func can_execute(actor: Unit, target: Variant, game_state: GameState) -> bool:
	if not ability:
		return false

	# Check if ability can be used
	if not ability.can_use(actor, game_state):
		return false

	# Target should be a Vector2 (cell position)
	if not target is Vector2:
		return false

	var target_cell: Vector2 = target

	# Check if target is valid
	var valid_targets = ability.get_valid_targets(actor, game_state)
	return target_cell in valid_targets


## Returns all valid target cells for this ability.
func get_valid_targets(actor: Unit, game_state: GameState) -> Array:
	if not ability:
		return []

	return ability.get_valid_targets(actor, game_state)


## Executes the ability on the target cell.
func execute(actor: Unit, target: Variant, game_board) -> void:
	if not ability:
		push_error("[AbilityAction] No ability assigned!")
		return

	if not target is Vector2:
		push_error("[AbilityAction] Target must be a Vector2 cell position!")
		return

	var target_cell: Vector2 = target

	# Execute the ability
	ability.execute(actor, target_cell, game_board)


## Returns preview information for UI.
func get_preview_info(actor: Unit, target: Variant, game_state: GameState) -> Dictionary:
	if not ability or not target is Vector2:
		return super.get_preview_info(actor, target, game_state)

	var target_cell: Vector2 = target
	var preview = ability.get_preview(actor, target_cell, game_state)

	# Add base action info
	preview["action_name"] = action_name
	preview["valid"] = can_execute(actor, target, game_state)

	return preview


## Returns AI priority for this ability.
func get_ai_priority(actor: Unit, target: Variant, game_state: GameState) -> float:
	if not ability:
		return 0.0

	# Convert 0-100 priority to 0.0-1.0 float
	return ability.get_ai_priority(actor, game_state) / 100.0

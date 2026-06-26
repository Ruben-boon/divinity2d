## Bull Rush: Charge in a straight line up to 3 cells to the first enemy hit,
## slam into them for damage and shove them back 1 cell.
## Reuses DashStrike's charge logic but is capped to a short rush distance.
class_name BullRushAbility
extends DashStrikeAbility


func _init() -> void:
	ability_name = "Bull Rush"
	description = "Charge forward up to 3 cells into the first enemy, dealing 3 damage and knocking them back 1 cell."
	action_point_cost = 3
	range = 3
	cooldown_turns = 3
	ai_priority = 70


## After charging in and striking, shove the target back 1 cell from the
## caster's new (adjacent) position.
func _on_dash_hit(actor: Unit, target: Unit, game_board) -> void:
	if not target or not target.is_alive():
		return
	if not game_board or not game_board.has_method("move_unit_to_cell"):
		return

	var destination = CollisionSystem.calculate_push_destination(actor.cell, target.cell, 1)
	await game_board.move_unit_to_cell(target, destination, "push", true, false)

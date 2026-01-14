## Base class for enemy intents (attack previews).
## Intents show what an enemy will do at the start of their next turn.
## Intents target TILES, not units - whoever is on the tile gets hit.
class_name Intent
extends RefCounted

## The unit that will execute this intent.
var caster: Unit

## The target tile this intent aims at.
var target_cell: Vector2

## How much damage this intent will deal.
var damage: int

## Optional texture to display on the intent indicator.
var indicator_texture: Texture

## Optional color for the intent indicator (default: red for damage).
var indicator_color: Color = Color(1.0, 0.0, 0.0, 0.6)  # Semi-transparent red

## Tracks if this intent has already been executed (e.g., via opportunity attack).
## If true, the intent should not execute again on the enemy's turn.
var has_been_executed: bool = false


## Constructor.
func _init(p_caster: Unit, p_target_cell: Vector2, p_damage: int) -> void:
	caster = p_caster
	target_cell = p_target_cell
	damage = p_damage


## Checks if this intent is still valid (caster alive).
## Override in subclasses for additional validation.
func is_valid() -> bool:
	return caster != null and caster.is_alive()


## Returns the units that will be affected by this intent.
## Override in subclasses based on intent type.
func get_affected_units(game_state: GameState) -> Array[Unit]:
	var result: Array[Unit] = []
	var unit_at_target = game_state.get_unit_at(target_cell)
	if unit_at_target:
		result.append(unit_at_target)
	return result


## Executes the intent (deals damage).
## Override in subclasses for special behavior.
func execute(game_state: GameState) -> void:
	if not is_valid():
		return

	var hit_units = get_affected_units(game_state)

	# Play attack animation facing the target
	caster.play_attack(target_cell)

	for unit in hit_units:
		unit.take_damage(damage)
		EventBus.unit_damaged.emit(unit, damage, caster, "physical")

	# Mark as executed
	has_been_executed = true

	EventBus.intent_executed.emit(caster, self, hit_units)


## Shows the visual indicator for this intent.
## Override in subclasses to create visual representation.
func visualize() -> void:
	push_warning("Intent.visualize() not implemented in ", get_script().resource_path)


## Hides the visual indicator.
## Override in subclasses to remove visual representation.
func hide() -> void:
	push_warning("Intent.hide() not implemented in ", get_script().resource_path)


## Called when units move - allows projectile intents to recalculate paths.
## Override in subclasses if the intent needs to react to movement.
## Note: This is called AFTER opportunity attacks are resolved.
func on_unit_moved(moved_unit: Unit, from_cell: Vector2, to_cell: Vector2) -> void:
	pass  # Base implementation does nothing


## Returns preview info for tooltip display.
func get_preview_info() -> Dictionary:
	return {
		"damage": damage,
		"target_cell": target_cell,
		"is_valid": is_valid()
	}

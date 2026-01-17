## Heals the target.
## Restores health points up to maximum.
class_name HealEffect
extends AbilityEffect

@export var amount: int = 20
@export var can_overheal: bool = false  ## If true, can heal above max_health
@export var scales_with_stat: String = ""  ## Empty = fixed heal, "attack" = scales with caster's attack


func execute(caster: Unit, target: Unit, game_state: GameState, game_board = null) -> void:
	if not target or not target.is_alive():
		return

	# Calculate heal amount
	var heal_amount = amount

	# Apply stat scaling
	if scales_with_stat == "attack":
		heal_amount += caster.attack

	# Heal target
	var actual_heal = target.heal(heal_amount)

	# Emit event
	EventBus.unit_healed.emit(target, actual_heal, caster)

	# Debug
	if OS.is_debug_build():
		print("[HealEffect] ", caster.unit_name, " heals ", target.unit_name, " for ", actual_heal, " HP (", target.current_health, "/", target.max_health, ")")


func get_preview(caster: Unit, target: Unit, game_state: GameState) -> Dictionary:
	var preview = super.get_preview(caster, target, game_state)
	preview["heal_amount"] = amount
	preview["can_overheal"] = can_overheal

	# Show scaled heal if applicable
	if scales_with_stat == "attack" and caster:
		preview["heal_amount"] = amount + caster.attack

	return preview


func get_effect_type() -> String:
	return "Heal"

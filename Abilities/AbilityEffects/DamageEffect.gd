## Deals damage to the target.
## Supports different damage types, scaling, and critical hits.
class_name DamageEffect
extends AbilityEffect

@export var amount: int = 10
@export var damage_type: String = "physical"  ## physical, fire, ice, lightning, etc.
@export var can_crit: bool = true
@export var scales_with_stat: String = ""  ## Empty = fixed damage, "attack" = scales with caster's attack


func execute(caster: Unit, target: Unit, game_state: GameState, game_board = null) -> void:
	if not target or not target.is_alive():
		return

	# Calculate damage
	var final_damage = amount

	# Apply stat scaling
	if scales_with_stat == "attack":
		final_damage += caster.attack

	# Apply critical hit (if enabled and caster can crit)
	var is_crit = false
	if can_crit:
		var crit_roll = randi() % 100
		if crit_roll < caster.crit_chance:
			is_crit = true
			final_damage = int(final_damage * 1.5)  # 1.5x damage on crit

	# Deal damage
	target.take_damage(final_damage)

	# Emit events
	EventBus.unit_damaged.emit(target, final_damage, caster, damage_type)

	# Debug
	if OS.is_debug_build():
		var crit_text = " (CRIT!)" if is_crit else ""
		print("[DamageEffect] ", caster.unit_name, " deals ", final_damage, " ", damage_type, " damage to ", target.unit_name, crit_text)


func get_preview(caster: Unit, target: Unit, game_state: GameState) -> Dictionary:
	var preview = super.get_preview(caster, target, game_state)
	preview["damage"] = amount
	preview["damage_type"] = damage_type
	preview["can_crit"] = can_crit

	# Show scaled damage if applicable
	if scales_with_stat == "attack" and caster:
		preview["damage"] = amount + caster.attack

	return preview


func get_effect_type() -> String:
	return "Damage"

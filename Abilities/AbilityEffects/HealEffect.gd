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

	# Get ability context from caster if available
	var ability_tags: Array[String] = []
	if caster.has_method("get_current_ability"):
		var current_ability = caster.get_current_ability()
		if current_ability:
			ability_tags = current_ability.tags

	# Build context for modifier queries
	var context = {
		"owner": caster,
		"caster": caster,
		"target": target,
		"ability_tags": ability_tags
	}

	# Calculate base heal amount
	var base_heal = float(amount)

	# Apply stat scaling
	if scales_with_stat == "attack":
		# Use effective attack (includes status effects like buffs/debuffs)
		base_heal += caster.get_effective_attack()

	# Query healing modifiers (relics can modify this!)
	var modified_heal = ModifierSystem.query_value(
		ModifierQuery.Type.HEALING,
		base_heal,
		context
	)

	var final_heal = int(modified_heal)

	# Heal target
	var actual_heal = target.heal(final_heal)

	# Emit event
	EventBus.unit_healed.emit(target, actual_heal, caster)

	# Debug
	if OS.is_debug_build():
		var mod_text = ""
		if abs(modified_heal - base_heal) > 0.1:
			mod_text = " (base: %.0f)" % base_heal
		print("[HealEffect] %s heals %s for %d HP (%d/%d)%s" % [
			caster.unit_name,
			target.unit_name,
			actual_heal,
			target.current_health,
			target.max_health,
			mod_text
		])


func get_preview(caster: Unit, target: Unit, game_state: GameState) -> Dictionary:
	var preview = super.get_preview(caster, target, game_state)

	# Get ability context
	var ability_tags: Array[String] = []
	if caster and caster.has_method("get_current_ability"):
		var current_ability = caster.get_current_ability()
		if current_ability:
			ability_tags = current_ability.tags

	# Build context for modifier queries
	var context = {
		"owner": caster,
		"caster": caster,
		"target": target,
		"ability_tags": ability_tags
	}

	# Calculate base heal
	var base_heal = float(amount)

	# Show scaled heal if applicable
	if scales_with_stat == "attack" and caster:
		base_heal += caster.get_effective_attack()

	# Query effective healing
	var effective_heal = ModifierSystem.query_value(
		ModifierQuery.Type.HEALING,
		base_heal,
		context
	)

	preview["heal_amount"] = int(effective_heal)
	preview["base_heal"] = amount  # Show base for comparison
	preview["can_overheal"] = can_overheal

	return preview


func get_effect_type() -> String:
	return "Heal"

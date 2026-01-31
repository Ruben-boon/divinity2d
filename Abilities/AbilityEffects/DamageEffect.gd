## Deals damage to the target.
## Supports different damage types, scaling, and critical hits.
class_name DamageEffect
extends AbilityEffect

@export var amount: int = 10
@export var damage_type: String = "physical"  ## physical, fire, ice, lightning, etc.
@export var can_crit: bool = true
@export var scales_with_stat: String = ""  ## Empty = auto-detect from tags, "attack" = scales with attack, "magic_attack" = scales with magic attack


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
		"ability_tags": ability_tags,
		"damage_type": damage_type,
		"element": damage_type
	}

	# Calculate base damage
	var base_damage = float(amount)

	# Apply stat scaling
	var stat_to_scale = scales_with_stat

	# Auto-detect scaling based on ability tags if not explicitly set
	if stat_to_scale == "":
		if "magical" in ability_tags:
			stat_to_scale = "magic_attack"
		elif "physical" in ability_tags:
			stat_to_scale = "attack"

	# Apply the scaling
	if stat_to_scale == "attack":
		# Use effective attack (includes status effects like buffs/debuffs)
		base_damage += caster.get_effective_attack()
	elif stat_to_scale == "magic_attack":
		# Use effective magic attack (includes status effects like buffs/debuffs)
		base_damage += caster.get_effective_magic_attack()

	# Query damage modifiers (relics can modify this!)
	var modified_damage = ModifierSystem.query_value(
		ModifierQuery.Type.DAMAGE,
		base_damage,
		context
	)

	# Apply critical hit (if enabled and caster can crit)
	var is_crit = false
	if can_crit:
		# Query crit chance (relics can modify this!)
		var crit_chance = ModifierSystem.query_value(
			ModifierQuery.Type.CRIT_CHANCE,
			float(caster.crit_chance),
			context
		)

		var crit_roll = randi() % 100
		if crit_roll < crit_chance:
			is_crit = true
			# Query crit multiplier (relics can modify this!)
			var crit_mult = ModifierSystem.query_value(
				ModifierQuery.Type.CRIT_MULTIPLIER,
				1.5,
				context
			)
			modified_damage *= crit_mult

	var final_damage = int(modified_damage)

	# Create typed damage event
	var damage_event = DamageEvent.new(caster, target, final_damage, 0)  # damage_type enum TBD
	damage_event.is_crit = is_crit
	damage_event.context = context

	# Emit BEFORE event (relics can intercept and modify!)
	EventBus.before_damage_applied.emit(damage_event)

	# Check if cancelled
	if damage_event.is_cancelled():
		if OS.is_debug_build():
			print("[DamageEffect] Damage cancelled by event listener")
		return

	# Query damage reduction from target's perspective (defensive modifiers!)
	var target_context = {
		"owner": target,
		"caster": caster,
		"target": target,
		"damage_type": damage_type,
		"element": damage_type,
		"is_crit": is_crit
	}

	var damage_after_defense = ModifierSystem.query_value(
		ModifierQuery.Type.DAMAGE_TAKEN,
		float(damage_event.final_damage),
		target_context
	)

	damage_event.final_damage = max(0, int(damage_after_defense))  # Clamp to 0 minimum

	# Deal damage (use final_damage from event in case it was modified)
	target.take_damage(damage_event.final_damage, caster, is_crit)

	# Emit AFTER event (relics can react to damage dealt!)
	EventBus.after_damage_applied.emit(damage_event)

	# Emit legacy event for backwards compatibility
	EventBus.unit_damaged.emit(target, damage_event.final_damage, caster, damage_type)

	# Debug
	if OS.is_debug_build():
		var crit_text = " (CRIT!)" if is_crit else ""
		var offense_mod_text = ""
		if abs(modified_damage - base_damage) > 0.1:
			offense_mod_text = " (base: %.0f)" % base_damage
		var defense_mod_text = ""
		if abs(damage_after_defense - damage_event.final_damage) > 0.1:
			defense_mod_text = " → %.0f after defense modifiers" % damage_after_defense
			# Show relic names if target has them
			var relics = RelicManager.get_relics(target)
			if not relics.is_empty():
				var relic_names = []
				for relic in relics:
					relic_names.append(relic.relic_name)
				defense_mod_text += " [Relics: %s]" % ", ".join(relic_names)
		print("[DamageEffect] %s deals %d %s damage to %s%s%s%s" % [
			caster.unit_name,
			damage_event.final_damage,
			damage_type,
			target.unit_name,
			crit_text,
			offense_mod_text,
			defense_mod_text
		])


func get_preview(caster: Unit, target: Unit, game_state: GameState) -> Dictionary:
	var preview = super.get_preview(caster, target, game_state)
	preview["damage"] = amount
	preview["damage_type"] = damage_type
	preview["can_crit"] = can_crit

	# Show scaled damage if applicable
	if caster:
		if scales_with_stat == "attack":
			# Use effective attack (includes status effects)
			preview["damage"] = amount + caster.get_effective_attack()
		elif scales_with_stat == "magic_attack":
			# Use effective magic attack (includes status effects)
			preview["damage"] = amount + caster.get_effective_magic_attack()

	return preview


func get_effect_type() -> String:
	return "Damage"

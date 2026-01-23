## Applies a status effect to the target.
## Integrates with the existing StatusEffect system.
class_name ApplyStatusEffect
extends AbilityEffect

@export var status_effect: StatusEffect = null
@export var duration_override: int = -1  ## If > 0, overrides status effect's duration


func execute(caster: Unit, target: Unit, game_state: GameState, game_board = null) -> void:
	print("    [ApplyStatusEffect] Checking target: %s" % (target.unit_name if target else "null"))

	if not target or not target.is_alive():
		print("    [ApplyStatusEffect] ❌ Target invalid or dead")
		return

	if not status_effect:
		push_error("[ApplyStatusEffect] No status effect assigned!")
		return

	# Create a copy of the status effect
	var effect_copy = status_effect.duplicate()
	print("    [ApplyStatusEffect] Status effect: %s" % effect_copy.effect_name)
	print("    [ApplyStatusEffect] Original duration: %d, Override: %d" % [status_effect.duration, duration_override])

	# Get base duration (use override if specified)
	var base_duration = duration_override if duration_override > 0 else status_effect.duration

	# Get ability context from caster if available
	var ability_tags: Array[String] = []
	if caster.has_method("get_current_ability"):
		var current_ability = caster.get_current_ability()
		if current_ability:
			ability_tags = current_ability.tags

	# Get status effect tags
	var status_tags: Array[String] = []
	if "tags" in effect_copy:
		status_tags = effect_copy.tags

	# Build context for modifier queries
	var context = {
		"owner": caster,
		"caster": caster,
		"target": target,
		"ability_tags": ability_tags,
		"status_effect_tags": status_tags,
		"status_effect": effect_copy
	}

	# Query effective duration (relics can modify this!)
	var effective_duration = ModifierSystem.query_value(
		ModifierQuery.Type.STATUS_EFFECT_DURATION,
		float(base_duration),
		context
	)

	effect_copy.duration = max(1, int(effective_duration))  # Clamp to 1 minimum
	print("    [ApplyStatusEffect] Effective duration after modifiers: %d" % effect_copy.duration)

	# Apply to target
	print("    [ApplyStatusEffect] Applying to target...")
	target.add_status_effect(effect_copy)
	print("    [ApplyStatusEffect] ✅ %s applied to %s (duration: %d turns)" % [effect_copy.effect_name, target.unit_name, effect_copy.duration])

	# Emit event
	EventBus.status_effect_applied.emit(target, effect_copy, caster)

	# Debug
	if OS.is_debug_build():
		print("[ApplyStatusEffect] ", caster.unit_name, " applied ", effect_copy.effect_name, " to ", target.unit_name, " (duration: ", effect_copy.duration, ")")


func get_preview(caster: Unit, target: Unit, game_state: GameState) -> Dictionary:
	var preview = super.get_preview(caster, target, game_state)

	if status_effect:
		preview["status_name"] = status_effect.effect_name
		preview["status_description"] = status_effect.description

		# Calculate effective duration
		var base_duration = duration_override if duration_override > 0 else status_effect.duration

		# Get ability context
		var ability_tags: Array[String] = []
		if caster and caster.has_method("get_current_ability"):
			var current_ability = caster.get_current_ability()
			if current_ability:
				ability_tags = current_ability.tags

		# Get status effect tags
		var status_tags: Array[String] = []
		if "tags" in status_effect:
			status_tags = status_effect.tags

		# Build context
		var context = {
			"owner": caster,
			"caster": caster,
			"target": target,
			"ability_tags": ability_tags,
			"status_effect_tags": status_tags,
			"status_effect": status_effect
		}

		# Query effective duration
		var effective_duration = ModifierSystem.query_value(
			ModifierQuery.Type.STATUS_EFFECT_DURATION,
			float(base_duration),
			context
		)

		preview["duration"] = max(1, int(effective_duration))
		preview["base_duration"] = base_duration  # Show base for comparison
	else:
		preview["status_name"] = "None"

	return preview


func get_effect_type() -> String:
	return "Apply Status"

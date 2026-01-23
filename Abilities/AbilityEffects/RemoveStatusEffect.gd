## Removes one or more status effects from the caster.
## Used for cleansing/dispel abilities like Disengage.
class_name RemoveStatusEffect
extends AbilityEffect

@export var effect_names_to_remove: Array[String] = []  ## List of status effect names to remove (e.g., ["Rooted", "Stun"])
@export var remove_all_debuffs: bool = false  ## If true, removes all debuffs (non-buff effects)


func execute(caster: Unit, target: Unit, game_state: GameState, game_board = null) -> void:
	# This effect targets the caster (self-cleanse)
	var unit_to_cleanse = caster

	if not unit_to_cleanse or not unit_to_cleanse.is_alive():
		return

	# Remove all debuffs if specified
	if remove_all_debuffs:
		var removed_effects: Array[StatusEffect] = []
		for effect in unit_to_cleanse.status_effects.duplicate():
			if not effect.is_buff:
				unit_to_cleanse.remove_status_effect(effect.effect_name)
				removed_effects.append(effect)

		if not removed_effects.is_empty() and OS.is_debug_build():
			print("[RemoveStatusEffect] Removed all debuffs from ", unit_to_cleanse.unit_name, ": ", removed_effects.map(func(e): return e.effect_name))

		# Emit events
		for effect in removed_effects:
			EventBus.status_effect_removed.emit(unit_to_cleanse, effect)

		return

	# Remove specific effects
	for effect_name in effect_names_to_remove:
		var was_removed = unit_to_cleanse.remove_status_effect(effect_name)

		if was_removed:
			if OS.is_debug_build():
				print("[RemoveStatusEffect] Removed ", effect_name, " from ", unit_to_cleanse.unit_name)

			# Find the effect that was removed (for event)
			# Note: We can't get the actual effect since it's already removed,
			# so we just emit with the name
			var dummy_effect = StatusEffect.new()
			dummy_effect.effect_name = effect_name
			EventBus.status_effect_removed.emit(unit_to_cleanse, dummy_effect)


func get_preview(caster: Unit, target: Unit, game_state: GameState) -> Dictionary:
	var preview = super.get_preview(caster, target, game_state)

	if remove_all_debuffs:
		preview["removes"] = "All Debuffs"
	else:
		preview["removes"] = ", ".join(effect_names_to_remove)

	return preview


func get_effect_type() -> String:
	return "Remove Status"

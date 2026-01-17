## Applies a status effect to the target.
## Integrates with the existing StatusEffect system.
class_name ApplyStatusEffect
extends AbilityEffect

@export var status_effect: StatusEffect = null
@export var duration_override: int = -1  ## If > 0, overrides status effect's duration


func execute(caster: Unit, target: Unit, game_state: GameState, game_board = null) -> void:
	if not target or not target.is_alive():
		return

	if not status_effect:
		push_error("[ApplyStatusEffect] No status effect assigned!")
		return

	# Create a copy of the status effect
	var effect_copy = status_effect.duplicate()

	# Override duration if specified
	if duration_override > 0:
		effect_copy.duration = duration_override

	# Apply to target
	target.add_status_effect(effect_copy)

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
		preview["duration"] = duration_override if duration_override > 0 else status_effect.duration
	else:
		preview["status_name"] = "None"

	return preview


func get_effect_type() -> String:
	return "Apply Status"

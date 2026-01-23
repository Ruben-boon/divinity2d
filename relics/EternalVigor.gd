## Eternal Vigor - Increases duration of all buff effects by 1 turn.
## Example relic demonstrating status effect duration modifier.
class_name EternalVigor
extends Relic


func _on_activate() -> void:
	# +1 turn duration to buff effects
	add_flat_modifier(
		ModifierQuery.Type.STATUS_EFFECT_DURATION,
		1.0,
		func(ctx):
			# Only apply to buffs (beneficial effects)
			var status_tags = ctx.get("status_effect_tags", [])
			return "buff" in status_tags
	)

	if OS.is_debug_build():
		print("[EternalVigor] +1 turn duration to buff effects activated")

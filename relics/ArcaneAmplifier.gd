## Arcane Amplifier - Increases AoE radius of all AoE abilities by 1.
## Example relic demonstrating AoE size modifier.
class_name ArcaneAmplifier
extends Relic


func _on_activate() -> void:
	# +1 radius to AoE abilities
	add_flat_modifier(
		ModifierQuery.Type.ABILITY_AOE_SIZE,
		1.0,
		func(ctx):
			# Only apply to AoE tagged abilities
			var ability_tags = ctx.get("ability_tags", [])
			return "aoe" in ability_tags
	)

	if OS.is_debug_build():
		print("[ArcaneAmplifier] +1 radius to AoE abilities activated")

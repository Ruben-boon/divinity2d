## Archer's Focus - Increases range of ranged abilities by 1.
## Example relic demonstrating conditional modifier based on ability tags.
class_name ArchersFocus
extends Relic


func _on_activate() -> void:
	# Add +1 range to ranged abilities
	var range_mod = add_flat_modifier(
		ModifierQuery.Type.ABILITY_RANGE,
		1.0,
		func(ctx):
			var ability_tags = ctx.get("ability_tags", [])
			return "ranged" in ability_tags
	)

	if OS.is_debug_build():
		print("[ArchersFocus] +1 range to ranged abilities activated")

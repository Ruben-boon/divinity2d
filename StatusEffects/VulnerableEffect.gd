## Vulnerable status effect - increases damage taken.
## Units with Vulnerable take 50% more damage from all sources.
class_name VulnerableEffect
extends StatusEffect


## Damage increase percentage (0-100). Default 50% more damage taken.
@export_range(0, 100) var damage_increase_percent: int = 50


func _init(increase: int = 50, turns: int = 2) -> void:
	effect_name = "Vulnerable"
	description = "Taking " + str(increase) + "% more damage"
	duration = turns
	is_buff = false
	damage_increase_percent = increase
	tags = ["debuff", "vulnerable"]

	# Set default broken shield icon
	# You can change this to any icon in UI Elements/Icons/
	icon = load("res://UI Elements/Icons/Icon_05.png")


## Called when the effect is activated.
func _on_activate() -> void:
	# Add modifier to increase damage taken
	var mod = Modifier.new()
	mod.query_type = ModifierQuery.Type.DAMAGE_TAKEN
	mod.modifier_type = Modifier.ModifierType.PERCENT_ADD
	mod.value = float(damage_increase_percent)
	mod.description = "Vulnerable (+" + str(damage_increase_percent) + "% damage taken)"

	ModifierSystem.add_modifier(owner, mod)
	active_modifiers.append(mod)

	if OS.is_debug_build():
		print("[VulnerableEffect] Applied to %s: +%d%% damage taken" % [owner.unit_name, damage_increase_percent])


## Override get_tooltip to show damage increase.
func get_tooltip() -> String:
	var text = effect_name + "\n" + description

	if duration > 0:
		text += "\nDuration: " + str(duration) + " turns"
	elif duration == -1:
		text += "\nPermanent"

	text += "\nTakes " + str(damage_increase_percent) + "% more damage"

	return text

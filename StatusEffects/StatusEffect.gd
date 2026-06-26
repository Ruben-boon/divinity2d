## Base class for status effects (buffs/debuffs).
## Applied to units and processed each turn.
class_name StatusEffect
extends Resource

## Effect name for display.
@export var effect_name: String = "Effect"
## Effect description for tooltips.
@export var description: String = ""
## Effect icon for UI.
@export var icon: Texture
## Remaining duration in turns (-1 = permanent).
@export var duration: int = 3
## Whether this is a buff (true) or debuff (false).
@export var is_buff: bool = true

# ============================================================================
# STAT MODIFIERS
# ============================================================================

## Speed modifier (added to unit's speed).
@export var speed_modifier: int = 0
## Attack modifier (added to unit's attack stat).
@export var attack_modifier: int = 0
## Magic attack modifier (added to unit's magic_attack stat).
@export var magic_attack_modifier: int = 0
## Defense modifier (added to unit's defense stat).
@export var defense_modifier: int = 0
## Movement range modifier (added to unit's move_range).
@export var movement_modifier: int = 0

# ============================================================================
# BEHAVIOR FLAGS
# ============================================================================

## If true, unit cannot act (stunned/frozen).
@export var prevents_action: bool = false
## If true, unit cannot move (rooted).
@export var prevents_movement: bool = false

# ============================================================================
# PER-TURN EFFECTS
# ============================================================================

## Damage dealt each turn start.
@export var damage_per_turn: int = 0
## Healing applied each turn start.
@export var heal_per_turn: int = 0


## Called when effect is first applied to unit.
func on_applied(unit: Unit) -> void:
	print("[StatusEffect] ", effect_name, " applied to ", unit.unit_name)
	EventBus.emit_signal("status_effect_applied", unit, effect_name, duration)


## Called at the start of unit's turn.
func on_turn_start(unit: Unit) -> void:
	print("[StatusEffect] on_turn_start: %s on %s (duration: %d)" % [effect_name, unit.unit_name, duration])

	# Apply damage over time
	if damage_per_turn > 0:
		unit.take_damage(damage_per_turn)
		EventBus.emit_signal("status_effect_triggered", unit, effect_name, -damage_per_turn)
		print("[StatusEffect] ", unit.unit_name, " takes ", damage_per_turn, " damage from ", effect_name)

	# Apply heal over time
	if heal_per_turn > 0:
		unit.heal(heal_per_turn)
		EventBus.emit_signal("status_effect_triggered", unit, effect_name, heal_per_turn)
		print("[StatusEffect] ", unit.unit_name, " heals ", heal_per_turn, " HP from ", effect_name)


## Called at the end of unit's turn.
func on_turn_end(unit: Unit) -> void:
	print("[StatusEffect] on_turn_end: %s on %s (duration before tick: %d)" % [effect_name, unit.unit_name, duration])

	# Decrease duration
	if duration > 0:
		duration -= 1
		print("[StatusEffect]   Duration decreased to: %d" % duration)

	# Check if expired
	if is_expired():
		print("[StatusEffect] ⏱️ %s expired on %s" % [effect_name, unit.unit_name])
		EventBus.emit_signal("status_effect_expired", unit, effect_name)
	else:
		print("[StatusEffect] ✅ %s still active on %s (%d turns remaining)" % [effect_name, unit.unit_name, duration])


## Returns true if effect should be removed.
func is_expired() -> bool:
	return duration == 0


## Returns tooltip text for UI.
func get_tooltip() -> String:
	var text = effect_name + "\n" + description

	if duration > 0:
		text += "\nDuration: " + str(duration) + " turns"
	elif duration == -1:
		text += "\nPermanent"

	return text

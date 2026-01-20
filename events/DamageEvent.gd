## Event fired when damage is dealt to a unit.
## Used for "before" and "after" damage hooks.
class_name DamageEvent
extends GameEvent

## Who/what is dealing the damage
var source: Variant  # Unit, trap, status effect, etc.

## Who is taking the damage
var target: Unit

## Base damage before modifiers
var base_damage: int

## Final damage after modifiers (can be modified by listeners)
var final_damage: int

## Type of damage (physical, fire, ice, etc.)
var damage_type: int  # DamageType enum

## Whether this damage was a critical hit
var is_crit: bool = false

## What ability caused this damage (if any)
var source_ability: Variant  # Ability or null

## Additional context (flanking, high ground, etc.)
var context: Dictionary = {}


func _init(p_source: Variant, p_target: Unit, p_damage: int, p_type: int):
	super._init()
	source = p_source
	target = p_target
	base_damage = p_damage
	final_damage = p_damage  # Start with base, can be modified
	damage_type = p_type


## Modifies the final damage (for "before" event listeners).
func modify_damage(amount: int) -> void:
	final_damage += amount


## Multiplies the final damage (for crit modifiers, etc.).
func multiply_damage(multiplier: float) -> void:
	final_damage = int(final_damage * multiplier)


## Sets damage to zero (healing doesn't negate damage, but effects might).
func negate_damage() -> void:
	final_damage = 0


func get_debug_string() -> String:
	var source_name = str(source) if source else "unknown"
	var target_name = target.unit_name if target else "unknown"
	var crit_str = " (CRIT!)" if is_crit else ""
	return "[DamageEvent] %s → %s: %d→%d damage%s" % [source_name, target_name, base_damage, final_damage, crit_str]

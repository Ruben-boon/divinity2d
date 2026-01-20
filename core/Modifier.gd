## A modifier that changes a value through the modifier pipeline.
## Used by relics, status effects, and abilities to dynamically modify stats/values.
class_name Modifier
extends Resource

enum ModifierType {
	FLAT_ADD,      ## Adds a flat value (+5 damage, +2 range)
	PERCENT_ADD,   ## Adds a percentage of base (+20% damage = base * 1.2)
	FLAT_MULTIPLY, ## Multiplies the current value (*1.5, *2.0)
	OVERRIDE       ## Sets value to specific amount (rare, used for caps/minimums)
}

## What type of value this modifier affects
@export var query_type: ModifierQuery.Type

## How this modifier is applied (add, multiply, etc.)
@export var modifier_type: ModifierType = ModifierType.FLAT_ADD

## The value to apply (5 for +5, 20 for +20%, 1.5 for *1.5)
@export var value: float = 0.0

## Custom priority (higher = applied earlier). Defaults based on type.
@export var priority: int = 0

## Optional tags for filtering (e.g., "fire_damage", "first_attack")
@export var tags: Array[String] = []

## Who/what provides this modifier (for tracking and removal)
var source: Variant  # Unit, Relic, StatusEffect, etc.

## Optional condition - only applies if this returns true
var condition: Callable

## Optional description for debugging/UI
@export var description: String = ""


## Checks if this modifier should apply given the context.
func applies_to_context(context: Dictionary) -> bool:
	if condition:
		return condition.call(context)
	return true


## Returns the default priority based on modifier type.
## Flat additions happen first, then percents, then multipliers, then overrides.
func get_effective_priority() -> int:
	if priority != 0:
		return priority  # Custom priority overrides default

	match modifier_type:
		ModifierType.FLAT_ADD:
			return 100
		ModifierType.PERCENT_ADD:
			return 200
		ModifierType.FLAT_MULTIPLY:
			return 300
		ModifierType.OVERRIDE:
			return 400
		_:
			return 0


## Returns a debug string describing this modifier.
func get_debug_string() -> String:
	var type_str = ""
	match modifier_type:
		ModifierType.FLAT_ADD: type_str = "+%s" % value
		ModifierType.PERCENT_ADD: type_str = "+%s%%" % value
		ModifierType.FLAT_MULTIPLY: type_str = "×%s" % value
		ModifierType.OVERRIDE: type_str = "=%s" % value

	var query_name = ModifierQuery.get_query_name(query_type)
	var source_str = str(source) if source else "unknown"

	return "%s %s (from %s)" % [type_str, query_name, source_str]

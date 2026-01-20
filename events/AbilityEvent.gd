## Event fired when an ability is used.
## Contains all info about the ability execution.
class_name AbilityEvent
extends GameEvent

## Who is using the ability
var caster: Unit

## The ability being used
var ability: Variant  # Ability resource

## Target cell for the ability
var target_cell: Vector2

## All units affected by this ability
var affected_units: Array = []

## Base action point cost
var base_cost: int

## Final cost after modifiers
var final_cost: int

## Base range
var base_range: int

## Final range after modifiers
var final_range: int

## Additional context
var context: Dictionary = {}


func _init(p_caster: Unit, p_ability: Variant, p_target_cell: Vector2):
	super._init()
	caster = p_caster
	ability = p_ability
	target_cell = p_target_cell

	# Initialize costs/ranges from ability
	if ability:
		base_cost = ability.action_point_cost if "action_point_cost" in ability else 0
		final_cost = base_cost
		base_range = ability.range if "range" in ability else 0
		final_range = base_range


## Gets ability tags (for filtering by relics).
func get_tags() -> Array[String]:
	if ability and "tags" in ability:
		return ability.tags
	return []


## Checks if ability has a specific tag.
func has_tag(tag: String) -> bool:
	return tag in get_tags()


## Modifies the final cost.
func modify_cost(amount: int) -> void:
	final_cost += amount
	# Don't allow negative costs
	if final_cost < 0:
		final_cost = 0


## Modifies the final range.
func modify_range(amount: int) -> void:
	final_range += amount
	if final_range < 0:
		final_range = 0


func get_debug_string() -> String:
	var caster_name = caster.unit_name if caster else "unknown"
	var ability_name = ability.ability_name if ability and "ability_name" in ability else "unknown"
	var tags_str = ", ".join(get_tags())
	return "[AbilityEvent] %s uses %s [%s] (cost: %d→%d, range: %d→%d)" % [
		caster_name, ability_name, tags_str, base_cost, final_cost, base_range, final_range
	]

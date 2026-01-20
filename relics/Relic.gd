## Base class for all relics.
## Relics are equippable items that modify unit behavior through modifiers and event listeners.
class_name Relic
extends Resource

## Display name of the relic
@export var relic_name: String = "Unnamed Relic"

## Description of what this relic does
@export_multiline var description: String = ""

## Icon for UI display
@export var icon: Texture2D

## Rarity tier
@export var rarity: Rarity = Rarity.COMMON

## Tags for filtering/categorization
@export var tags: Array[String] = []

enum Rarity {
	COMMON,
	UNCOMMON,
	RARE,
	EPIC,
	LEGENDARY
}

## The unit that owns this relic (set when equipped)
var owner: Variant  # Unit

## Active modifiers added by this relic
var active_modifiers: Array[Modifier] = []

## Event connections for cleanup
var event_connections: Array[Dictionary] = []

## Whether this relic is currently active
var is_active: bool = false


## Called when relic is equipped to a unit.
func activate(p_owner: Variant) -> void:
	if is_active:
		push_warning("Relic already active: %s" % relic_name)
		return

	owner = p_owner
	is_active = true
	_on_activate()

	if OS.is_debug_build():
		print("[Relic] Activated: %s on %s" % [relic_name, owner])


## Called when relic is unequipped from a unit.
func deactivate() -> void:
	if not is_active:
		return

	_on_deactivate()

	# Clean up all modifiers
	for mod in active_modifiers:
		ModifierSystem.remove_modifier(owner, mod)
	active_modifiers.clear()

	# Clean up all event listeners
	for conn in event_connections:
		if conn.signal.is_connected(conn.callable):
			conn.signal.disconnect(conn.callable)
	event_connections.clear()

	if OS.is_debug_build():
		print("[Relic] Deactivated: %s from %s" % [relic_name, owner])

	is_active = false
	owner = null


## Override this in subclasses to add relic behavior.
## Called when relic is equipped.
func _on_activate() -> void:
	pass


## Override this in subclasses for cleanup logic.
## Called when relic is unequipped.
func _on_deactivate() -> void:
	pass


## Helper: Adds a modifier to the owner.
func add_modifier(modifier: Modifier) -> void:
	if not owner:
		push_error("Cannot add modifier: no owner")
		return

	modifier.source = self
	ModifierSystem.add_modifier(owner, modifier)
	active_modifiers.append(modifier)

	if OS.is_debug_build():
		print("[Relic] %s added modifier: %s" % [relic_name, modifier.get_debug_string()])


## Helper: Creates and adds a simple flat modifier.
func add_flat_modifier(query: ModifierQuery.Type, value: float, condition: Callable = Callable()) -> Modifier:
	var mod = Modifier.new()
	mod.query_type = query
	mod.modifier_type = Modifier.ModifierType.FLAT_ADD
	mod.value = value
	if condition:
		mod.condition = condition
	add_modifier(mod)
	return mod


## Helper: Creates and adds a percent modifier.
func add_percent_modifier(query: ModifierQuery.Type, value: float, condition: Callable = Callable()) -> Modifier:
	var mod = Modifier.new()
	mod.query_type = query
	mod.modifier_type = Modifier.ModifierType.PERCENT_ADD
	mod.value = value
	if condition:
		mod.condition = condition
	add_modifier(mod)
	return mod


## Helper: Creates and adds a multiply modifier.
func add_multiply_modifier(query: ModifierQuery.Type, value: float, condition: Callable = Callable()) -> Modifier:
	var mod = Modifier.new()
	mod.query_type = query
	mod.modifier_type = Modifier.ModifierType.FLAT_MULTIPLY
	mod.value = value
	if condition:
		mod.condition = condition
	add_modifier(mod)
	return mod


## Helper: Connects to an EventBus signal with automatic cleanup tracking.
func connect_event(event_signal: Signal, callable: Callable, priority: int = 0) -> void:
	if not event_signal.is_valid():
		push_error("Invalid signal for relic: %s" % relic_name)
		return

	event_signal.connect(callable, priority)
	event_connections.append({
		"signal": event_signal,
		"callable": callable
	})

	if OS.is_debug_build():
		print("[Relic] %s connected to event" % relic_name)


## Returns a display string for UI.
func get_display_text() -> String:
	return "%s\n%s" % [relic_name, description]


## Returns rarity as a color for UI.
func get_rarity_color() -> Color:
	match rarity:
		Rarity.COMMON: return Color(0.8, 0.8, 0.8)  # Gray
		Rarity.UNCOMMON: return Color(0.3, 1.0, 0.3)  # Green
		Rarity.RARE: return Color(0.3, 0.5, 1.0)  # Blue
		Rarity.EPIC: return Color(0.7, 0.3, 1.0)  # Purple
		Rarity.LEGENDARY: return Color(1.0, 0.6, 0.0)  # Orange
		_: return Color.WHITE


## Checks if this relic has a specific tag.
func has_tag(tag: String) -> bool:
	return tag in tags

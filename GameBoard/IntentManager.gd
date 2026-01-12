## Manages all enemy intents in the game.
## Tracks active intents, handles execution, and updates visualizations.
class_name IntentManager
extends Node

## Dictionary of active intents: Unit -> Intent
var active_intents: Dictionary = {}


func _ready() -> void:
	# Listen to EventBus for events that affect intents
	EventBus.unit_moved.connect(_on_unit_moved)
	EventBus.unit_died.connect(_on_unit_died)
	EventBus.turn_started.connect(_on_turn_started)


## Registers a new intent for a unit.
## Automatically cancels any existing intent for that unit.
func register_intent(caster: Unit, intent: Intent) -> void:
	if not caster or not intent:
		push_warning("IntentManager: Cannot register null caster or intent")
		return

	# Cancel existing intent if present
	if has_intent(caster):
		cancel_intent(caster)

	# Store new intent
	active_intents[caster] = intent

	# Show visualization
	intent.visualize()

	# Emit event
	EventBus.intent_created.emit(caster, intent)

	if OS.is_debug_build():
		print("[IntentManager] Registered intent for ", caster.unit_name, " targeting ", intent.target_cell)


## Checks if a unit has an active intent.
func has_intent(caster: Unit) -> bool:
	return caster in active_intents


## Gets the intent for a unit (or null if none exists).
func get_intent(caster: Unit) -> Intent:
	return active_intents.get(caster, null)


## Executes and removes the intent for a unit.
## Called at the start of the enemy's turn.
func execute_intent(caster: Unit, game_state: GameState) -> void:
	if not has_intent(caster):
		return

	var intent: Intent = active_intents[caster]

	# Check if still valid
	if not intent.is_valid():
		if OS.is_debug_build():
			print("[IntentManager] Intent invalid for ", caster.unit_name, " - cancelling")
		cancel_intent(caster)
		return

	# Execute the intent
	if OS.is_debug_build():
		print("[IntentManager] Executing intent for ", caster.unit_name)

	intent.execute(game_state)

	# Remove the intent (will be replaced with new one after movement)
	cancel_intent(caster)


## Cancels and removes the intent for a unit.
func cancel_intent(caster: Unit) -> void:
	if not has_intent(caster):
		return

	var intent: Intent = active_intents[caster]

	# Hide visualization
	intent.hide()

	# Remove from dictionary
	active_intents.erase(caster)

	# Emit event
	EventBus.intent_cancelled.emit(caster, intent)

	if OS.is_debug_build():
		print("[IntentManager] Cancelled intent for ", caster.unit_name)


## Removes all intents (useful for game reset or level transitions).
func clear_all_intents() -> void:
	for caster in active_intents.keys():
		cancel_intent(caster)


## Updates all projectile intent paths.
## Called when any unit moves to recalculate blocking.
func update_all_intents() -> void:
	EventBus.intents_need_update.emit()

	# Note: Individual intents will handle their own updates via on_unit_moved()
	# This is a global notification that something changed


## Returns all active intents as an array.
func get_all_intents() -> Array[Intent]:
	var result: Array[Intent] = []
	result.assign(active_intents.values())
	return result


## Returns all intents targeting a specific cell.
func get_intents_targeting_cell(cell: Vector2) -> Array[Intent]:
	var result: Array[Intent] = []
	for intent in active_intents.values():
		if intent.target_cell == cell:
			result.append(intent)
	return result


# ============================================================================
# EVENT HANDLERS
# ============================================================================

## Called when a unit moves - notify all intents to recalculate.
func _on_unit_moved(unit: Unit, from_cell: Vector2, to_cell: Vector2) -> void:
	# Notify all intents that a unit moved
	for intent in active_intents.values():
		intent.on_unit_moved(unit, from_cell, to_cell)

	update_all_intents()


## Called when a unit dies - cancel their intent and update all others.
func _on_unit_died(unit: Unit, killer) -> void:
	# Cancel intent if this unit had one
	if has_intent(unit):
		cancel_intent(unit)

	# Update all other intents (they might have been targeting this unit)
	update_all_intents()


## Called when a turn starts - used for debugging/logging.
func _on_turn_started(unit: Unit) -> void:
	if has_intent(unit) and OS.is_debug_build():
		print("[IntentManager] Unit ", unit.unit_name, " has an active intent")

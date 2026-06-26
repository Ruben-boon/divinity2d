## Manages turn order using a speed-based initiative queue.
## Units act in order of their speed stat (high to low), with mixed player/enemy turns.
class_name TurnManager
extends Node

## Emitted when a new turn starts.
signal turn_started(unit: Unit)
## Emitted when a turn ends.
signal turn_ended(unit: Unit)
## Emitted when a full round completes (all units have acted).
signal round_completed(round_num: int)
## Emitted when the initiative order changes (for UI updates).
signal initiative_order_changed(queue: Array)

## The initiative queue, sorted by speed (descending).
var initiative_queue: Array[Unit] = []
## Current position in the queue.
var current_unit_index: int = 0
## Current round number (starts at 1).
var round_number: int = 1


## Initializes the turn manager with all units.
## Sorts units by speed and starts the first turn.
func initialize(units: Array) -> void:
	initiative_queue.clear()
	current_unit_index = 0
	round_number = 1

	# Add all units to queue (skip passive structures like the tower that never take a turn)
	for unit in units:
		if unit is Unit and unit.acts_in_turn_order():
			initiative_queue.append(unit)

	# Sort by initiative value (speed), descending
	_sort_initiative_queue()

	# Notify UI
	emit_signal("initiative_order_changed", initiative_queue)
	EventBus.emit_signal("initiative_order_changed", initiative_queue)

	# Emit combat_started event for relics that trigger at combat start
	EventBus.combat_started.emit()


## Returns the currently active unit.
func get_current_unit() -> Unit:
	if initiative_queue.is_empty():
		return null
	return initiative_queue[current_unit_index]


## Starts the first turn without ending it (called at game start).
func start_first_turn() -> void:
	var first_unit = get_current_unit()
	if not first_unit:
		return

	# Process status effects at turn start
	first_unit.process_status_effects_start_turn()

	# Tick ability cooldowns for all units (both player and enemy)
	first_unit.tick_ability_cooldowns()

	# Restore action points (PlayerUnit only)
	if first_unit is PlayerUnit:
		first_unit.restore_action_points()

	# Check if unit can act (not stunned)
	if not first_unit.can_act():
		advance_turn()  # Skip to next unit
		return

	emit_signal("turn_started", first_unit)
	EventBus.emit_signal("turn_started", first_unit)


## Advances to the next unit's turn.
## Wraps around to the start and increments round when queue completes.
func advance_turn() -> void:
	var previous_unit = get_current_unit()

	if previous_unit:
		# Process status effects at turn end
		previous_unit.process_status_effects_end_turn()

		emit_signal("turn_ended", previous_unit)
		EventBus.emit_signal("turn_ended", previous_unit)

	# Move to next unit
	current_unit_index += 1

	# Check if we've completed a full round
	if current_unit_index >= initiative_queue.size():
		current_unit_index = 0
		round_number += 1

		emit_signal("round_completed", round_number)
		EventBus.emit_signal("round_completed", round_number)

	# Start new turn
	var next_unit = get_current_unit()

	if next_unit:
		# Check if unit is alive (should never happen as dead units are removed, but safety check)
		if not next_unit.is_alive():
			advance_turn()  # Skip to next unit
			return

		# Process status effects at turn start
		next_unit.process_status_effects_start_turn()

		# Tick ability cooldowns for all units (both player and enemy)
		next_unit.tick_ability_cooldowns()

		# Restore action points (PlayerUnit only)
		if next_unit is PlayerUnit:
			next_unit.restore_action_points()

		# Check if unit can act (not stunned)
		if not next_unit.can_act():
			advance_turn()  # Skip to next unit
			return

		emit_signal("turn_started", next_unit)
		EventBus.emit_signal("turn_started", next_unit)


## Recalculates initiative order (call when speed changes).
func recalculate_initiative() -> void:
	_sort_initiative_queue()
	emit_signal("initiative_order_changed", initiative_queue)


## Removes a unit from the queue (e.g., unit defeated).
func remove_unit(unit: Unit) -> void:
	var index = initiative_queue.find(unit)
	if index != -1:
		initiative_queue.remove_at(index)

		# Adjust current index if needed
		if index < current_unit_index:
			current_unit_index -= 1
		elif index == current_unit_index:
			# Current unit was removed, advance to next
			current_unit_index = max(0, current_unit_index - 1)
			advance_turn()

		emit_signal("initiative_order_changed", initiative_queue)


## Inserts a unit into the queue (e.g., summoned unit).
func insert_unit(unit: Unit) -> void:
	initiative_queue.append(unit)
	_sort_initiative_queue()
	emit_signal("initiative_order_changed", initiative_queue)


## Sorts the initiative queue by speed (descending), with player units first on ties.
func _sort_initiative_queue() -> void:
	initiative_queue.sort_custom(_compare_initiative)


## Custom comparison for sorting initiative.
## Higher speed = acts first. On tie, player units go first.
func _compare_initiative(a: Unit, b: Unit) -> bool:
	var a_init = a.get_initiative_value()
	var b_init = b.get_initiative_value()

	# Sort by speed descending
	if a_init != b_init:
		return a_init > b_init

	# Tie-breaker: player units go first
	if a.team == Unit.Team.PLAYER and b.team == Unit.Team.ENEMY:
		return true
	if a.team == Unit.Team.ENEMY and b.team == Unit.Team.PLAYER:
		return false

	# If both same team, maintain current order (stable sort)
	return false

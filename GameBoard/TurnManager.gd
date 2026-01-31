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

	# Add all units to queue
	for unit in units:
		if unit is Unit:
			initiative_queue.append(unit)

	# Sort by initiative value (speed), descending
	_sort_initiative_queue()

	print("=== Turn Order Initialized ===")
	print("Round ", round_number)
	_print_initiative_order()

	# Notify UI
	emit_signal("initiative_order_changed", initiative_queue)
	EventBus.emit_signal("initiative_order_changed", initiative_queue)

	# Emit combat_started event for relics that trigger at combat start
	EventBus.combat_started.emit()
	if OS.is_debug_build():
		print("[TurnManager] Combat started - triggered relic effects")


## Returns the currently active unit.
func get_current_unit() -> Unit:
	if initiative_queue.is_empty():
		return null
	return initiative_queue[current_unit_index]


## Advances to the next unit's turn.
## Wraps around to the start and increments round when queue completes.
func advance_turn() -> void:
	print("[TurnManager.advance_turn] CALLED - current_index=", current_unit_index, "/", initiative_queue.size())
	var previous_unit = get_current_unit()

	if previous_unit:
		# Discard hand at turn end (PlayerUnit with card deck)
		if previous_unit is PlayerUnit and previous_unit.card_deck:
			previous_unit.card_deck.discard_hand()

		# Process status effects at turn end
		previous_unit.process_status_effects_end_turn()

		emit_signal("turn_ended", previous_unit)
		EventBus.emit_signal("turn_ended", previous_unit)
		print("[TurnManager] Turn ended: ", previous_unit.unit_name)

	# Move to next unit
	current_unit_index += 1

	# Check if we've completed a full round
	if current_unit_index >= initiative_queue.size():
		current_unit_index = 0
		round_number += 1
		emit_signal("round_completed", round_number)
		EventBus.emit_signal("round_completed", round_number)
		print("\n=== Round ", round_number, " ===")
		_print_initiative_order()

	# Start new turn
	var next_unit = get_current_unit()
	print("[TurnManager.advance_turn] Next unit: ", next_unit.unit_name if next_unit else "NULL", " at index ", current_unit_index)

	if next_unit:
		# Check if unit is alive (should never happen as dead units are removed, but safety check)
		if not next_unit.is_alive():
			print("[TurnManager] ", next_unit.unit_name, " is dead! Skipping turn...")
			advance_turn()  # Skip to next unit
			return

		# Process status effects at turn start
		next_unit.process_status_effects_start_turn()

		# Restore action points (PlayerUnit only)
		if next_unit is PlayerUnit:
			next_unit.restore_action_points()
			next_unit.tick_ability_cooldowns()

			# Draw cards at turn start (card deck system)
			if next_unit.card_deck:
				var cards_to_draw = next_unit.hand_size
				next_unit.card_deck.draw_cards(cards_to_draw)

		# Check if unit can act (not stunned)
		if not next_unit.can_act():
			print("[TurnManager] ", next_unit.unit_name, " is stunned! Skipping turn...")
			advance_turn()  # Skip to next unit
			return

		var team_name = "PLAYER" if next_unit.team == Unit.Team.PLAYER else "ENEMY"

		# Print with AP info for player units only
		if next_unit is PlayerUnit:
			print("[TurnManager] Turn started: ", next_unit.unit_name, " (", team_name, ") - Speed: ", next_unit.speed, " - AP: ", next_unit.current_action_points, "/", next_unit.max_action_points)
		else:
			print("[TurnManager] Turn started: ", next_unit.unit_name, " (", team_name, ") - Speed: ", next_unit.speed)

		print("[TurnManager.advance_turn] Emitting turn_started signal for ", next_unit.unit_name)
		emit_signal("turn_started", next_unit)
		EventBus.emit_signal("turn_started", next_unit)


## Recalculates initiative order (call when speed changes).
func recalculate_initiative() -> void:
	_sort_initiative_queue()
	emit_signal("initiative_order_changed", initiative_queue)
	print("[TurnManager] Initiative order recalculated")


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
		print("[TurnManager] Unit removed from queue: ", unit.unit_name)


## Inserts a unit into the queue (e.g., summoned unit).
func insert_unit(unit: Unit) -> void:
	initiative_queue.append(unit)
	_sort_initiative_queue()
	emit_signal("initiative_order_changed", initiative_queue)
	print("[TurnManager] Unit added to queue: ", unit.unit_name)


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


## Prints the current initiative order to console.
func _print_initiative_order() -> void:
	print("Initiative Order:")
	for i in range(initiative_queue.size()):
		var unit = initiative_queue[i]
		var team_name = "PLAYER" if unit.team == Unit.Team.PLAYER else "ENEMY"
		var marker = " <-- Current" if i == current_unit_index else ""
		print("  ", i + 1, ". ", unit.unit_name, " (", team_name, ") - Speed: ", unit.speed, marker)

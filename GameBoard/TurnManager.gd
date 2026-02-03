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

## Shared card decks for each team (team-based card system)
var team_card_decks: Dictionary = {}  # Unit.Team -> TeamCardDeck


## Initializes the turn manager with all units.
## Sorts units by speed and starts the first turn.
func initialize(units: Array) -> void:
	initiative_queue.clear()
	current_unit_index = 0
	round_number = 1
	team_card_decks.clear()

	# Add all units to queue
	for unit in units:
		if unit is Unit:
			initiative_queue.append(unit)

	# Sort by initiative value (speed), descending
	_sort_initiative_queue()

	# Initialize shared team card decks
	_initialize_team_card_decks()

	# Draw initial hands for all teams at combat start
	_draw_team_hands()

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


## Starts the first turn without ending it (called at game start).
func start_first_turn() -> void:
	var first_unit = get_current_unit()
	if not first_unit:
		return

	if OS.is_debug_build():
		print("[TurnManager.start_first_turn] Starting first turn for ", first_unit.unit_name)

	# Process status effects at turn start
	first_unit.process_status_effects_start_turn()

	# Tick ability cooldowns for all units (both player and enemy)
	first_unit.tick_ability_cooldowns()

	# Restore action points (PlayerUnit only)
	if first_unit is PlayerUnit:
		first_unit.restore_action_points()

	# Check if unit can act (not stunned)
	if not first_unit.can_act():
		print("[TurnManager] ", first_unit.unit_name, " is stunned! Skipping turn...")
		advance_turn()  # Skip to next unit
		return

	var team_name = "PLAYER" if first_unit.team == Unit.Team.PLAYER else "ENEMY"

	# Print with AP info for player units only
	if first_unit is PlayerUnit:
		print("[TurnManager] Turn started: ", first_unit.unit_name, " (", team_name, ") - Speed: ", first_unit.speed, " - AP: ", first_unit.current_action_points, "/", first_unit.max_action_points)
	else:
		print("[TurnManager] Turn started: ", first_unit.unit_name, " (", team_name, ") - Speed: ", first_unit.speed)

	emit_signal("turn_started", first_unit)
	EventBus.emit_signal("turn_started", first_unit)


## Advances to the next unit's turn.
## Wraps around to the start and increments round when queue completes.
func advance_turn() -> void:
	print("[TurnManager.advance_turn] CALLED - current_index=", current_unit_index, "/", initiative_queue.size())
	var previous_unit = get_current_unit()

	if previous_unit:
		# NOTE: Card discarding now happens at END OF ROUND, not end of turn
		# (removed per-unit card_deck.discard_hand() call)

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

		# Discard all team hands at end of round, then draw new hands
		_discard_all_team_hands()
		_draw_team_hands()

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

		# Tick ability cooldowns for all units (both player and enemy)
		next_unit.tick_ability_cooldowns()

		# Restore action points (PlayerUnit only)
		if next_unit is PlayerUnit:
			next_unit.restore_action_points()

			# NOTE: Cards are now drawn at round start (in round_completed block above)
			# Not per-unit anymore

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


## Initializes shared team card decks from player units
func _initialize_team_card_decks() -> void:
	# Group units by team
	var player_units: Array[PlayerUnit] = []
	var enemy_units: Array[PlayerUnit] = []  # Future: enemy card decks

	for unit in initiative_queue:
		if unit is PlayerUnit:
			if unit.team == Unit.Team.PLAYER:
				player_units.append(unit)
			else:
				enemy_units.append(unit)

	# Create shared deck for player team
	if not player_units.is_empty():
		var player_deck = TeamCardDeck.new()
		player_deck.initialize(player_units, Unit.Team.PLAYER)
		team_card_decks[Unit.Team.PLAYER] = player_deck

		# Link the shared deck to all player units
		for unit in player_units:
			unit.team_card_deck = player_deck

		if OS.is_debug_build():
			print("[TurnManager] Created shared card deck for PLAYER team with %d units" % player_units.size())

	# Future: Create shared deck for enemy team if needed
	# if not enemy_units.is_empty():
	#     var enemy_deck = TeamCardDeck.new()
	#     enemy_deck.initialize(enemy_units, Unit.Team.ENEMY)
	#     team_card_decks[Unit.Team.ENEMY] = enemy_deck


## Draws cards for all teams at the start of a round
func _draw_team_hands() -> void:
	if OS.is_debug_build():
		print("[TurnManager._draw_team_hands] Drawing cards for %d teams" % team_card_decks.size())

	for team in team_card_decks:
		var deck: TeamCardDeck = team_card_decks[team]
		if OS.is_debug_build():
			print("[TurnManager._draw_team_hands] Drawing %d cards for team %s" % [deck.hand_size, "PLAYER" if team == Unit.Team.PLAYER else "ENEMY"])
		deck.draw_cards(deck.hand_size)


## Discards all cards for all teams at the end of a round
func _discard_all_team_hands() -> void:
	for team in team_card_decks:
		var deck: TeamCardDeck = team_card_decks[team]
		deck.discard_hand()

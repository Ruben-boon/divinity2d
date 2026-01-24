## Manages all enemy intents in the game.
## Tracks active intents, handles execution, and updates visualizations.
class_name IntentManager
extends Node

## Dictionary of active intents: Unit -> Intent
var active_intents: Dictionary = {}

## Units that executed opportunity attacks this round (prevents double-attacking)
var units_that_opportunity_attacked: Array[Unit] = []


func _ready() -> void:
	# Listen to EventBus for events that affect intents
	EventBus.unit_moved.connect(_on_unit_moved)
	EventBus.unit_died.connect(_on_unit_died)
	EventBus.turn_started.connect(_on_turn_started)
	EventBus.round_completed.connect(_on_round_completed)
	EventBus.status_effect_applied.connect(_on_status_effect_applied)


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
## Async: Waits for attack animation to complete.
func execute_intent(caster: Unit, game_state: GameState):
	if not has_intent(caster):
		return

	var intent: Intent = active_intents[caster]

	# Check if already executed (e.g., via opportunity attack)
	if intent.has_been_executed:
		if OS.is_debug_build():
			print("[IntentManager] Intent already executed for ", caster.unit_name, " (opportunity attack) - skipping")
		cancel_intent(caster)
		return

	# Check if still valid
	if not intent.is_valid():
		if OS.is_debug_build():
			print("[IntentManager] Intent invalid for ", caster.unit_name, " - cancelling")
		cancel_intent(caster)
		return

	# Execute the intent (await animation)
	if OS.is_debug_build():
		print("[IntentManager] Executing intent for ", caster.unit_name)

	await intent.execute(game_state)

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
## Also checks for opportunity attacks if movement is voluntary.
## Async: Waits for opportunity attack animations.
func _on_unit_moved(unit: Unit, from_cell: Vector2, to_cell: Vector2, movement_type: int, path: PackedVector2Array):
	# Check for opportunity attacks BEFORE updating intents
	if movement_type == MovementType.Type.VOLUNTARY:
		await _check_opportunity_attacks(unit, from_cell, to_cell, path)

	# Build current game state for projectile recalculation
	var game_state = _build_game_state()

	# Notify all intents that a unit moved (for projectile recalculation)
	for intent in active_intents.values():
		# Update cached game state for projectile intents
		if intent is RangedProjectileIntent:
			intent.cached_game_state = game_state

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


## Clears intent when a unit becomes unable to act (stunned, frozen, etc.).
func _on_status_effect_applied(unit: Unit, effect_name: String, duration: int) -> void:
	# Check if the unit can still act after the status effect
	if not unit.can_act() and has_intent(unit):
		cancel_intent(unit)
		if OS.is_debug_build():
			print("[IntentManager] ", unit.unit_name, " got ", effect_name, " - intent cleared")


## Resets opportunity attack tracking at the start of each round.
func _on_round_completed(round_number: int) -> void:
	units_that_opportunity_attacked.clear()
	print("[IntentManager] Round ", round_number, " completed - cleared opportunity attack tracking")


# ============================================================================
# OPPORTUNITY ATTACKS
# ============================================================================

## Checks if any melee intents should trigger opportunity attacks.
## Called when a player unit voluntarily moves.
## Async: Waits for each attack animation to complete.
func _check_opportunity_attacks(moving_unit: Unit, from_cell: Vector2, to_cell: Vector2, path: PackedVector2Array):
	# Only player units trigger opportunity attacks
	if moving_unit.team != Unit.Team.PLAYER:
		return

	# Stealthed units do not trigger opportunity attacks (they're hidden!)
	if moving_unit.is_stealthed():
		if OS.is_debug_build():
			print("[OpportunityAttack] ", moving_unit.unit_name, " is stealthed - no opportunity attacks triggered")
		return

	# Find all intents that should trigger opportunity attacks
	var triggered_intents: Array[Intent] = []
	var trigger_cells: Dictionary = {}  # Maps intent -> cell where it triggered

	for caster in active_intents.keys():
		var intent: Intent = active_intents[caster]

		# Check intent type and trigger conditions
		var should_trigger = false

		# MELEE INTENTS: Trigger when player moves OUT of target cell
		if intent is MeleeIntent:
			# Check if this intent targets the cell being left
			if intent.target_cell == from_cell:
				should_trigger = true
				trigger_cells[intent] = from_cell

		# MELEE ABILITY INTENTS: Trigger when player moves OUT of any affected cell
		elif intent is AbilityIntent and intent.is_melee_ability():
			# Get all cells this ability will affect
			var game_state = _build_game_state()
			var affected_cells = intent.ability.targeting_pattern.get_affected_cells(
				intent.target_cell, caster.cell, game_state
			)

			# Check if ANY of the affected cells match the cell being left
			if affected_cells.has(from_cell):
				should_trigger = true
				trigger_cells[intent] = from_cell

		# RANGED PROJECTILE INTENTS: Trigger when player walks THROUGH the projectile path
		# Check each cell in the movement path for intersection
		elif intent is RangedProjectileIntent:
			# Check each cell in the movement path (skip starting cell)
			for i in range(1, path.size()):
				var path_cell = path[i]

				# Check if this cell is in the projectile path
				if intent.projectile_path.has(path_cell):
					# Build a temporary game state with the player at THIS position
					var temp_game_state = _build_game_state_with_moved_unit(moving_unit, from_cell, path_cell)

					# Recalculate projectile path with the player at this position
					var temp_path = intent.calculate_projectile_path(temp_game_state)

					# Check who would be hit
					var first_blocking_cell: Vector2 = Vector2.ZERO
					for proj_cell in temp_path:
						var unit_at_path = temp_game_state.get_unit_at(proj_cell)
						if unit_at_path:
							first_blocking_cell = proj_cell
							break

					# Trigger if the moving player would be the first unit hit
					if first_blocking_cell == path_cell:
						should_trigger = true
						trigger_cells[intent] = path_cell
						if OS.is_debug_build():
							print("[OpportunityAttack] ", moving_unit.unit_name, " walked THROUGH ", caster.unit_name, "'s projectile path at ", path_cell, " (would be first hit)")
						break  # Only trigger once per movement
					else:
						if OS.is_debug_build():
							if first_blocking_cell != Vector2.ZERO:
								print("[OpportunityAttack] ", moving_unit.unit_name, " passed through path at ", path_cell, " but ", temp_game_state.get_unit_at(first_blocking_cell).unit_name, " at ", first_blocking_cell, " would be hit first")
							else:
								print("[OpportunityAttack] ", moving_unit.unit_name, " passed through path at ", path_cell, " but no one would be hit")

		# Check if intent should trigger
		if not should_trigger:
			continue

		# Check if intent is still valid and not already executed
		if not intent.is_valid() or intent.has_been_executed:
			continue

		# This intent should trigger!
		triggered_intents.append(intent)

	# Execute all triggered opportunity attacks
	if not triggered_intents.is_empty():
		print("[OpportunityAttack] ", moving_unit.unit_name, " triggers ", triggered_intents.size(), " opportunity attacks!")

		for intent in triggered_intents:
			print("[OpportunityAttack] ", intent.caster.unit_name, " strikes!")

			# Build game state differently based on intent type
			var game_state: GameState
			var trigger_cell = trigger_cells[intent]

			# For melee attacks: player is at from_cell (leaving the threatened square)
			# For ranged projectiles: player is at the intersection cell
			if intent is RangedProjectileIntent:
				# Build game state with player at trigger position (same as check phase)
				game_state = _build_game_state_with_moved_unit(moving_unit, from_cell, trigger_cell)

				# Force recalculation of projectile path with player in new position
				intent.projectile_path = intent.calculate_projectile_path(game_state)
				intent.cached_game_state = game_state

				if OS.is_debug_build():
					print("[OpportunityAttack] Recalculated projectile path - new hit cell: ", intent.actual_hit_cell)
			else:
				# Melee attacks: use standard game state
				game_state = _build_game_state()

			# Execute the intent (deals damage, wait for animation)
			await intent.execute(game_state)

			# Mark unit as having attacked this round
			if not units_that_opportunity_attacked.has(intent.caster):
				units_that_opportunity_attacked.append(intent.caster)

			# Hide the intent immediately
			intent.hide()

			# Remove from active intents
			active_intents.erase(intent.caster)

			# Emit cancelled event (since we removed it early)
			EventBus.intent_cancelled.emit(intent.caster, intent)

		# Check if player died from opportunity attacks
		if not moving_unit.is_alive():
			print("[OpportunityAttack] ", moving_unit.unit_name, " died from opportunity attacks!")


## Helper to build a GameState snapshot.
func _build_game_state() -> GameState:
	# Get GameBoard reference
	var game_board = get_parent() as GameBoard
	if not game_board:
		push_error("IntentManager: Cannot find GameBoard parent")
		return null

	# Get all units from GameBoard
	var all_units = game_board.get_all_units()
	var grid = game_board.grid
	var round_num = game_board.turn_manager.round_number if game_board.turn_manager else 1

	return GameState.new(all_units, grid, round_num)


## Helper to build a GameState snapshot with a unit temporarily moved.
## Used to predict opportunity attacks before movement completes.
func _build_game_state_with_moved_unit(unit: Unit, from_cell: Vector2, to_cell: Vector2) -> GameState:
	# Get GameBoard reference
	var game_board = get_parent() as GameBoard
	if not game_board:
		push_error("IntentManager: Cannot find GameBoard parent")
		return null

	# Get all units from GameBoard
	var all_units = game_board.get_all_units()
	var grid = game_board.grid
	var round_num = game_board.turn_manager.round_number if game_board.turn_manager else 1

	# Create game state - it will use unit.cell for spatial indexing
	# Temporarily modify the unit's cell to simulate the move
	var original_cell = unit.cell
	unit.cell = to_cell

	var temp_state = GameState.new(all_units, grid, round_num)

	# Restore original cell (movement hasn't actually completed yet)
	unit.cell = original_cell

	return temp_state


# ============================================================================
# DANGER PREVIEW (For UI)
# ============================================================================

## Calculates opportunity attack damage for a given path WITHOUT executing attacks.
## Returns Dictionary of Vector2 -> int (tile -> total damage that will be taken on that tile).
## Used by the UI to show danger indicators on the movement overlay.
func calculate_opportunity_damage(moving_unit: Unit, from_cell: Vector2, to_cell: Vector2, path: PackedVector2Array) -> Dictionary:
	var danger_tiles: Dictionary = {}  # Vector2 -> int (total damage)

	# Only player units trigger opportunity attacks
	if moving_unit.team != Unit.Team.PLAYER:
		return danger_tiles

	# Stealthed units do not trigger opportunity attacks
	if moving_unit.is_stealthed():
		return danger_tiles

	# Check each active intent for potential triggers
	for caster in active_intents.keys():
		var intent: Intent = active_intents[caster]

		# Skip invalid or already executed intents
		if not intent.is_valid() or intent.has_been_executed:
			continue

		var trigger_cell: Vector2 = Vector2.ZERO
		var should_trigger = false

		# MELEE INTENTS: Trigger when player moves OUT of target cell
		if intent is MeleeIntent:
			if intent.target_cell == from_cell:
				should_trigger = true
				trigger_cell = from_cell

		# MELEE ABILITY INTENTS: Trigger when player moves OUT of any affected cell
		elif intent is AbilityIntent and intent.is_melee_ability():
			var game_state = _build_game_state()
			var affected_cells = intent.ability.targeting_pattern.get_affected_cells(
				intent.target_cell, caster.cell, game_state
			)

			if affected_cells.has(from_cell):
				should_trigger = true
				trigger_cell = from_cell

		# RANGED PROJECTILE INTENTS: Trigger when player walks THROUGH the projectile path
		elif intent is RangedProjectileIntent:
			# Check each cell in the movement path (skip starting cell)
			for i in range(1, path.size()):
				var path_cell = path[i]

				# Check if this cell is in the projectile path
				if intent.projectile_path.has(path_cell):
					# Build a temporary game state with the player at THIS position
					var temp_game_state = _build_game_state_with_moved_unit(moving_unit, from_cell, path_cell)

					# Recalculate projectile path with the player at this position
					var temp_path = intent.calculate_projectile_path(temp_game_state)

					# Check who would be hit
					var first_blocking_cell: Vector2 = Vector2.ZERO
					for proj_cell in temp_path:
						var unit_at_path = temp_game_state.get_unit_at(proj_cell)
						if unit_at_path:
							first_blocking_cell = proj_cell
							break

					# Trigger if the moving player would be the first unit hit
					if first_blocking_cell == path_cell:
						should_trigger = true
						trigger_cell = path_cell
						break  # Only trigger once per movement

		# If this intent triggers, calculate the damage
		if should_trigger:
			var damage = _calculate_intent_damage(intent, moving_unit)

			# Add damage to this tile (sum if multiple attacks hit the same tile)
			if danger_tiles.has(trigger_cell):
				danger_tiles[trigger_cell] += damage
			else:
				danger_tiles[trigger_cell] = damage

	return danger_tiles


## Helper: Calculates the damage an intent would deal to a target unit.
func _calculate_intent_damage(intent: Intent, target: Unit) -> int:
	# Get the caster's attack stat (use get() with default value)
	var attacker = intent.caster
	var damage = attacker.get("attack") if attacker.get("attack") != null else 0

	# Apply ability modifiers if it's an ability intent
	if intent is AbilityIntent:
		# Abilities might have damage modifiers
		var damage_modifier = intent.ability.get("damage_modifier")
		if damage_modifier != null:
			damage = int(damage * damage_modifier)

	# Could add more modifiers here (armor, resistances, etc.)
	# For now, just return base damage

	return damage

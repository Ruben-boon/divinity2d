## Represents and manages the game board. Stores references to entities that are in each cell and
## tells whether cells are occupied or not.
## Orchestrates turn-based gameplay using TurnManager and AIController.
class_name GameBoard
extends Node2D

const DIRECTIONS = [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]

## Resource of type Grid.
@export var grid: Resource

## Mapping of coordinates of a cell to a reference to the unit it contains.
var _units := {}
var _walkable_cells := []
var _attackable_targets := []  # Stores attackable enemy units for current player

## Turn action tracking for move+attack system
var _has_moved := false
var _has_attacked := false

## Managers
var turn_manager: TurnManager
var ai_controller: AIController
var combat_system: CombatSystem
var intent_manager: IntentManager
var intent_visualizer: IntentVisualizer

@onready var _unit_overlay: UnitOverlay = $UnitOverlay
@onready var _unit_path: UnitPath = $UnitPath
@onready var _cursor: Cursor = $Cursor

## Camera shake effect
var camera_shake: CameraShake


func _ready() -> void:
	# Initialize managers
	turn_manager = TurnManager.new()
	ai_controller = AIController.new()
	combat_system = CombatSystem.new()
	intent_manager = IntentManager.new()
	add_child(turn_manager)
	add_child(ai_controller)
	add_child(combat_system)
	add_child(intent_manager)

	# Initialize intent visualizer
	intent_visualizer = IntentVisualizer.new()
	intent_visualizer.grid = grid
	intent_visualizer.name = "IntentVisualizer"
	add_child(intent_visualizer)

	# Initialize camera shake
	camera_shake = CameraShake.new()
	add_child(camera_shake)

	# Get UI reference (it's a sibling node in Main scene)
	await get_tree().process_frame  # Wait for scene to be fully loaded
	var turn_order_ui = get_node_or_null("../TurnOrderUI")

	# Connect signals
	turn_manager.turn_started.connect(_on_turn_started)
	turn_manager.turn_ended.connect(_on_turn_ended)

	# Connect to damage events for screen shake
	EventBus.unit_damaged.connect(_on_unit_damaged_shake)

	if turn_order_ui:
		turn_manager.initiative_order_changed.connect(turn_order_ui.update_queue)

	# Initialize game
	_reinitialize()
	_start_game()


func _input(event: InputEvent) -> void:
	var current_unit = turn_manager.get_current_unit()

	# End turn (Space bar) - Check for Space key directly to avoid conflicts with ui_accept
	if current_unit and current_unit.team == Unit.Team.PLAYER:
		if event is InputEventKey and event.pressed and event.keycode == KEY_SPACE and not event.echo:
			if current_unit.is_selected:
				print("[Player] Ending turn early...")
				_deselect_unit(current_unit)
				turn_manager.advance_turn()
				get_viewport().set_input_as_handled()
				return

	# Cancel/deselect (Escape key)
	if current_unit and event.is_action_pressed("ui_cancel"):
		if current_unit.is_selected:
			_deselect_unit(current_unit)
			get_viewport().set_input_as_handled()


func _get_configuration_warning() -> String:
	var warning := ""
	if not grid:
		warning = "You need a Grid resource for this node to work."
	return warning


## Returns `true` if the cell is occupied by a unit.
func is_occupied(cell: Vector2) -> bool:
	return _units.has(cell)


## Checks if the current player has any valid actions remaining.
func _has_valid_actions_remaining(unit: Unit) -> bool:
	# Can still move?
	if not _has_moved:
		var walkable = get_walkable_cells(unit)
		if not walkable.is_empty():
			return true

	# Can still attack?
	if not _has_attacked:
		var game_state = GameState.new(_get_all_units(), grid, turn_manager.round_number)
		var attackable = combat_system.get_attackable_targets(unit, game_state)
		if not attackable.is_empty():
			return true

	return false


## Returns an array of cells a given unit can walk using the flood fill algorithm.
func get_walkable_cells(unit: Unit) -> Array:
	return _flood_fill(unit.cell, unit.move_range)


## Returns all units in the game (helper for Actions/GameState).
func _get_all_units() -> Array:
	return _units.values()


## Clears and refills the `_units` dictionary with game objects that are on the board.
func _reinitialize() -> void:
	_units.clear()

	for child in get_children():
		var unit := child as Unit
		if not unit:
			continue
		_units[unit.cell] = unit


## Starts the game by initializing the turn manager.
func _start_game() -> void:
	var all_units = _units.values()
	turn_manager.initialize(all_units)

	# 🆕 TEST: Demonstrate new systems!
	# await get_tree().create_timer(1.0).timeout
	# _test_new_systems(all_units)  # Disabled for now

	# Start first turn
	turn_manager.advance_turn()


## Test the new Phase 1 systems (EventBus, StatusEffects, Actions)
func _test_new_systems(units: Array) -> void:
	print("\n=== 🧪 Testing Phase 1 Systems ===\n")

	# Find specific units
	var cat: Unit = null
	var bear: Unit = null
	var enemy1: Unit = null
	var enemy2: Unit = null

	for unit in units:
		match unit.unit_name:
			"Cat": cat = unit
			"Bear": bear = unit
			"Enemy1": enemy1 = unit
			"Enemy2": enemy2 = unit

	# Test 1: Poison an enemy
	if enemy1:
		enemy1.add_status_effect(PoisonEffect.new(8, 3))
		print("💀 Test 1: Poisoned ", enemy1.unit_name, " (8 damage/turn for 3 turns)")

	# Test 2: Haste a player
	if cat:
		cat.add_status_effect(HasteEffect.new(2, 4))
		print("⚡ Test 2: Hasted ", cat.unit_name, " (+2 speed for 4 turns)")
		print("   Original speed: 8, New speed: ", cat.get_effective_speed())

	# Test 3: Regeneration on bear
	if bear:
		bear.add_status_effect(RegenerationEffect.new(5, 5))
		print("💚 Test 3: Regeneration on ", bear.unit_name, " (+5 HP/turn for 5 turns)")

	# Test 4: Stun an enemy
	if enemy2:
		enemy2.add_status_effect(StunEffect.new(1))
		print("😵 Test 4: Stunned ", enemy2.unit_name, " (will skip next turn)")

	# Test 5: EventBus listener (already connected in EventBus)
	print("\n📡 EventBus is active and listening to all game events!")
	print("   - Combat events (damage, healing, death)")
	print("   - Movement events (moved, teleported)")
	print("   - Status events (applied, expired, triggered)")
	print("   - Turn events (started, ended, rounds)")

	print("\n=== 🎮 Watch the effects trigger during gameplay! ===\n")


## Returns an array with all the coordinates of walkable cells based on the `max_distance`.
func _flood_fill(cell: Vector2, max_distance: int) -> Array:
	var array := []
	var stack := [cell]
	while not stack.size() == 0:
		var current = stack.pop_back()
		if not grid.is_within_bounds(current):
			continue
		if current in array:
			continue

		var difference: Vector2 = (current - cell).abs()
		var distance := int(difference.x + difference.y)
		if distance > max_distance:
			continue

		array.append(current)
		for direction in DIRECTIONS:
			var coordinates: Vector2 = current + direction
			if is_occupied(coordinates):
				continue
			if coordinates in array:
				continue
			# Minor optimization: If this neighbor is already queued
			#	to be checked, we don't need to queue it again
			if coordinates in stack:
				continue

			stack.append(coordinates)
	return array


## Called when a unit's turn starts.
func _on_turn_started(unit: Unit) -> void:
	# Reset action tracking for new turn
	_has_moved = false
	_has_attacked = false

	# Update UI to highlight current unit
	var turn_order_ui = get_node_or_null("../TurnOrderUI")
	if turn_order_ui:
		turn_order_ui.highlight_current(unit)
		turn_order_ui.animate_transition()

	if unit.team == Unit.Team.PLAYER:
		# Player turn - auto-select the unit and wait for input
		_select_unit(unit)
		print("[Player] Turn started - You can move AND attack, or press Space to end turn")
	elif unit.team == Unit.Team.ENEMY:
		# Enemy turn - execute AI
		await get_tree().create_timer(0.5).timeout  # Brief delay for clarity
		_execute_ai_turn(unit)


## Called when a unit's turn ends.
func _on_turn_ended(unit: Unit) -> void:
	# Clean up any selection
	if unit.is_selected:
		_deselect_unit(unit)


## Executes AI decision for an enemy unit.
func _execute_ai_turn(enemy: Unit) -> void:
	# 1. EXECUTE STORED INTENT (damage resolves first)
	var game_state = GameState.new(_units.values(), grid, turn_manager.round_number)
	if intent_manager.has_intent(enemy):
		print("[AI] ", enemy.unit_name, " executes intent!")
		intent_manager.execute_intent(enemy, game_state)
		await get_tree().create_timer(0.5).timeout  # Brief delay to show damage

	# 2. CLEAR OLD INTENT (already done by execute_intent, but ensures cleanup)
	# (IntentManager handles this automatically)

	# 3. EXECUTE ACTION (move/wait only - intents replace attacks)
	# Build fresh game state (units may have died from intent execution)
	game_state = GameState.new(_units.values(), grid, turn_manager.round_number)

	# Calculate walkable cells
	var walkable_cells = get_walkable_cells(enemy)

	# For enemies with ranged attack types, only allow MOVE/WAIT (intents handle attacks)
	# For melee enemies, allow ATTACK only if they don't have an intent system
	var allow_attack = enemy.attack_type == Unit.AttackType.MELEE

	# Get AI decision (pass combat_system only if attacks allowed)
	var action = ai_controller.decide_action(enemy, game_state, walkable_cells, combat_system if allow_attack else null)

	# Execute action
	match action.type:
		AIController.ActionType.ATTACK:
			# This should only happen for melee units without intent system
			if allow_attack and action.target_unit:
				print("[AI] ", enemy.unit_name, " attacks ", action.target_unit.unit_name)
				var attack_action = AttackAction.new()
				attack_action.combat_system = combat_system
				attack_action.execute(enemy, action.target_unit, self)
				await get_tree().create_timer(0.5).timeout

		AIController.ActionType.MOVE:
			if action.target_cell != enemy.cell:
				await _execute_move(enemy, action.target_cell, walkable_cells)

		AIController.ActionType.WAIT:
			print("[AI] ", enemy.unit_name, " waits")
			await get_tree().create_timer(0.3).timeout

	# 4. CREATE NEW INTENT (based on new position)
	# Build fresh game state after movement
	game_state = GameState.new(_units.values(), grid, turn_manager.round_number)
	var new_intent = ai_controller.decide_intent(enemy, game_state)
	if new_intent:
		print("[AI] ", enemy.unit_name, " shows intent at ", new_intent.target_cell)
		intent_manager.register_intent(enemy, new_intent)

	# Advance to next turn
	turn_manager.advance_turn()


## Executes a move for any unit.
## movement_type determines if opportunity attacks trigger (default: VOLUNTARY for player moves).
## Returns true if movement succeeded, false if it was blocked or invalid.
func _execute_move(unit: Unit, target_cell: Vector2, walkable_cells: Array, movement_type: int = MovementType.Type.VOLUNTARY) -> bool:
	if is_occupied(target_cell):
		if OS.is_debug_build():
			print("[Movement] Target cell ", target_cell, " is occupied!")
		return false

	if target_cell not in walkable_cells:
		if OS.is_debug_build():
			print("[Movement] Target cell ", target_cell, " is not in walkable cells!")
		return false

	var from_cell = unit.cell

	# Calculate and draw path
	_unit_path.initialize(walkable_cells)
	_unit_path.draw(unit.cell, target_cell)

	# Emit movement started event
	EventBus.emit_signal("movement_started", unit, _unit_path.current_path)

	# Update spatial index
	_units.erase(unit.cell)
	_units[target_cell] = unit

	# Animate movement
	unit.walk_along(_unit_path.current_path)
	await unit.walk_finished

	# Emit movement completed events
	EventBus.emit_signal("unit_moved", unit, from_cell, target_cell, movement_type)
	EventBus.emit_signal("tile_exited", unit, from_cell)
	EventBus.emit_signal("tile_entered", unit, target_cell)

	# Clean up
	_unit_path.stop()

	return true


## Selects a unit and shows walkable cells.
func _select_unit(unit: Unit) -> void:
	unit.is_selected = true
	_walkable_cells = get_walkable_cells(unit)
	_unit_overlay.draw(_walkable_cells)
	_unit_path.initialize(_walkable_cells)

	# Calculate attackable targets for player units
	if unit.team == Unit.Team.PLAYER:
		var game_state = GameState.new(_get_all_units(), grid, turn_manager.round_number)
		_attackable_targets = combat_system.get_attackable_targets(unit, game_state)

		# Print attackable targets for player feedback
		if not _attackable_targets.is_empty():
			var target_names = []
			for target in _attackable_targets:
				target_names.append(target.unit_name)
			print("[Player] Can attack: ", ", ".join(target_names))

	# Emit selection event
	EventBus.emit_signal("unit_selected", unit)


## Deselects a unit and clears overlays.
func _deselect_unit(unit: Unit) -> void:
	unit.is_selected = false
	_unit_overlay.clear()
	_unit_path.stop()
	_walkable_cells.clear()
	_attackable_targets.clear()

	# Emit deselection event
	EventBus.emit_signal("unit_deselected", unit)


## Handles cursor accept (click/enter) input.
func _on_Cursor_accept_pressed(cell: Vector2) -> void:
	var current_unit = turn_manager.get_current_unit()

	# Ignore input if no current unit or not player's turn
	if not current_unit or current_unit.team != Unit.Team.PLAYER:
		return

	# Check if clicked cell has an enemy unit
	if is_occupied(cell):
		var target_unit = _units[cell]

		# Check if it's an enemy and in attack range
		if target_unit.team != current_unit.team:
			# Check if already attacked
			if _has_attacked:
				print("[Player] You already attacked this turn!")
				return

			var game_state = GameState.new(_get_all_units(), grid, turn_manager.round_number)

			if combat_system.can_attack(current_unit, target_unit, game_state):
				# Execute attack
				print("[Player] ", current_unit.unit_name, " attacks ", target_unit.unit_name)
				var attack_action = AttackAction.new()
				attack_action.combat_system = combat_system
				attack_action.execute(current_unit, target_unit, self)

				_has_attacked = true
				await get_tree().create_timer(0.5).timeout

				# Check if both actions done OR no valid actions remaining
				if (_has_moved and _has_attacked) or not _has_valid_actions_remaining(current_unit):
					print("[Player] Turn complete (no more actions available)")
					_deselect_unit(current_unit)
					turn_manager.advance_turn()
				else:
					print("[Player] Attack complete! You can still move or press Space to end turn")
					# Recalculate walkable cells and attackable targets after attack
					_walkable_cells = get_walkable_cells(current_unit)
					_unit_overlay.draw(_walkable_cells)
					_unit_path.initialize(_walkable_cells)
				return
			else:
				print("[Player] ", target_unit.unit_name, " is out of attack range!")
				return

	# Try to move to the clicked cell
	if cell in _walkable_cells and not is_occupied(cell):
		# Check if already moved
		if _has_moved:
			print("[Player] You already moved this turn!")
			return

		# Check for opportunity attacks BEFORE moving
		var from_cell = current_unit.cell
		intent_manager._check_opportunity_attacks(current_unit, from_cell, cell)

		# If player died from opportunity attacks, end turn immediately
		if not current_unit.is_alive():
			print("[Player] ", current_unit.unit_name, " died from opportunity attacks! Turn ends.")
			_deselect_unit(current_unit)
			turn_manager.advance_turn()
			return

		# Execute movement - only mark as moved if it actually succeeded
		var movement_succeeded = await _execute_move(current_unit, cell, _walkable_cells)
		if not movement_succeeded:
			print("[Player] Movement failed!")
			return

		_has_moved = true

		# Check if both actions done OR no valid actions remaining
		if (_has_moved and _has_attacked) or not _has_valid_actions_remaining(current_unit):
			print("[Player] Turn complete (no more actions available)")
			_deselect_unit(current_unit)
			turn_manager.advance_turn()
		else:
			print("[Player] Move complete! You can still attack or press Space to end turn")

			# Clear movement overlay after moving
			_unit_overlay.clear()
			_walkable_cells.clear()

			# Recalculate attackable targets after move
			var game_state = GameState.new(_get_all_units(), grid, turn_manager.round_number)
			_attackable_targets = combat_system.get_attackable_targets(current_unit, game_state)
			if not _attackable_targets.is_empty():
				var target_names = []
				for target in _attackable_targets:
					target_names.append(target.unit_name)
				print("[Player] Can attack: ", ", ".join(target_names))


## Updates the interactive path's drawing if there's an active and selected unit.
func _on_Cursor_moved(new_cell: Vector2) -> void:
	var current_unit = turn_manager.get_current_unit()

	if current_unit and current_unit.is_selected:
		_unit_path.draw(current_unit.cell, new_cell)

		# Update cursor visual state based on what's being hovered
		if current_unit.team == Unit.Team.PLAYER and is_occupied(new_cell):
			var target = _units[new_cell]
			# Check if hovering over an attackable enemy
			if target in _attackable_targets:
				_cursor.is_targeting_enemy = true
				_cursor.queue_redraw()
				return

		# Reset cursor to normal state
		if _cursor.is_targeting_enemy:
			_cursor.is_targeting_enemy = false
			_cursor.queue_redraw()


## Called when any unit takes damage - triggers screen shake.
func _on_unit_damaged_shake(_damaged_unit: Unit, damage: int, _attacker, _damage_type: String) -> void:
	if camera_shake:
		# Bigger damage = bigger shake (capped at 10)
		var shake_strength = min(damage / 4.0, 10.0)
		camera_shake.shake(shake_strength)

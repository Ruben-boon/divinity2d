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

## Managers
var turn_manager: TurnManager
var ai_controller: AIController

@onready var _unit_overlay: UnitOverlay = $UnitOverlay
@onready var _unit_path: UnitPath = $UnitPath


func _ready() -> void:
	# Initialize managers
	turn_manager = TurnManager.new()
	ai_controller = AIController.new()
	add_child(turn_manager)
	add_child(ai_controller)

	# Get UI reference (it's a sibling node in Main scene)
	await get_tree().process_frame  # Wait for scene to be fully loaded
	var turn_order_ui = get_node_or_null("../TurnOrderUI")

	# Connect signals
	turn_manager.turn_started.connect(_on_turn_started)
	turn_manager.turn_ended.connect(_on_turn_ended)

	if turn_order_ui:
		turn_manager.initiative_order_changed.connect(turn_order_ui.update_queue)

	# Initialize game
	_reinitialize()
	_start_game()


func _unhandled_input(event: InputEvent) -> void:
	var current_unit = turn_manager.get_current_unit()

	# Cancel/deselect
	if current_unit and event.is_action_pressed("ui_cancel"):
		if current_unit.is_selected:
			_deselect_unit(current_unit)


func _get_configuration_warning() -> String:
	var warning := ""
	if not grid:
		warning = "You need a Grid resource for this node to work."
	return warning


## Returns `true` if the cell is occupied by a unit.
func is_occupied(cell: Vector2) -> bool:
	return _units.has(cell)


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
	await get_tree().create_timer(1.0).timeout
	_test_new_systems(all_units)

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
	# Update UI to highlight current unit
	var turn_order_ui = get_node_or_null("../TurnOrderUI")
	if turn_order_ui:
		turn_order_ui.highlight_current(unit)
		turn_order_ui.animate_transition()

	if unit.team == Unit.Team.PLAYER:
		# Player turn - auto-select the unit and wait for input
		_select_unit(unit)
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
	# Build game state snapshot
	var game_state = GameState.new(_units.values(), grid, turn_manager.round_number)

	# Calculate walkable cells
	var walkable_cells = get_walkable_cells(enemy)

	# Get AI decision
	var action = ai_controller.decide_action(enemy, game_state, walkable_cells)

	# Execute action
	match action.type:
		AIController.ActionType.MOVE:
			if action.target_cell != enemy.cell:
				await _execute_move(enemy, action.target_cell, walkable_cells)

		AIController.ActionType.WAIT:
			print("[AI] ", enemy.unit_name, " waits")
			await get_tree().create_timer(0.3).timeout

	# Advance to next turn
	turn_manager.advance_turn()


## Executes a move for any unit.
func _execute_move(unit: Unit, target_cell: Vector2, walkable_cells: Array) -> void:
	if is_occupied(target_cell) or target_cell not in walkable_cells:
		return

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
	EventBus.emit_signal("unit_moved", unit, from_cell, target_cell)
	EventBus.emit_signal("tile_exited", unit, from_cell)
	EventBus.emit_signal("tile_entered", unit, target_cell)

	# Clean up
	_unit_path.stop()


## Selects a unit and shows walkable cells.
func _select_unit(unit: Unit) -> void:
	unit.is_selected = true
	_walkable_cells = get_walkable_cells(unit)
	_unit_overlay.draw(_walkable_cells)
	_unit_path.initialize(_walkable_cells)

	# Emit selection event
	EventBus.emit_signal("unit_selected", unit)


## Deselects a unit and clears overlays.
func _deselect_unit(unit: Unit) -> void:
	unit.is_selected = false
	_unit_overlay.clear()
	_unit_path.stop()
	_walkable_cells.clear()

	# Emit deselection event
	EventBus.emit_signal("unit_deselected", unit)


## Handles cursor accept (click/enter) input.
func _on_Cursor_accept_pressed(cell: Vector2) -> void:
	var current_unit = turn_manager.get_current_unit()

	# Ignore input if no current unit or not player's turn
	if not current_unit or current_unit.team != Unit.Team.PLAYER:
		return

	# Unit should already be selected when turn starts
	# Try to move to the clicked cell
	if cell in _walkable_cells and not is_occupied(cell):
		await _execute_move(current_unit, cell, _walkable_cells)
		_deselect_unit(current_unit)
		turn_manager.advance_turn()


## Updates the interactive path's drawing if there's an active and selected unit.
func _on_Cursor_moved(new_cell: Vector2) -> void:
	var current_unit = turn_manager.get_current_unit()

	if current_unit and current_unit.is_selected:
		_unit_path.draw(current_unit.cell, new_cell)

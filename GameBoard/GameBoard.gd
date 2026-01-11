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

	# Start first turn
	turn_manager.advance_turn()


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

	# Calculate and draw path
	_unit_path.initialize(walkable_cells)
	_unit_path.draw(unit.cell, target_cell)

	# Update spatial index
	_units.erase(unit.cell)
	_units[target_cell] = unit

	# Animate movement
	unit.walk_along(_unit_path.current_path)
	await unit.walk_finished

	# Clean up
	_unit_path.stop()


## Selects a unit and shows walkable cells.
func _select_unit(unit: Unit) -> void:
	unit.is_selected = true
	_walkable_cells = get_walkable_cells(unit)
	_unit_overlay.draw(_walkable_cells)
	_unit_path.initialize(_walkable_cells)


## Deselects a unit and clears overlays.
func _deselect_unit(unit: Unit) -> void:
	unit.is_selected = false
	_unit_overlay.clear()
	_unit_path.stop()
	_walkable_cells.clear()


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

## Represents and manages the game board. Stores references to entities that are in each cell and
## tells whether cells are occupied or not.
## Orchestrates turn-based gameplay using TurnManager and AIController.
class_name GameBoard
extends Node2D

const DIRECTIONS = [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]

## Resource of type Grid.
@export var grid: Resource

## Terrain layer for map properties (walkable, obstacles, etc.)
@export var terrain_layer_path: NodePath

var terrain_layer: TerrainLayer

## Mapping of coordinates of a cell to a reference to the unit it contains.
var _units := {}
var _walkable_cells := []
var _attackable_targets := []

## Turn action tracking for action point system
var _has_moved_this_turn := false  # Can only move once per turn

## Ability targeting state
var _is_targeting_ability := false
var _selected_ability: Ability = null
var _ability_valid_targets: Array[Vector2] = []
var _ability_aoe_preview: Array[Vector2] = []

## Managers
var turn_manager: TurnManager
var ai_controller: AIController
var combat_system: CombatSystem
var intent_manager: IntentManager
var intent_visualizer: IntentVisualizer
var movement_overlay_manager: MovementOverlayManager
var collision_system: CollisionSystem

@onready var _unit_overlay: UnitOverlay = $UnitOverlay
@onready var _unit_path: UnitPath = $UnitPath
@onready var _cursor: Cursor = $Cursor

## UI references
var ability_bar: CanvasLayer

## Game camera
var game_camera: GameCamera


func _ready() -> void:
	# ===== TEST NEW ARCHITECTURE SYSTEMS =====
	# TODO: Remove after validation
	# _test_new_systems()  # Disabled to allow game to run
	# ==========================================

	# Resolve terrain_layer from NodePath
	if terrain_layer_path:
		terrain_layer = get_node(terrain_layer_path) as TerrainLayer
		print("[GameBoard] Resolved terrain_layer from path: ", terrain_layer)

	# Debug: Check terrain layer connection
	if terrain_layer:
		print("[GameBoard] ✅ TerrainLayer found and connected!")
	else:
		push_error("[GameBoard] ❌ TerrainLayer is NULL! Terrain checking will not work!")

	# Initialize camera first (so other systems can use it)
	game_camera = GameCamera.new()
	game_camera.name = "GameCamera"
	add_child(game_camera)
	# Make it the current camera
	game_camera.make_current()

	# Initialize managers
	turn_manager = TurnManager.new()
	ai_controller = AIController.new()
	combat_system = CombatSystem.new()
	intent_manager = IntentManager.new()
	movement_overlay_manager = MovementOverlayManager.new()
	collision_system = CollisionSystem.new(grid, terrain_layer)
	add_child(turn_manager)
	add_child(ai_controller)
	add_child(combat_system)
	add_child(intent_manager)
	add_child(movement_overlay_manager)
	add_child(collision_system)

	# Initialize movement overlay manager
	movement_overlay_manager.initialize(grid, _unit_overlay)

	# Initialize intent visualizer
	intent_visualizer = IntentVisualizer.new()
	intent_visualizer.grid = grid
	intent_visualizer.name = "IntentVisualizer"
	intent_visualizer.z_index = -1  # Render below units
	add_child(intent_visualizer)

	# Get UI reference (it's a sibling node in Main scene)
	await get_tree().process_frame  # Wait for scene to be fully loaded
	var turn_order_ui = get_node_or_null("../TurnOrderUI")
	ability_bar = get_node_or_null("../AbilityBar")

	# Connect signals
	turn_manager.turn_started.connect(_on_turn_started)
	turn_manager.turn_ended.connect(_on_turn_ended)

	# Connect death system
	EventBus.unit_died.connect(_on_unit_died)

	if turn_order_ui:
		turn_manager.initiative_order_changed.connect(turn_order_ui.update_queue)

	if ability_bar:
		ability_bar.ability_selected.connect(_on_ability_selected)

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
		# Cancel ability targeting if active
		if _is_targeting_ability:
			_cancel_ability_targeting()
			get_viewport().set_input_as_handled()
			return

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
## NOTE: Only works with PlayerUnit (requires action points and abilities).
func _has_valid_actions_remaining(unit: Unit) -> bool:
	# Only works with PlayerUnit
	if not unit is PlayerUnit:
		return false

	# If no AP left, no actions available
	if unit.current_action_points <= 0:
		return false

	# Can still move? (needs at least 1 AP)
	if unit.current_action_points >= 1:
		var walkable = get_walkable_cells(unit)
		if not walkable.is_empty():
			return true

	# Check if player can use any abilities (PlayerUnit doesn't have basic attacks)
	var game_state = GameState.new(get_all_units(), grid, turn_manager.round_number)
	for ability in unit.abilities:
		if ability and ability.can_use(unit, game_state):
			return true

	return false


## Returns an array of cells a given unit can walk using pathfinding (accurate, not flood-fill).
## For PlayerUnit: Movement is limited by BOTH move_range and remaining action points (1 AP per cell).
## For EnemyUnit: Movement is limited by move_range only.
func get_walkable_cells(unit: Unit) -> Array:
	var max_movement: int
	if unit is PlayerUnit:
		# Can only move as far as remaining AP allows (1 AP per cell)
		max_movement = min(unit.move_range, unit.current_action_points)
	else:
		# Enemies use full move_range (no AP system)
		max_movement = unit.move_range

	# Get all obstacles (occupied cells + unwalkable terrain)
	var obstacles: Array[Vector2] = []

	# Add occupied cells as obstacles
	for occupied_cell in _units.keys():
		if occupied_cell != unit.cell:  # Don't count unit's own cell as obstacle
			obstacles.append(occupied_cell)

	# Add terrain obstacles (walls, water, etc.)
	if terrain_layer:
		for x in range(grid.size.x):
			for y in range(grid.size.y):
				var cell = Vector2(x, y)
				if not terrain_layer.is_walkable(cell):
					obstacles.append(cell)

	# Show overlay only for player units, but calculate for all units
	if unit.team == Unit.Team.PLAYER:
		return movement_overlay_manager.show_movement(unit, max_movement, obstacles)
	else:
		# For enemies: calculate reachable cells WITHOUT showing overlay
		return _calculate_walkable_cells_no_overlay(unit.cell, max_movement, obstacles)


## Calculates walkable cells without showing overlay (for enemy AI).
func _calculate_walkable_cells_no_overlay(start_cell: Vector2, max_ap: int, obstacles: Array[Vector2]) -> Array:
	var reachable: Array = []
	var visited: Dictionary = {start_cell: 0}
	var to_visit: Array = [{"cell": start_cell, "cost": 0}]

	while not to_visit.is_empty():
		var current = to_visit.pop_front()
		var current_cell: Vector2 = current["cell"]
		var current_cost: int = current["cost"]

		# Explore neighbors
		for direction in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
			var neighbor = current_cell + direction

			if not grid.is_within_bounds(neighbor):
				continue
			if neighbor in obstacles:
				continue

			var move_cost = 1
			var new_cost = current_cost + move_cost

			if new_cost > max_ap:
				continue
			if neighbor in visited and visited[neighbor] <= new_cost:
				continue

			visited[neighbor] = new_cost
			reachable.append(neighbor)
			to_visit.append({"cell": neighbor, "cost": new_cost})

	return reachable


## Returns all units in the game (helper for Actions/GameState).
func get_all_units() -> Array:
	return _units.values()


## Centralized movement function - SINGLE SOURCE OF TRUTH for all unit movement.
## Handles collision detection, spatial index updates, events, and animations.
## Returns true if movement succeeded, false if blocked by collision.
func move_unit_to_cell(unit: Unit, target_cell: Vector2, movement_type: String = "walk", is_forced: bool = false, skip_animation: bool = false) -> bool:
	if not unit or not unit.is_alive():
		return false

	var from_cell = unit.cell

	# STEP 1: Check collision
	var collision = collision_system.check_collision(unit, target_cell, _units, is_forced)

	# STEP 2: Resolve collision (apply damage, emit events)
	if collision.has_collision:
		collision_system.resolve_collision(unit, collision)

	# STEP 3: Check if movement is blocked
	if collision.blocks_movement:
		print("[Movement] ", unit.unit_name, " blocked by ", collision.collision_type, " at ", target_cell)
		return false

	# STEP 4: Update spatial index (CRITICAL - prevents desyncs)
	_units.erase(from_cell)
	_units[collision.final_position] = unit

	# STEP 5: Update unit state
	unit.cell = collision.final_position

	# STEP 6: Emit movement events based on type
	match movement_type:
		"push":
			EventBus.emit_signal("unit_pushed", null, unit, collision.final_position, 1)
			# ALSO emit unit_moved so IntentManager hears about forced movement
			EventBus.emit_signal("unit_moved", unit, from_cell, collision.final_position, MovementType.Type.FORCED)
		"pull":
			EventBus.emit_signal("unit_pulled", null, unit, collision.final_position)
			# ALSO emit unit_moved so IntentManager hears about forced movement
			EventBus.emit_signal("unit_moved", unit, from_cell, collision.final_position, MovementType.Type.FORCED)
		"teleport":
			EventBus.emit_signal("unit_teleported", unit, from_cell, collision.final_position)
			# ALSO emit unit_moved for consistency
			EventBus.emit_signal("unit_moved", unit, from_cell, collision.final_position, MovementType.Type.ABILITY)
		"charge":
			# Charge is a special movement type
			EventBus.emit_signal("unit_moved", unit, from_cell, collision.final_position, MovementType.Type.ABILITY)
		_:  # "walk" or any other type
			EventBus.emit_signal("unit_moved", unit, from_cell, collision.final_position, MovementType.Type.VOLUNTARY)

	# Always emit tile events (using new typed events)
	var exit_event = MovementEvent.new(unit, from_cell, collision.final_position, movement_type)
	EventBus.tile_exited.emit(exit_event)
	var enter_event = MovementEvent.new(unit, from_cell, collision.final_position, movement_type)
	EventBus.tile_entered.emit(enter_event)

	# STEP 7: Animate movement (if not skipped)
	if not skip_animation:
		await _animate_movement(unit, from_cell, collision.final_position, movement_type)

	return true


## Animates unit movement based on movement type.
func _animate_movement(unit: Unit, from_cell: Vector2, to_cell: Vector2, movement_type: String) -> void:
	match movement_type:
		"walk":
			# Pathfinding-based movement (existing behavior)
			var path = PackedVector2Array([from_cell, to_cell])
			unit.walk_along(path)
			await unit.walk_finished

		"push", "pull":
			# Direct line animation (no pathfinding)
			var path = PackedVector2Array([from_cell, to_cell])
			unit.walk_along(path)
			await unit.walk_finished

		"teleport":
			# Fade out, instant move, fade in
			var tween = create_tween()
			tween.set_parallel(false)

			# Fade out (0.15 seconds)
			tween.tween_property(unit, "modulate:a", 0.0, 0.15)

			# Wait a tiny bit
			tween.tween_callback(func():
				# Instant position change while invisible
				unit.position = grid.calculate_map_position(to_cell)
				# Face toward nearby enemies (for Teleport Strike)
				var adjacent_cells = [
					to_cell + Vector2.RIGHT,
					to_cell + Vector2.LEFT,
					to_cell + Vector2.UP,
					to_cell + Vector2.DOWN
				]
				for adj_cell in adjacent_cells:
					if _units.has(adj_cell):
						var target_unit = _units[adj_cell]
						if target_unit and target_unit.team != unit.team:
							unit.face_towards(target_unit.cell)
							break
			)

			# Fade in (0.15 seconds)
			tween.tween_property(unit, "modulate:a", 1.0, 0.15)

			await tween.finished

		"charge":
			# Fast linear movement
			var path = PackedVector2Array([from_cell, to_cell])
			unit.walk_along(path)
			await unit.walk_finished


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


## Called when a unit's turn starts.
func _on_turn_started(unit: Unit) -> void:
	# Reset action tracking for new turn
	_has_moved_this_turn = false

	# Note: Action points are restored by TurnManager (for PlayerUnit only)

	# Tick enemy ability cooldowns
	if unit is EnemyUnit:
		unit.tick_ability_cooldowns()

	# Update UI to highlight current unit
	var turn_order_ui = get_node_or_null("../TurnOrderUI")
	if turn_order_ui:
		turn_order_ui.highlight_current(unit)
		turn_order_ui.animate_transition()

	if unit.team == Unit.Team.PLAYER:
		# Player turn - auto-select the unit and wait for input
		_select_unit(unit)
		if unit is PlayerUnit:
			print("[Player] Turn started - ", unit.current_action_points, " AP available. Press Space to end turn.")
	elif unit.team == Unit.Team.ENEMY:
		# Enemy turn - execute AI
		await get_tree().create_timer(0.5).timeout  # Brief delay for clarity
		_execute_ai_turn(unit as EnemyUnit)


## Called when a unit's turn ends.
func _on_turn_ended(unit: Unit) -> void:
	# Clean up any selection
	if unit.is_selected:
		_deselect_unit(unit)


## Called when a unit dies.
func _on_unit_died(dead_unit: Unit, _killer: Unit) -> void:
	print("[GameBoard] Unit died: ", dead_unit.unit_name)

	# Remove from turn order
	turn_manager.remove_unit(dead_unit)

	# Visual feedback - make sprite semi-transparent and gray
	_apply_death_visual(dead_unit)

	# Remove from spatial index
	_units.erase(dead_unit.cell)

	# If it was the current unit's turn, their turn is already ending
	# TurnManager.remove_unit() handles advancing to next unit


## Executes AI decision for an enemy unit.
func _execute_ai_turn(enemy: EnemyUnit) -> void:
	# 1. EXECUTE STORED INTENT (damage resolves first)
	var game_state = GameState.new(_units.values(), grid, turn_manager.round_number)
	if intent_manager.has_intent(enemy):
		print("[AI] ", enemy.unit_name, " executes intent!")
		await intent_manager.execute_intent(enemy, game_state)
		await get_tree().create_timer(0.3).timeout  # Brief delay after attack animation

	# 2. CLEAR OLD INTENT (already done by execute_intent, but ensures cleanup)
	# (IntentManager handles this automatically)

	# 3. MOVEMENT PHASE - Enemy moves to better position
	# Build fresh game state (units may have died from intent execution)
	game_state = GameState.new(_units.values(), grid, turn_manager.round_number)

	# Calculate walkable cells
	var walkable_cells = get_walkable_cells(enemy)

	# Get movement decision
	var action = ai_controller.decide_action(enemy, game_state, walkable_cells, combat_system)

	# Print action type (handle both string "ABILITY" and enum values)
	var action_type_str = action.type if action.type is String else AIController.ActionType.keys()[action.type]
	print("[AI_Action] %s decided action: %s" % [enemy.unit_name, action_type_str])
	if (action.type is int and action.type == AIController.ActionType.MOVE) or (action.type is String and action.type == "MOVE"):
		print("  Move from %s to %s" % [enemy.cell, action.target_cell])

	# Execute action based on type
	# Check for ABILITY action (string type)
	if action.type is String and action.type == "ABILITY":
		# ABILITY ACTION: Ability.execute() now handles movement automatically
		print("[AI_Ability] %s using %s (target: %s)" % [enemy.unit_name, action.ability.ability_name, action.target_cell])

		# Execute ability (will move if needed, then execute from final position)
		await action.ability.execute(enemy, action.target_cell, self)

		# Set ability on cooldown
		enemy.set_ability_cooldown(action.ability_index)

		# Brief delay after ability
		await get_tree().create_timer(0.5).timeout

	# Check for MOVE action (int enum type)
	elif action.type is int and action.type == AIController.ActionType.MOVE:
		# MOVE ACTION: Execute movement
		if action.target_cell != enemy.cell:
			await _execute_move(enemy, action.target_cell, walkable_cells)

	# Check for WAIT action (int enum type)
	elif action.type is int and action.type == AIController.ActionType.WAIT:
		# WAIT ACTION: Do nothing
		print("[AI] ", enemy.unit_name, " waits (no movement)")
		await get_tree().create_timer(0.3).timeout

	# 3b. CREATE NEW INTENT (based on new position after movement)
	# Abilities are now part of the intent system - they telegraph and execute next turn
	# Only create intent if unit can act next turn (not stunned/frozen)
	if enemy.can_act():
		# Build fresh game state after movement
		game_state = GameState.new(_units.values(), grid, turn_manager.round_number)
		print("[AI] %s at %s - deciding new intent after movement..." % [enemy.unit_name, enemy.cell])
		var new_intent = ai_controller.decide_intent(enemy, game_state, self, combat_system)
		if new_intent:
			print("[AI] ", enemy.unit_name, " shows intent at ", new_intent.target_cell)
			intent_manager.register_intent(enemy, new_intent)
		else:
			print("[AI] ", enemy.unit_name, " has no valid intent (no targets in range)")
	else:
		# Unit is stunned/frozen - clear any existing intent
		if intent_manager.has_intent(enemy):
			intent_manager.cancel_intent(enemy)
			print("[AI] ", enemy.unit_name, " is stunned - intent cleared")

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
	var exit_event = MovementEvent.new(unit, from_cell, target_cell, movement_type)
	EventBus.tile_exited.emit(exit_event)
	var enter_event = MovementEvent.new(unit, from_cell, target_cell, movement_type)
	EventBus.tile_entered.emit(enter_event)

	# Clean up
	_unit_path.stop()

	return true


## Selects a unit and shows walkable cells with AP costs.
func _select_unit(unit: Unit) -> void:
	unit.is_selected = true
	# get_walkable_cells now shows the overlay automatically via MovementOverlayManager
	_walkable_cells = get_walkable_cells(unit)
	_unit_path.initialize(_walkable_cells)

	# Note: PlayerUnit uses abilities for attacks, not basic attack range
	# Attackable targets are determined by ability range/patterns
	_attackable_targets.clear()

	# Emit selection event
	EventBus.emit_signal("unit_selected", unit)


## Deselects a unit and clears overlays.
func _deselect_unit(unit: Unit) -> void:
	unit.is_selected = false
	movement_overlay_manager.clear()
	_unit_path.stop()
	_walkable_cells.clear()
	_attackable_targets.clear()

	# Emit deselection event
	EventBus.emit_signal("unit_deselected", unit)


## Applies visual feedback to a dead unit.
func _apply_death_visual(unit: Unit) -> void:
	# Make sprite semi-transparent and grayscale
	unit.modulate = Color(0.5, 0.5, 0.5, 0.6)  # Gray and semi-transparent

	# Disable the unit's selection outline if any
	if unit.is_selected:
		unit.is_selected = false

	print("[GameBoard] Applied death visual to ", unit.unit_name)


## Handles cursor accept (click/enter) input.
func _on_Cursor_accept_pressed(cell: Vector2) -> void:
	var current_unit = turn_manager.get_current_unit()

	# Ignore input if no current unit or not player's turn
	if not current_unit or current_unit.team != Unit.Team.PLAYER:
		return

	# Player units must be PlayerUnit instances
	if not current_unit is PlayerUnit:
		push_error("[GameBoard] Player team unit is not a PlayerUnit!")
		return

	# Handle ability targeting mode
	if _is_targeting_ability and _selected_ability:
		if cell in _ability_valid_targets:
			await _execute_ability(current_unit, _selected_ability, cell)
			_cancel_ability_targeting()
		else:
			print("[Ability] Invalid target cell!")
		return

	# Clicking on occupied cells is ignored for now (attacks are done via abilities)
	if is_occupied(cell):
		return

	# Try to move to the clicked cell
	if cell in _walkable_cells and not is_occupied(cell):
		# Check if already moved this turn
		if _has_moved_this_turn:
			print("[Player] You can only move once per turn!")
			return

		# Calculate movement distance (AP cost)
		_unit_path.initialize(_walkable_cells)
		_unit_path.draw(current_unit.cell, cell)
		var path_length = _unit_path.current_path.size() - 1  # Subtract starting cell

		# Check if player has enough AP
		if not current_unit.can_afford(path_length):
			print("[Player] Not enough AP! Movement costs ", path_length, " AP, you have ", current_unit.current_action_points, " AP")
			return

		# Check for opportunity attacks BEFORE moving
		var from_cell = current_unit.cell
		await intent_manager._check_opportunity_attacks(current_unit, from_cell, cell)

		# If player died from opportunity attacks, end turn immediately
		if not current_unit.is_alive():
			print("[Player] ", current_unit.unit_name, " died from opportunity attacks! Turn ends.")
			_deselect_unit(current_unit)
			turn_manager.advance_turn()
			return

		# Spend AP for movement
		current_unit.spend_action_points(path_length)

		# Execute movement
		var movement_succeeded = await _execute_move(current_unit, cell, _walkable_cells)
		if not movement_succeeded:
			print("[Player] Movement failed!")
			# Refund AP if movement failed
			current_unit.current_action_points += path_length
			return

		_has_moved_this_turn = true
		print("[Player] Moved ", path_length, " cells. Remaining AP: ", current_unit.current_action_points)

		# Always clear movement overlay after moving (can only move once per turn)
		movement_overlay_manager.clear()
		_unit_path.stop()
		_walkable_cells.clear()

		# Check if turn should end (no AP left)
		if current_unit.current_action_points == 0:
			print("[Player] No AP remaining - turn ends")
			_deselect_unit(current_unit)
			turn_manager.advance_turn()
		else:
			print("[Player] Movement complete. ", current_unit.current_action_points, " AP remaining for abilities. Press Space to end turn.")


## Updates the interactive path's drawing if there's an active and selected unit.
func _on_Cursor_moved(new_cell: Vector2) -> void:
	var current_unit = turn_manager.get_current_unit()

	# Handle ability targeting AoE preview
	if _is_targeting_ability and _selected_ability:
		_update_ability_aoe_preview(new_cell)
		return

	if current_unit and current_unit.is_selected:
		# Only show path preview if unit hasn't moved yet
		if not _has_moved_this_turn:
			_unit_path.draw(current_unit.cell, new_cell)

		# Show AP cost label for hovered cell
		_unit_overlay.show_label_at(new_cell)

		# Note: Cursor targeting is handled by ability system
		# PlayerUnit doesn't use basic attack targeting

		# Reset cursor to normal state
		if _cursor.is_targeting_enemy:
			_cursor.is_targeting_enemy = false
			_cursor.queue_redraw()




# ============================================================================
# ABILITY TARGETING SYSTEM
# ============================================================================

## Called when player clicks an ability button in the AbilityBar.
func _on_ability_selected(ability: Ability) -> void:
	var current_unit = turn_manager.get_current_unit()

	if not current_unit or current_unit.team != Unit.Team.PLAYER:
		return

	# Build game state
	var game_state = GameState.new(get_all_units(), grid, turn_manager.round_number)

	# Check if ability can be used
	if not ability.can_use(current_unit, game_state):
		print("[Ability] Cannot use ", ability.ability_name, " - not enough AP or on cooldown")
		if ability_bar:
			ability_bar.refresh_buttons()
		return

	# Enter ability targeting mode
	_selected_ability = ability
	_is_targeting_ability = true

	# Get valid target cells
	_ability_valid_targets = ability.get_valid_targets(current_unit, game_state)

	# Clear movement overlay and show ability targets (yellow)
	_unit_path.stop()
	movement_overlay_manager.show_ability_targets(_ability_valid_targets)

	print("[Ability] Targeting ", ability.ability_name, " - ", _ability_valid_targets.size(), " valid targets")


## Cancels ability targeting mode and returns to normal unit control.
func _cancel_ability_targeting() -> void:
	if not _is_targeting_ability:
		return

	print("[Ability] Cancelled targeting")

	_is_targeting_ability = false
	_selected_ability = null
	_ability_valid_targets.clear()
	_ability_aoe_preview.clear()

	# Restore movement overlay if unit still selected AND hasn't moved yet
	var current_unit = turn_manager.get_current_unit()
	if current_unit and current_unit.is_selected:
		# Only show movement overlay if player hasn't moved yet
		if not _has_moved_this_turn:
			_walkable_cells = get_walkable_cells(current_unit)
			_unit_path.initialize(_walkable_cells)
		else:
			# Already moved, just clear the overlay
			movement_overlay_manager.clear()
			_unit_path.stop()
	else:
		movement_overlay_manager.clear()
		_unit_path.stop()


## Updates the AoE preview when cursor moves over valid targets.
func _update_ability_aoe_preview(target_cell: Vector2) -> void:
	if not _selected_ability:
		return

	# Clear previous AoE preview
	_ability_aoe_preview.clear()

	# If hovering over valid target, show AoE (red) with targets (yellow)
	if target_cell in _ability_valid_targets:
		var current_unit = turn_manager.get_current_unit()
		if not current_unit:
			return

		var game_state = GameState.new(get_all_units(), grid, turn_manager.round_number)
		_ability_aoe_preview = _selected_ability.get_affected_cells(target_cell, current_unit.cell, game_state)

		# Show AoE preview (red overlay with target cells highlighted)
		movement_overlay_manager.show_aoe_preview(_ability_valid_targets, _ability_aoe_preview)
	else:
		# Not hovering valid target, just show ability targets (yellow)
		movement_overlay_manager.show_ability_targets(_ability_valid_targets)


## Executes the selected ability on the target cell.
func _execute_ability(caster: Unit, ability: Ability, target_cell: Vector2) -> void:
	print("[Ability] Executing ", ability.ability_name, " on ", target_cell)

	# Caster must be PlayerUnit for abilities with AP costs
	if not caster is PlayerUnit:
		push_error("[GameBoard] Ability caster must be a PlayerUnit!")
		return

	# NOTE: Attack animation is now handled by DamageEffect, not here
	# This allows abilities like Teleport Strike to play animation after teleporting
	# await caster.play_attack(target_cell)

	# Execute ability
	ability.execute(caster, target_cell, self)

	# Refresh ability bar to update cooldowns/AP
	if ability_bar:
		ability_bar.refresh_buttons()

	# Wait for visual effects
	await get_tree().create_timer(0.5).timeout

	# Check if turn should end (no AP left)
	if caster.current_action_points == 0:
		print("[Player] No AP remaining - turn ends")
		movement_overlay_manager.clear()
		_walkable_cells.clear()
		_deselect_unit(caster)
		turn_manager.advance_turn()
	else:
		print("[Player] Ability complete! ", caster.current_action_points, " AP remaining.")

		# Only show movement overlay if unit hasn't moved yet this turn
		if not _has_moved_this_turn:
			_walkable_cells = get_walkable_cells(caster)
			if _walkable_cells.is_empty():
				# Can't move, but can still use other abilities
				movement_overlay_manager.clear()
				print("[Player] Cannot move. Use abilities or press Space to end turn.")
			else:
				# Can still move! Overlay already shown by get_walkable_cells
				_unit_path.initialize(_walkable_cells)
				print("[Player] Can move up to ", _walkable_cells.size(), " cells or use more abilities.")
		else:
			# Already moved this turn, can only use abilities
			movement_overlay_manager.clear()
			_walkable_cells.clear()
			print("[Player] Already moved this turn. Use abilities or press Space to end turn.")
## In-game test for new systems - Add this to GameBoard temporarily
## Copy this code into GameBoard._ready() to test the new systems
extends Node

func test_new_systems():
	print("\n" + "="*60)
	print("TESTING NEW ARCHITECTURE SYSTEMS")
	print("="*60 + "\n")

	test_modifier_system()
	test_event_system()
	test_realistic_scenario()

	print("\n" + "="*60)
	print("✅ ALL TESTS PASSED!")
	print("="*60 + "\n")


func test_modifier_system():
	print("📊 TEST 1: Modifier System")
	print("-" * 40)

	# Create a fake unit
	var unit = Node.new()
	unit.name = "TestArcher"

	# Test 1: Simple +5 damage
	print("\n  Test 1a: Simple flat modifier")
	var mod1 = Modifier.new()
	mod1.query_type = ModifierQuery.Type.DAMAGE
	mod1.modifier_type = Modifier.ModifierType.FLAT_ADD
	mod1.value = 5
	mod1.description = "+5 damage"

	ModifierSystem.add_modifier(unit, mod1)

	var damage = ModifierSystem.query_value(
		ModifierQuery.Type.DAMAGE,
		base_value = 10.0,
		context = {"owner": unit}
	)
	print("    Base damage: 10")
	print("    After +5 modifier: %d" % damage)
	assert(damage == 15, "Should be 15!")
	print("    ✅ PASS")

	# Test 2: Multiple modifiers (pipeline)
	print("\n  Test 1b: Multiple modifiers (pipeline)")
	var mod2 = Modifier.new()
	mod2.query_type = ModifierQuery.Type.DAMAGE
	mod2.modifier_type = Modifier.ModifierType.PERCENT_ADD
	mod2.value = 20
	mod2.description = "+20% damage"
	ModifierSystem.add_modifier(unit, mod2)

	var mod3 = Modifier.new()
	mod3.query_type = ModifierQuery.Type.DAMAGE
	mod3.modifier_type = Modifier.ModifierType.FLAT_MULTIPLY
	mod3.value = 2.0
	mod3.description = "x2 damage"
	ModifierSystem.add_modifier(unit, mod3)

	damage = ModifierSystem.query_value(
		ModifierQuery.Type.DAMAGE,
		base_value = 10.0,
		context = {"owner": unit}
	)
	# Pipeline: 10 + 5 = 15, 15 + (10*0.2) = 17, 17 * 2 = 34
	print("    Base: 10")
	print("    +5 flat = 15")
	print("    +20%% of base (10*0.2=2) = 17")
	print("    x2 multiply = 34")
	print("    Final damage: %d" % damage)
	assert(damage == 34, "Should be 34!")
	print("    ✅ PASS")

	# Test 3: Conditional modifier (fire damage only)
	print("\n  Test 1c: Conditional modifier (fire only)")
	ModifierSystem.clear_modifiers(unit)

	var fire_mod = Modifier.new()
	fire_mod.query_type = ModifierQuery.Type.DAMAGE
	fire_mod.modifier_type = Modifier.ModifierType.FLAT_ADD
	fire_mod.value = 10
	fire_mod.description = "+10 damage to fire"
	fire_mod.condition = func(ctx):
		return ctx.get("element", "") == "fire"

	ModifierSystem.add_modifier(unit, fire_mod)

	# Physical damage - modifier doesn't apply
	var physical_dmg = ModifierSystem.query_value(
		ModifierQuery.Type.DAMAGE,
		base_value = 20.0,
		context = {"owner": unit, "element": "physical"}
	)
	print("    Physical damage: %d (no modifier)" % physical_dmg)
	assert(physical_dmg == 20, "Physical should be 20")

	# Fire damage - modifier applies!
	var fire_dmg = ModifierSystem.query_value(
		ModifierQuery.Type.DAMAGE,
		base_value = 20.0,
		context = {"owner": unit, "element": "fire"}
	)
	print("    Fire damage: %d (with +10 modifier)" % fire_dmg)
	assert(fire_dmg == 30, "Fire should be 30")
	print("    ✅ PASS")

	# Test 4: Range modifier (like a relic would do!)
	print("\n  Test 1d: Range modifier (relic simulation)")
	ModifierSystem.clear_modifiers(unit)

	var range_mod = Modifier.new()
	range_mod.query_type = ModifierQuery.Type.ABILITY_RANGE
	range_mod.modifier_type = Modifier.ModifierType.FLAT_ADD
	range_mod.value = 1
	range_mod.description = "+1 range to all abilities"
	ModifierSystem.add_modifier(unit, range_mod)

	var base_range = 6
	var effective_range = ModifierSystem.query_value(
		ModifierQuery.Type.ABILITY_RANGE,
		base_value = float(base_range),
		context = {"owner": unit}
	)
	print("    Base range: %d" % base_range)
	print("    With relic: %d" % effective_range)
	assert(effective_range == 7, "Range should be 7")
	print("    ✅ PASS - This is how relics will work!")

	ModifierSystem.clear_modifiers(unit)
	unit.queue_free()

	print("\n✅ Modifier System: ALL TESTS PASSED\n")


func test_event_system():
	print("📡 TEST 2: Event System")
	print("-" * 40)

	# Test typed events
	print("\n  Test 2a: Create typed events")
	var unit = Node.new()
	unit.name = "TestUnit"

	var damage_event = DamageEvent.new(null, unit, 25, 0)
	print("    Created DamageEvent: %d damage" % damage_event.base_damage)
	assert(damage_event.base_damage == 25)
	print("    ✅ PASS")

	# Test event modification
	print("\n  Test 2b: Modify events")
	damage_event.modify_damage(5)
	print("    Base: 25, Modified: %d" % damage_event.final_damage)
	assert(damage_event.final_damage == 30)
	damage_event.multiply_damage(2.0)
	print("    After x2 multiplier: %d" % damage_event.final_damage)
	assert(damage_event.final_damage == 60)
	print("    ✅ PASS")

	# Test event cancellation
	print("\n  Test 2c: Event cancellation")
	var ability_event = AbilityEvent.new(unit, null, Vector2(5, 5))
	print("    Event cancelled? %s" % ability_event.is_cancelled())
	assert(not ability_event.is_cancelled())
	ability_event.cancel()
	print("    After cancel(): %s" % ability_event.is_cancelled())
	assert(ability_event.is_cancelled())
	print("    ✅ PASS")

	# Test event listener (simulation)
	print("\n  Test 2d: Event listener simulation")
	var listener_triggered = false

	EventBus.before_damage_applied.connect(func(event):
		listener_triggered = true
		print("    🔔 Listener triggered! Damage: %d" % event.final_damage)
		# In a real relic, we'd modify the event here
		event.modify_damage(10)
		print("    🔔 Listener added +10 damage! New: %d" % event.final_damage)
	)

	var test_event = DamageEvent.new(null, unit, 50, 0)
	EventBus.before_damage_applied.emit(test_event)

	assert(listener_triggered, "Listener should have been triggered")
	assert(test_event.final_damage == 60, "Listener should have added 10")
	print("    ✅ PASS - This is how relics will react to events!")

	unit.queue_free()

	print("\n✅ Event System: ALL TESTS PASSED\n")


func test_realistic_scenario():
	print("🎮 TEST 3: Realistic Game Scenario")
	print("-" * 40)
	print("\n  Scenario: Archer with 'Fire Mastery' relic")
	print("  - Base damage: 20")
	print("  - Relic: +5 damage to fire abilities")
	print("  - Relic: Fire abilities apply burn")

	var archer = Node.new()
	archer.name = "FireArcher"

	# Relic 1: +5 damage to fire abilities
	var fire_bonus = Modifier.new()
	fire_bonus.query_type = ModifierQuery.Type.DAMAGE
	fire_bonus.modifier_type = Modifier.ModifierType.FLAT_ADD
	fire_bonus.value = 5
	fire_bonus.description = "Fire Mastery: +5 fire damage"
	fire_bonus.condition = func(ctx):
		var tags = ctx.get("ability_tags", [])
		return "fire" in tags
	ModifierSystem.add_modifier(archer, fire_bonus)

	# Test physical arrow (no modifier)
	print("\n  Testing physical arrow:")
	var physical_dmg = ModifierSystem.query_value(
		ModifierQuery.Type.DAMAGE,
		base_value = 20.0,
		context = {"owner": archer, "ability_tags": ["ranged", "physical"]}
	)
	print("    Damage: %d (base, no relic bonus)" % physical_dmg)
	assert(physical_dmg == 20)

	# Test fire arrow (with modifier!)
	print("\n  Testing fire arrow:")
	var fire_dmg = ModifierSystem.query_value(
		ModifierQuery.Type.DAMAGE,
		base_value = 20.0,
		context = {"owner": archer, "ability_tags": ["ranged", "fire"]}
	)
	print("    Damage: %d (base + relic bonus!)" % fire_dmg)
	assert(fire_dmg == 25)
	print("    🔥 +5 fire damage from relic!")

	# Relic 2: Fire abilities apply burn (via event listener)
	print("\n  Testing burn-on-hit trigger:")
	var burn_triggered = false

	EventBus.after_damage_applied.connect(func(event):
		var tags = event.context.get("ability_tags", [])
		if "fire" in tags:
			burn_triggered = true
			print("    🔥 Burn applied! (Relic triggered)")
	)

	var fire_event = DamageEvent.new(archer, null, 25, 0)
	fire_event.context["ability_tags"] = ["ranged", "fire"]
	EventBus.after_damage_applied.emit(fire_event)

	assert(burn_triggered, "Burn should have been triggered")

	# Test range modifier
	print("\n  Testing range modifier:")
	var range_bonus = Modifier.new()
	range_bonus.query_type = ModifierQuery.Type.ABILITY_RANGE
	range_bonus.modifier_type = Modifier.ModifierType.FLAT_ADD
	range_bonus.value = 2
	range_bonus.description = "+2 range to fire abilities"
	range_bonus.condition = func(ctx):
		var tags = ctx.get("ability_tags", [])
		return "fire" in tags
	ModifierSystem.add_modifier(archer, range_bonus)

	var fire_arrow_range = ModifierSystem.query_value(
		ModifierQuery.Type.ABILITY_RANGE,
		base_value = 6.0,
		context = {"owner": archer, "ability_tags": ["fire"]}
	)
	print("    Base range: 6")
	print("    Fire arrow range: %d" % fire_arrow_range)
	assert(fire_arrow_range == 8)
	print("    🎯 +2 range from relic!")

	ModifierSystem.clear_modifiers(archer)
	archer.queue_free()

	print("\n✅ Realistic Scenario: ALL TESTS PASSED")
	print("    This demonstrates how relics will work in the real game!")
	print("\n")

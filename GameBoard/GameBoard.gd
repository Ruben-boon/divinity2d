## Represents and manages the game board. Stores references to entities that are in each cell and
## tells whether cells are occupied or not.
## Orchestrates turn-based gameplay using TurnManager and AIBrain.
class_name GameBoard
extends Node2D

const DIRECTIONS = [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]

## Resource of type Grid.
@export var grid: Resource

## Terrain layer for map properties (walkable, obstacles, etc.)
@export var terrain_layer_path: NodePath

## Auto-targeting: Automatically cast abilities when only 1 valid target exists
@export var enable_auto_targeting: bool = true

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
var _selected_ability_button: Control = null  # Track which button is selected for visual feedback

## Managers
var turn_manager: TurnManager
var ai_brain: AIBrain
var combat_system: CombatSystem
var intent_manager: IntentManager
var intent_visualizer: IntentVisualizer
var movement_overlay_manager: MovementOverlayManager
var collision_system: CollisionSystem

@onready var _unit_overlay: UnitOverlay = $UnitOverlay
@onready var _unit_path: UnitPath = $UnitPath
@onready var _push_pull_preview: PushPullPreview = $PushPullPreview

## Hover cursor sprite (shows Cursor_04.png on hovered tile)
var _hover_cursor: Sprite2D = null

## Current mouse position in grid coordinates
var _current_mouse_cell: Vector2 = Vector2.ZERO

## UI references
var ability_bar: CanvasLayer

## Game camera
var game_camera: GameCamera


func _ready() -> void:
	# ===== TEST NEW ARCHITECTURE SYSTEMS =====
	# TODO: Remove after validation
	# _test_new_systems()  # Disabled to allow game to run
	# ==========================================

	# Add to group for easy access from UI
	add_to_group("gameboard")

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
	ai_brain = AIBrain.new()
	combat_system = CombatSystem.new()
	intent_manager = IntentManager.new()
	movement_overlay_manager = MovementOverlayManager.new()
	collision_system = CollisionSystem.new(grid, terrain_layer)
	add_child(turn_manager)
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

	# Create hover cursor (shows Cursor_04.png on current tile)
	_hover_cursor = Sprite2D.new()
	_hover_cursor.texture = preload("res://UI Elements/Cursors/Cursor_04.png")
	_hover_cursor.centered = true
	_hover_cursor.scale = Vector2(0.64062494, 0.64062494)  # Match ability marker scale
	_hover_cursor.z_index = 5  # Above tiles, below units
	_hover_cursor.modulate = Color(1.0, 1.0, 1.0, 0.6)  # Slightly transparent white
	add_child(_hover_cursor)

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
		ability_bar.ability_hovered.connect(_on_ability_hovered)
		ability_bar.ability_unhovered.connect(_on_ability_unhovered)

	# Initialize game
	_reinitialize()
	_start_game()


func _unhandled_input(event: InputEvent) -> void:
	var current_unit = turn_manager.get_current_unit()

	# Handle mouse motion - update current cell
	if event is InputEventMouseMotion:
		var mouse_pos = get_global_mouse_position()
		var new_cell = grid.calculate_grid_coordinates(mouse_pos)
		if new_cell != _current_mouse_cell:
			_current_mouse_cell = new_cell
			_on_mouse_moved(new_cell)

	# Handle mouse clicks (only if UI didn't handle it)
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var mouse_pos = get_global_mouse_position()
		var clicked_cell = grid.calculate_grid_coordinates(mouse_pos)
		_on_mouse_clicked(clicked_cell)
		get_viewport().set_input_as_handled()
		return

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


# Cursor system removed - using default system cursor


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


## Get all units for game state construction (used by custom intent abilities)
func get_all_units() -> Array:
	return _units.values()


## Returns an array of cells a given unit can walk using pathfinding (accurate, not flood-fill).
## For PlayerUnit: Movement is limited by BOTH move_range and remaining action points (1 AP per cell).
## For EnemyUnit: Movement is limited by move_range only.
func get_walkable_cells(unit: Unit) -> Array:
	print("[GameBoard] Calculating walkable cells for %s" % unit.unit_name)
	print("  Status effects: %d" % unit.status_effects.size())
	for effect in unit.status_effects:
		print("    - %s (duration: %d, prevents_movement: %s)" % [effect.effect_name, effect.duration, effect.prevents_movement])

	# Use get_effective_move_range() to account for status effects (rooted, etc.)
	var effective_range = unit.get_effective_move_range()
	print("  Base move_range: %d" % unit.move_range)
	print("  Effective range (after status effects): %d" % effective_range)

	var max_movement: int
	if unit is PlayerUnit:
		# Can only move as far as remaining AP allows (1 AP per cell)
		max_movement = min(effective_range, unit.current_action_points)
		print("  Player unit - AP limited: min(%d, %d) = %d" % [effective_range, unit.current_action_points, max_movement])
	else:
		# Enemies use full effective range (no AP system)
		max_movement = effective_range
		print("  Enemy unit - using effective range: %d" % max_movement)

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

	# STEP 6: Emit movement events
	# IMPORTANT: Always emit unit_moved for ALL movement types (for IntentManager and other systems)
	var movement_type_enum = _string_to_movement_type(movement_type)
	var path = PackedVector2Array([from_cell, collision.final_position])
	EventBus.emit_signal("unit_moved", unit, from_cell, collision.final_position, movement_type_enum, path)

	# Also emit specific movement type signals (for legacy compatibility)
	match movement_type:
		"push":
			EventBus.emit_signal("unit_pushed", null, unit, collision.final_position, 1)
		"pull":
			EventBus.emit_signal("unit_pulled", null, unit, collision.final_position)
		"teleport":
			EventBus.emit_signal("unit_teleported", unit, from_cell, collision.final_position)
		"charge":
			pass  # Charge signals handled by caller

	# Always emit tile events (using new typed events)
	var exit_event = MovementEvent.new(unit, from_cell, collision.final_position, movement_type_enum)
	EventBus.tile_exited.emit(exit_event)
	var enter_event = MovementEvent.new(unit, from_cell, collision.final_position, movement_type_enum)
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

	# Start first turn (without ending it)
	turn_manager.start_first_turn()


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
	print("[GameBoard._on_turn_started] CALLED for ", unit.unit_name, " (", unit.team, ")")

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
		# Enemy turn - execute AI after brief delay for clarity
		await get_tree().create_timer(0.5).timeout
		# USE NEW AI SYSTEM
		await _execute_ai_turn(unit as EnemyUnit)

	print("[GameBoard._on_turn_started] FINISHED for ", unit.unit_name)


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



## ============================================================================
## AI SYSTEM - Execute AI turn using AIBrain
## ============================================================================
func _execute_ai_turn(enemy: EnemyUnit) -> void:
	# Safety check
	if turn_manager.get_current_unit() != enemy:
		print("[AI] ABORT: %s is no longer the current unit!" % enemy.unit_name)
		return

	# Validate enemy has movement pattern
	if not enemy.movement_pattern:
		print("❌ [AI] ERROR: %s has no movement_pattern assigned!" % enemy.unit_name)
		print("   → Assign a MovementPattern resource in the Inspector!")
		print("   → Using ChasePattern.tres, MaxRangePattern.tres, or MediumProjectilePattern.tres")
		print("   → Skipping turn...")
		turn_manager.advance_turn()
		return

	# 1. RESET ACTION BUDGET FIRST
	enemy.reset_action_budget()
	print("[AI] %s starts turn with %d action(s)" % [enemy.unit_name, enemy.action_budget])

	# 2. EXECUTE STORED INTENT (costs 1 AP)
	var game_state = GameState.new(_units.values(), grid, turn_manager.round_number)
	if intent_manager.has_intent(enemy):
		print("[AI] %s executes intent (costs 1 AP)!" % enemy.unit_name)
		await intent_manager.execute_intent(enemy, game_state)
		enemy.consume_action(1)  # Intent execution costs 1 AP
		print("[AI] %s has %d action(s) remaining after intent" % [enemy.unit_name, enemy.remaining_actions])
		await get_tree().create_timer(0.3).timeout  # Brief delay after attack animation

	# Safety check: Verify unit is still the current unit after intent execution
	if turn_manager.get_current_unit() != enemy:
		print("[AI] ABORT: %s is no longer the current unit after intent!" % enemy.unit_name)
		return

	# 3. ACTION EXECUTION PHASE - Execute actions in sequence
	# Build fresh game state (units may have died from intent execution)
	game_state = GameState.new(_units.values(), grid, turn_manager.round_number)

	# Calculate walkable cells
	var walkable_cells = get_walkable_cells(enemy)

	# Decide all actions for this turn (use remaining_actions, not action_budget)
	var actions = ai_brain.decide_turn(enemy, game_state, walkable_cells)

	# Execute actions in sequence (telegraphed abilities will create intents here)
	for action in actions:
		# Safety check before each action
		if turn_manager.get_current_unit() != enemy:
			print("[AI] ABORT: %s died during action execution!" % enemy.unit_name)
			return

		await _execute_ai_action(action, enemy, game_state)

	# 4. HANDLE STUNNED/DISABLED UNITS
	# If unit cannot act next turn (stunned/frozen), clear any existing intent
	if not enemy.can_act():
		if intent_manager.has_intent(enemy):
			intent_manager.cancel_intent(enemy)
			print("[AI] %s is stunned - intent cleared" % enemy.unit_name)

	# Advance turn
	print("[AI] %s finished turn (%d/%d actions used)" % [
		enemy.unit_name,
		enemy.action_budget - enemy.remaining_actions,
		enemy.action_budget
	])
	turn_manager.advance_turn()


## Execute a single AI action
func _execute_ai_action(action: AIAction, actor: EnemyUnit, game_state: GameState) -> void:
	print("[AI_Execute] %s: %s (cost: %d AP)" % [actor.unit_name, action.get_description(), action.cost])

	match action.type:
		AIAction.Type.MOVE:
			# Pure movement action
			if action.move_to_cell != Vector2.INF and action.move_to_cell != actor.cell:
				var walkable = get_walkable_cells(actor)
				await _execute_move(actor, action.move_to_cell, walkable)
				actor.consume_action(action.cost)  # Consume action points
				await get_tree().create_timer(0.3).timeout

		AIAction.Type.BASIC_ATTACK:
			# Move first if needed
			if action.requires_movement():
				var walkable = get_walkable_cells(actor)
				await _execute_move(actor, action.move_to_cell, walkable)
				await get_tree().create_timer(0.2).timeout

			# Execute basic attack
			if action.basic_attack and action.target_cell != Vector2.INF:
				# Rebuild game state after movement
				game_state = GameState.new(_units.values(), grid, turn_manager.round_number)

				# Play attack animation
				await actor.play_attack(action.target_cell)

				# Execute attack
				await action.basic_attack.execute(actor, action.target_cell, game_state)
				actor.consume_action(action.cost)  # Consume action points
				await get_tree().create_timer(0.3).timeout

		AIAction.Type.ABILITY:
			# Move first if needed
			if action.requires_movement():
				var walkable = get_walkable_cells(actor)
				await _execute_move(actor, action.move_to_cell, walkable)
				await get_tree().create_timer(0.2).timeout

			# Execute ability
			if action.ability and action.target_cell != Vector2.INF:
				# Rebuild game state after movement
				game_state = GameState.new(_units.values(), grid, turn_manager.round_number)

				# Check if this is a telegraphed ability (creates intent)
				if action.ability.execution_type == Ability.ExecutionType.MOVEMENT_REPLACEMENT:
					# This is a telegraphed ability - create intent instead of executing
					print("[AI] %s sets up telegraphed ability: %s (costs %d AP)" % [
						actor.unit_name, action.ability.ability_name, action.cost
					])

					# Create intent for this ability
					var intent = null
					if action.ability.has_method("create_intent_for_target") and action.ability.uses_custom_intent():
						# Ability has custom intent creation (MeleeIntent, RangedProjectileIntent)
						intent = action.ability.create_intent_for_target(actor, action.target_cell, self)
					else:
						# Standard AbilityIntent
						intent = AbilityIntent.new(actor, action.ability, action.ability_index, action.target_cell, self)

					if intent:
						intent_manager.register_intent(actor, intent)
						print("[AI] Intent registered: %s at %s" % [action.ability.ability_name, action.target_cell])

					# Set cooldown (ability is used even though it creates intent)
					if action.ability_index >= 0:
						actor.set_ability_cooldown(action.ability_index)

					# Consume action points for setting up the intent
					actor.consume_action(action.cost)
				else:
					# Instant ability - execute immediately
					await action.ability.execute(actor, action.target_cell, self)

					# Set cooldown
					if action.ability_index >= 0:
						actor.set_ability_cooldown(action.ability_index)

					# Consume action points
					actor.consume_action(action.cost)

				await get_tree().create_timer(0.3).timeout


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
	EventBus.emit_signal("unit_moved", unit, from_cell, target_cell, movement_type, _unit_path.current_path)
	var movement_type_enum = _string_to_movement_type("walk")  # This function always uses voluntary movement
	var exit_event = MovementEvent.new(unit, from_cell, target_cell, movement_type_enum)
	EventBus.tile_exited.emit(exit_event)
	var enter_event = MovementEvent.new(unit, from_cell, target_cell, movement_type_enum)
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
func _on_mouse_clicked(cell: Vector2) -> void:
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
		await intent_manager._check_opportunity_attacks(current_unit, from_cell, cell, _unit_path.current_path)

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
func _on_mouse_moved(new_cell: Vector2) -> void:
	var current_unit = turn_manager.get_current_unit()

	# Update hover cursor position
	if _hover_cursor and grid.is_within_bounds(new_cell):
		_hover_cursor.position = grid.calculate_map_position(new_cell)

	# Handle ability targeting AoE preview
	if _is_targeting_ability and _selected_ability:
		_update_ability_aoe_preview(new_cell)
		# Update cursor for ability targeting (handled in _update_ability_aoe_preview)
		return

	if current_unit and current_unit.is_selected:
		# Only show path preview if unit hasn't moved yet
		if not _has_moved_this_turn:
			_unit_path.draw(current_unit.cell, new_cell)

			# DANGER INDICATORS: Show opportunity attack warnings on path preview (ONLY for player units)
			if current_unit.team == Unit.Team.PLAYER and new_cell in _walkable_cells:
				# Calculate danger tiles for this path
				var danger_tiles = intent_manager.calculate_opportunity_damage(
					current_unit,
					current_unit.cell,
					new_cell,
					_unit_path.current_path
				)

				# Show danger indicators if any exist
				if not danger_tiles.is_empty():
					_unit_overlay.draw_danger_indicators(danger_tiles)
				else:
					# Clear danger indicators if path is safe
					_unit_overlay._hide_all_danger_indicators()
			else:
				# Not a valid cell or not player unit - clear danger indicators
				_unit_overlay._hide_all_danger_indicators()

		# Show AP cost label for hovered cell
		_unit_overlay.show_label_at(new_cell)

		# Cursor state is now default system cursor (no custom cursor changes)
	else:
		# No unit selected - clear danger indicators
		_unit_overlay._hide_all_danger_indicators()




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

	# If already targeting a different ability, clear previous state
	if _is_targeting_ability and _selected_ability != ability:
		print("[Ability] Switching from ", _selected_ability.ability_name, " to ", ability.ability_name)
		_ability_aoe_preview.clear()

	# Get valid target cells (filters by range, line of sight, team, conditions, etc.)
	var valid_targets = ability.get_valid_targets(current_unit, game_state)

	# AUTO-TARGETING: If only 1 valid target exists, cast immediately
	# Example: 3 enemies in range, but only 1 is attackable (others blocked) → auto-cast
	# Example: 1 enemy in range, all conditions met → auto-cast
	# Example: Self-buff ability (only self is valid target) → auto-cast
	if enable_auto_targeting and valid_targets.size() == 1:
		print("[Ability] Auto-targeting: Only 1 valid target found - casting ", ability.ability_name, " on ", valid_targets[0])
		# Mark button as selected for visual feedback during casting
		if ability_bar:
			ability_bar.set_ability_selected(ability, true)
		await _execute_ability(current_unit, ability, valid_targets[0])
		# Clear selection after casting
		if ability_bar:
			ability_bar.clear_selections()
		return

	# Enter ability targeting mode (manual targeting)
	_selected_ability = ability
	_is_targeting_ability = true
	_ability_valid_targets = valid_targets

	# Mark the ability button as selected for visual feedback
	if ability_bar:
		ability_bar.set_ability_selected(ability, true)

	# Clear movement overlay and danger indicators, show ability range (white) with target markers
	_unit_path.stop()
	_unit_overlay._hide_all_danger_indicators()

	# Get effective range (considering relic modifiers)
	var effective_range = ability._get_effective_range(current_unit)
	var effective_min_range = ability._get_effective_min_range(current_unit)

	# Show white range circle with red/blue target markers (donut shape if min_range > 0)
	movement_overlay_manager.show_ability_range_with_targets(current_unit.cell, effective_range, _ability_valid_targets, game_state, effective_min_range)

	print("[Ability] Targeting ", ability.ability_name, " - Range: ", effective_range, ", ", _ability_valid_targets.size(), " valid targets")


## Called when player hovers over an ability button - shows range preview (but doesn't enter targeting mode)
func _on_ability_hovered(ability: Ability) -> void:
	var current_unit = turn_manager.get_current_unit()

	if not current_unit or current_unit.team != Unit.Team.PLAYER:
		return

	# Don't show hover preview if already in targeting mode (clicked an ability)
	if _is_targeting_ability:
		return

	# Skip preview for GustAbility - too many possible targets (any tile)
	# Preview will show when hovering specific tiles instead
	if ability.get("push_type") == "gust":
		print("[AbilityHover] Skipping preview for GustAbility - too many options")
		return

	# Build game state
	var game_state = GameState.new(get_all_units(), grid, turn_manager.round_number)

	# Get valid target cells and effective range
	# Note: Show preview even if ability can't be used (on cooldown, not enough AP, etc.)
	# This helps players understand the ability's range/targets at all times
	var valid_targets = ability.get_valid_targets(current_unit, game_state)
	var effective_range = ability._get_effective_range(current_unit)
	var effective_min_range = ability._get_effective_min_range(current_unit)

	# Show white range circle with red/blue target markers (donut shape if min_range > 0)
	movement_overlay_manager.show_ability_range_with_targets(current_unit.cell, effective_range, valid_targets, game_state, effective_min_range)

	# Show push/pull arrows on all valid targets (if ability has push/pull)
	var push_pull_info = _get_push_pull_info(ability)
	if not push_pull_info.is_empty():
		print("[AbilityHover] Showing push/pull preview for all ", valid_targets.size(), " targets")
		_show_push_pull_for_all_targets(ability, current_unit.cell, valid_targets, push_pull_info, game_state)


## Called when player stops hovering over an ability button - clears range preview
func _on_ability_unhovered(ability: Ability) -> void:
	# Don't clear if we're in targeting mode (user clicked an ability)
	if _is_targeting_ability:
		return

	# Clear push/pull arrows
	_push_pull_preview.clear_preview()

	var current_unit = turn_manager.get_current_unit()
	if not current_unit or current_unit.team != Unit.Team.PLAYER:
		return

	# Restore movement overlay if unit still selected AND hasn't moved yet
	if current_unit.is_selected and not _has_moved_this_turn:
		# Recalculate walkable cells and show movement overlay
		# Note: get_walkable_cells automatically shows the overlay for player units
		_walkable_cells = get_walkable_cells(current_unit)
		if not _walkable_cells.is_empty():
			_unit_path.initialize(_walkable_cells)
	else:
		# Clear the overlay completely
		movement_overlay_manager.clear()
		_unit_path.stop()


## Cancels ability targeting mode and returns to normal unit control.
func _cancel_ability_targeting() -> void:
	if not _is_targeting_ability:
		return

	print("[Ability] Cancelled targeting")

	_is_targeting_ability = false
	_selected_ability = null
	_ability_valid_targets.clear()

	# Clear ability button selection
	if ability_bar:
		ability_bar.clear_selections()
	_ability_aoe_preview.clear()
	_push_pull_preview.clear_preview()

	# Restore movement overlay if unit still selected AND hasn't moved yet
	var current_unit = turn_manager.get_current_unit()
	if current_unit and current_unit.is_selected:
		# Only show movement overlay if player hasn't moved yet
		if not _has_moved_this_turn:
			# Recalculate walkable cells and show overlay
			_walkable_cells = get_walkable_cells(current_unit)
			if not _walkable_cells.is_empty():
				_unit_path.initialize(_walkable_cells)
			print("[Ability] Movement overlay restored - ", _walkable_cells.size(), " walkable cells")
		else:
			# Already moved this turn, just clear the overlay
			movement_overlay_manager.clear()
			_unit_path.stop()
			_walkable_cells.clear()
			print("[Ability] Already moved this turn - no movement available")
	else:
		# Unit not selected, clear everything
		movement_overlay_manager.clear()
		_unit_path.stop()
		_walkable_cells.clear()


## Updates the AoE preview when cursor moves over valid targets.
func _update_ability_aoe_preview(target_cell: Vector2) -> void:
	if not _selected_ability:
		return

	var current_unit = turn_manager.get_current_unit()
	if not current_unit:
		return

	# Get effective range for the white overlay
	var effective_range = _selected_ability._get_effective_range(current_unit)

	# Clear previous AoE preview
	_ability_aoe_preview.clear()

	# Build game state for unit checks
	var game_state = GameState.new(get_all_units(), grid, turn_manager.round_number)

	# If hovering over valid target, show AoE preview with range and target markers
	if target_cell in _ability_valid_targets:
		_ability_aoe_preview = _selected_ability.get_affected_cells(target_cell, current_unit.cell, game_state)

		# Show AoE preview with range circle (white) and target markers
		movement_overlay_manager.show_aoe_preview_with_range(current_unit.cell, effective_range, _ability_valid_targets, _ability_aoe_preview, game_state)
	else:
		# Not hovering valid target, just show range (white) with target markers
		movement_overlay_manager.show_ability_range_with_targets(current_unit.cell, effective_range, _ability_valid_targets, game_state)

	# Show target marker at hovered cell (if there's a unit there)
	_unit_overlay.show_marker_at(target_cell)

	# Show push/pull arrows if ability has push/pull effects and hovering a unit
	_update_push_pull_preview(target_cell, current_unit.cell, game_state)


## Updates push/pull arrow preview for abilities that push or pull units.
## Only shows when hovering over a valid target unit.
func _update_push_pull_preview(target_cell: Vector2, caster_cell: Vector2, game_state: GameState) -> void:
	if not _selected_ability:
		_push_pull_preview.clear_preview()
		return

	# Only show if hovering over a VALID target cell
	if target_cell not in _ability_valid_targets:
		_push_pull_preview.clear_preview()
		return

	print("[PushPullPreview] Checking ability: ", _selected_ability.ability_name)

	# Check if ability has push/pull effects
	var push_pull_info = _get_push_pull_info(_selected_ability)
	print("[PushPullPreview] Push/pull info: ", push_pull_info)

	if push_pull_info.is_empty():
		print("[PushPullPreview] No push/pull effects found")
		_push_pull_preview.clear_preview()
		return

	# Calculate push/pull paths
	var results = _calculate_push_pull_paths(
		_selected_ability,
		caster_cell,
		target_cell,
		push_pull_info,
		game_state
	)

	print("[PushPullPreview] Calculated ", results.size(), " results")

	# Draw arrows on the paths
	_push_pull_preview.clear_preview()

	for i in range(results.size()):
		var result = results[i]
		var path = result["path"]
		var direction = result["direction"]
		var is_pull = result["is_pull"]

		print("[PushPullPreview] Result ", i, ": path=", path, " direction=", direction, " is_pull=", is_pull)
		if not path.is_empty():
			print("[PushPullPreview] Drawing arrows with direction: ", direction, ", is_pull: ", is_pull)
			_push_pull_preview.draw_push_pull_path(path, direction, is_pull)


## Detects if an ability has push or pull effects.
## Returns Dictionary with "type" ("push" or "pull") and "distance" (int), or empty dict if none.
func _get_push_pull_info(ability: Ability) -> Dictionary:
	# Check for GustAbility (special case: pushes from center, not from caster)
	if ability.get("push_type") == "gust":
		print("\n[GUST-PREVIEW] Detected GustAbility")
		print("[GUST-PREVIEW] Push distance: %d" % ability.get("push_distance"))
		return {"type": "gust", "distance": ability.get("push_distance")}

	# Check for custom abilities with push_distance or pull_distance properties
	var push_dist = ability.get("push_distance")
	print("[PushPullInfo] Checking push_distance: ", push_dist)
	if push_dist != null and push_dist > 0:
		print("[PushPullInfo] Found push_distance: ", push_dist)
		return {"type": "push", "distance": push_dist}

	var pull_dist = ability.get("pull_distance")
	print("[PushPullInfo] Checking pull_distance: ", pull_dist)
	if pull_dist != null and pull_dist > 0:
		print("[PushPullInfo] Found pull_distance: ", pull_dist)
		return {"type": "pull", "distance": pull_dist}

	# Check for MoveEffect with PUSH_AWAY or PULL_TOWARD
	print("[PushPullInfo] Checking effects array (", ability.effects.size(), " effects)")
	for effect in ability.effects:
		print("[PushPullInfo] Effect type: ", effect.get_class())
		if effect is MoveEffect:
			print("[PushPullInfo] Found MoveEffect with move_type: ", effect.move_type)
			# MoveType enum: 4 = PUSH_AWAY, 5 = PULL_TOWARD
			if effect.move_type == 4:  # PUSH_AWAY
				print("[PushPullInfo] Found PUSH_AWAY with distance: ", effect.distance)
				return {"type": "push", "distance": effect.distance}
			elif effect.move_type == 5:  # PULL_TOWARD
				print("[PushPullInfo] Found PULL_TOWARD with distance: ", effect.distance)
				return {"type": "pull", "distance": effect.distance}

	# Check for PushEffect (legacy)
	for effect in ability.effects:
		if effect is PushEffect:
			print("[PushPullInfo] Found PushEffect with distance: ", effect.push_distance)
			return {"type": "push", "distance": effect.push_distance}

	print("[PushPullInfo] No push/pull effects found")
	return {}


## Calculates the push/pull paths for affected units.
## Returns Array of Dictionaries with "path", "direction", and "is_pull" keys.
func _calculate_push_pull_paths(
	ability: Ability,
	caster_cell: Vector2,
	target_cell: Vector2,
	push_pull_info: Dictionary,
	game_state: GameState
) -> Array:
	var results = []
	var distance = push_pull_info["distance"]
	var is_pull = push_pull_info["type"] == "pull"
	var is_gust = push_pull_info["type"] == "gust"

	print("[CalcPaths] Distance: ", distance, ", Type: ", push_pull_info["type"])
	print("[CalcPaths] Caster at: ", caster_cell, ", Target at: ", target_cell)

	# Get affected cells (targets of the ability)
	var affected_cells = ability.get_affected_cells(target_cell, caster_cell, game_state)
	print("[CalcPaths] Affected cells: ", affected_cells)

	for cell in affected_cells:
		var unit = game_state.get_unit_at(cell)
		if not unit:
			print("[CalcPaths] No unit at ", cell, ", skipping")
			continue

		# Skip the caster - they shouldn't be pushed/pulled by their own ability
		if unit.cell == caster_cell:
			print("[CalcPaths] Skipping caster unit at ", cell)
			continue

		print("[CalcPaths] Unit '", unit.unit_name, "' at ", cell)

		# Calculate direction
		var direction: Vector2
		if is_gust:
			# Gust: push away from TARGET cell (center), not from caster
			print("[GUST-PREVIEW] Calculating gust push direction")
			print("[GUST-PREVIEW]   Center (target): %s" % [target_cell])
			print("[GUST-PREVIEW]   Unit pos: %s" % [unit.cell])
			direction = CollisionSystem.get_push_direction(target_cell, unit.cell)
			print("[GUST-PREVIEW]   Push direction: %s" % [direction])
		elif is_pull:
			# Pull: direction to move target TOWARD caster (same param order as push)
			direction = CollisionSystem.get_pull_direction(caster_cell, unit.cell)
		else:
			# Push: direction to move target AWAY from caster
			direction = CollisionSystem.get_push_direction(caster_cell, unit.cell)

		print("[CalcPaths] Direction: ", direction)

		# For pull effects, check if target is adjacent to caster
		# If adjacent, limit pull distance to 1 (can't pull through caster)
		var actual_distance = distance
		if is_pull:
			var manhattan_distance = abs(unit.cell.x - caster_cell.x) + abs(unit.cell.y - caster_cell.y)
			if manhattan_distance == 1:
				actual_distance = 1
				print("[CalcPaths] Unit is adjacent to caster, limiting pull distance to 1")

		# Build path from current position to destination
		var path = []
		for i in range(1, actual_distance + 1):
			var step_cell = unit.cell + (direction * i)
			print("[CalcPaths] Step ", i, ": ", step_cell)
			# Check if within bounds
			if not grid.is_within_bounds(step_cell):
				print("[CalcPaths] Out of bounds, stopping")
				break
			path.append(step_cell)

		print("[CalcPaths] Final path: ", path)

		if not path.is_empty():
			results.append({
				"path": path,
				"direction": direction,
				"is_pull": is_pull
			})

	print("[CalcPaths] Total results: ", results.size())
	return results


## Returns the direction vector for push/pull.
func _get_push_pull_direction(caster_cell: Vector2, target_cell: Vector2, effect_type: String) -> Vector2:
	if effect_type == "pull":
		return CollisionSystem.get_pull_direction(caster_cell, target_cell)
	else:  # "push"
		return CollisionSystem.get_push_direction(caster_cell, target_cell)


## Shows push/pull arrows for all valid targets when hovering an ability icon
func _show_push_pull_for_all_targets(
	ability: Ability,
	caster_cell: Vector2,
	valid_targets: Array,
	push_pull_info: Dictionary,
	game_state: GameState
) -> void:
	_push_pull_preview.clear_preview()

	# Calculate paths for all targets
	for target_cell in valid_targets:
		var results = _calculate_push_pull_paths(
			ability,
			caster_cell,
			target_cell,
			push_pull_info,
			game_state
		)

		# Draw arrows for each result
		for result in results:
			var path = result["path"]
			var direction = result["direction"]
			var is_pull = result["is_pull"]

			if not path.is_empty():
				_push_pull_preview.draw_push_pull_path(path, direction, is_pull)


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


## Helper: Converts string movement type to MovementType.Type enum
func _string_to_movement_type(movement_type: String) -> int:
	match movement_type:
		"push", "pull":
			return 1  # MovementType.Type.FORCED
		"teleport":
			return 2  # MovementType.Type.TELEPORT
		"charge":
			return 3  # MovementType.Type.ABILITY
		_:  # "walk" or any other
			return 0  # MovementType.Type.VOLUNTARY


## Helper: Finds player units that were just CC'd (rooted, stunned, etc.) by this enemy.
## These are high-priority targets for follow-up attacks!
func _find_recently_ccd_target(enemy: Unit, game_state: GameState) -> Unit:
	# Look for player units with fresh CC effects (duration near max)
	var best_target: Unit = null
	var best_score = -1.0

	for player in game_state.player_units:
		if not player.is_alive():
			continue

		# Check if player has CC effects
		var has_fresh_cc = false
		for effect in player.status_effects:
			# Consider rooted, stunned, or other movement-preventing effects
			if effect.prevents_movement or effect.prevents_action:
				# Consider it fresh if duration is 1 or more (was just applied)
				# Most CC effects last 1-3 turns, so any CC is worth following up on
				if effect.duration >= 1:
					has_fresh_cc = true
					break

		if has_fresh_cc:
			# Score based on distance and health
			var distance = game_state.get_distance(enemy.cell, player.cell)
			var health_ratio = float(player.current_health) / float(player.max_health)
			var score = 100.0 - distance * 5.0 - health_ratio * 20.0  # Prefer close, low-HP targets

			if score > best_score:
				best_score = score
				best_target = player

	return best_target

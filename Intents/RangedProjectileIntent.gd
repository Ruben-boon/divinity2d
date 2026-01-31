## Ranged projectile attack intent - physical projectile blocked by units.
## Shows a dotted line path and hits the FIRST unit in the path (friend or foe).
## Dynamically recalculates when units move.
class_name RangedProjectileIntent
extends Intent

## Reference to the visual indicator node (created by IntentVisualizer).
var visual_indicator: Node2D = null

## The initial target direction (locked at creation, doesn't change).
var target_direction: Vector2

## The calculated projectile path (cells the projectile travels through).
var projectile_path: Array[Vector2] = []

## The cell where the projectile actually hits (first blocking unit or end of range).
var actual_hit_cell: Vector2

## Reference to game state for recalculation.
var cached_game_state: GameState = null

## Preload projectile scene
const ProjectileScene = preload("res://VFX/Projectile.tscn")


## Constructor for ranged projectile intent.
func _init(p_caster: Unit, p_target_cell: Vector2, p_damage: int) -> void:
	super(p_caster, p_target_cell, p_damage)
	# Ranged projectile intents use pink color by default
	indicator_color = Color(1.0, 0.4, 0.8, 0.8)  # Semi-transparent pink

	# Lock the target direction - snap to nearest of 8 valid directions
	var raw_direction = (p_target_cell - p_caster.cell).normalized()
	target_direction = _snap_to_8_directions(raw_direction)

	# Initial path calculation happens when visualized


## Validates ranged projectile intent - target must be within range.
## NOTE: Only works with EnemyUnit (requires attack_range property).
func is_valid() -> bool:
	if not super.is_valid():
		return false

	# Only EnemyUnit has attack_range
	if not caster is EnemyUnit:
		push_error("RangedProjectileIntent requires EnemyUnit, got: " + str(caster.get_class()))
		return false

	# Check if target is within attack range
	var dx = abs(target_cell.x - caster.cell.x)
	var dy = abs(target_cell.y - caster.cell.y)
	var distance: int

	# For diagonal shots, use Chebyshev distance (max of dx, dy)
	# Pure diagonal = just count diagonal steps, not Manhattan distance
	if dx == dy and dx > 0:
		# Pure diagonal line - distance is the number of diagonal steps
		distance = dx  # or dy, they're equal
	else:
		# Straight line or mixed - use Manhattan distance
		distance = dx + dy

	return distance > 0 and distance <= caster.attack_range


## Calculates the projectile path from caster toward target direction.
## Returns the FULL path to target (for visualization), and sets actual_hit_cell to where it actually hits.
func calculate_projectile_path(game_state: GameState) -> Array[Vector2]:
	var full_path: Array[Vector2] = []

	# Get the step direction (should be one of 8 directions: ±1,0 or 0,±1 or ±1,±1)
	# Since target_direction is normalized, we need to convert it to integer steps
	var step_x = round(target_direction.x)
	var step_y = round(target_direction.y)
	var step_direction = Vector2(step_x, step_y)

	# Build path by stepping in pure direction (no Bresenham deviation)
	# Safe to access attack_range here since is_valid() ensures it's EnemyUnit
	var max_range = caster.attack_range if caster is EnemyUnit else 1
	var current_cell = caster.cell
	var first_blocking_cell: Vector2 = Vector2.ZERO

	for i in range(max_range):
		# Step to next cell
		current_cell = current_cell + step_direction

		# Check if within grid bounds
		if not game_state.grid.is_within_bounds(current_cell):
			break

		# Add to full path (for visualization)
		full_path.append(current_cell)

		# Check if this cell has a unit (blocking) - but keep building path
		if first_blocking_cell == Vector2.ZERO:  # Only record first blocking unit
			var unit_at_cell = game_state.get_unit_at(current_cell)
			if unit_at_cell:
				first_blocking_cell = current_cell

			# Check if this cell is blocking terrain (future feature)
			# if game_state.is_blocking_terrain(current_cell):
			#     first_blocking_cell = current_cell

	# Set actual hit cell
	if first_blocking_cell != Vector2.ZERO:
		# Hit the first blocking unit
		actual_hit_cell = first_blocking_cell
	elif full_path.size() > 0:
		# No blocking, hit the last cell in range
		actual_hit_cell = full_path[full_path.size() - 1]
	else:
		# No path (shouldn't happen, but fallback)
		actual_hit_cell = target_cell

	# Debug logging
	if OS.is_debug_build():
		print("[Projectile] ", caster.unit_name, " projectile path:")
		print("  From: ", caster.cell)
		print("  Direction: ", target_direction)
		print("  Step direction: ", step_direction)
		print("  Path tiles: ", full_path)
		print("  Hit cell: ", actual_hit_cell)
		if first_blocking_cell != Vector2.ZERO:
			print("  Blocked by unit at: ", first_blocking_cell)
		else:
			print("  No blocking (reached max range)")

	return full_path


## Returns the units that will be affected by this intent.
## For projectiles, this is the first unit in the path.
func get_affected_units(game_state: GameState) -> Array[Unit]:
	var result: Array[Unit] = []

	# Recalculate path to get current blocking
	projectile_path = calculate_projectile_path(game_state)

	# The unit at actual_hit_cell gets hit
	var unit_at_hit = game_state.get_unit_at(actual_hit_cell)
	if unit_at_hit:
		result.append(unit_at_hit)

	return result


## Shows the projectile intent indicator.
func visualize() -> void:
	if not is_valid():
		return

	# Get the IntentVisualizer
	var visualizer = _get_intent_visualizer()
	if visualizer:
		# Calculate initial path if we have cached game state
		if cached_game_state:
			projectile_path = calculate_projectile_path(cached_game_state)
		else:
			# Fallback: show target cell without path (will update when game state is set)
			projectile_path = []
			actual_hit_cell = target_cell

		visual_indicator = visualizer.create_projectile_indicator(
			caster.cell,
			projectile_path,
			actual_hit_cell,
			indicator_color,
			indicator_texture
		)

		# Store reference to this intent in the indicator for tooltip
		if visual_indicator:
			visual_indicator.set_meta("intent", self)


## Hides the projectile intent indicator.
func hide() -> void:
	if visual_indicator:
		visual_indicator.queue_free()
		visual_indicator = null


## Projectile intents MUST recalculate when units move.
func on_unit_moved(moved_unit: Unit, from_cell: Vector2, to_cell: Vector2) -> void:
	# Recalculate the path to see if blocking changed
	if cached_game_state:
		if OS.is_debug_build():
			print("[Projectile] Unit moved: ", moved_unit.unit_name, " from ", from_cell, " to ", to_cell)
			print("  Recalculating ", caster.unit_name, "'s projectile path...")
		_update_visualization(cached_game_state)


## Updates the visualization with new path calculation.
func _update_visualization(game_state: GameState) -> void:
	# Store old hit cell for comparison
	var old_hit_cell = actual_hit_cell

	# Recalculate path (also updates actual_hit_cell as side effect)
	var new_path = calculate_projectile_path(game_state)

	# Check if path OR hit cell changed
	var path_changed = (new_path.size() != projectile_path.size())
	if not path_changed:
		# Check if contents differ
		for i in range(new_path.size()):
			if new_path[i] != projectile_path[i]:
				path_changed = true
				break

	var hit_cell_changed = (actual_hit_cell != old_hit_cell)

	# Update visualization if anything changed
	if path_changed or hit_cell_changed:
		projectile_path = new_path

		if OS.is_debug_build():
			print("  ✓ Path/hit changed - updating visualization")
			if hit_cell_changed:
				print("    Hit cell: ", old_hit_cell, " → ", actual_hit_cell)

		# Recreate visualization
		hide()

		var visualizer = _get_intent_visualizer()
		if visualizer:
			visual_indicator = visualizer.create_projectile_indicator(
				caster.cell,
				projectile_path,
				actual_hit_cell,
				indicator_color,
				indicator_texture
			)

			if visual_indicator:
				visual_indicator.set_meta("intent", self)
	else:
		if OS.is_debug_build():
			print("  No changes - keeping existing visualization")


## Helper to get the IntentVisualizer singleton.
func _get_intent_visualizer() -> Node:
	var tree = Engine.get_main_loop() as SceneTree
	if tree:
		var root = tree.root
		# Look for IntentVisualizer in the scene tree
		return root.get_node_or_null("Main/GameBoard/IntentVisualizer")
	return null


## Returns preview info with projectile-specific details.
func get_preview_info() -> Dictionary:
	var info = super.get_preview_info()
	info["type"] = "Ranged Projectile"
	info["range"] = caster.attack_range if (caster and caster is EnemyUnit) else 0
	info["blocks_on_hit"] = true
	info["hits_allies"] = true
	info["actual_target"] = actual_hit_cell
	info["is_opportunity_strike"] = true  # Triggers when units walk INTO the path
	return info


## Snaps a direction to the nearest of 8 valid directions (4 cardinal + 4 diagonal).
func _snap_to_8_directions(direction: Vector2) -> Vector2:
	# Define the 8 valid directions
	var valid_directions = [
		Vector2(1, 0),       # Right
		Vector2(1, -1),      # Up-Right
		Vector2(0, -1),      # Up
		Vector2(-1, -1),     # Up-Left
		Vector2(-1, 0),      # Left
		Vector2(-1, 1),      # Down-Left
		Vector2(0, 1),       # Down
		Vector2(1, 1)        # Down-Right
	]

	# Normalize the diagonals
	for i in range(valid_directions.size()):
		valid_directions[i] = valid_directions[i].normalized()

	# Find the direction with smallest angle difference
	var best_direction = valid_directions[0]
	var best_dot = direction.dot(valid_directions[0])

	for valid_dir in valid_directions:
		var dot = direction.dot(valid_dir)
		if dot > best_dot:
			best_dot = dot
			best_direction = valid_dir

	return best_direction


## Executes the ranged projectile intent with projectile animation.
## Override base Intent.execute() to spawn visual projectile.
func execute(game_state: GameState):
	if not is_valid():
		if OS.is_debug_build():
			print("[RangedProjectileIntent] ", caster.unit_name, "'s intent is invalid, not executing")
		return

	# Recalculate path one final time to get current hit target
	projectile_path = calculate_projectile_path(game_state)
	var hit_units = get_affected_units(game_state)

	# Play attack animation (unit throws/shoots)
	await caster.play_attack(actual_hit_cell)

	# Hide the intent visualization before spawning projectile
	hide()

	# Spawn and animate projectile
	await _spawn_projectile()

	# Deal damage after projectile reaches target
	if hit_units.is_empty():
		# Intent executed but missed (no one at target cell)
		if OS.is_debug_build():
			print("[RangedProjectileIntent] ", caster.unit_name, " projectile misses (no target at ", actual_hit_cell, ")")
	else:
		# Intent hit one or more targets
		for unit in hit_units:
			# Roll for critical hit
			var is_crit = false
			var base_damage_value = float(damage)

			if caster.crit_chance > 0:
				var crit_roll = randi() % 100
				if crit_roll < caster.crit_chance:
					is_crit = true
					# Apply 1.5x crit multiplier
					base_damage_value *= 1.5
					if OS.is_debug_build():
						print("[RangedProjectileIntent] CRITICAL HIT! ", damage, " → ", int(base_damage_value), " damage")

			# Query damage reduction from target's perspective (defensive modifiers!)
			var target_context = {
				"owner": unit,
				"caster": caster,
				"target": unit,
				"damage_type": "physical",
				"element": "physical",
				"is_crit": is_crit
			}

			var damage_after_defense = ModifierSystem.query_value(
				ModifierQuery.Type.DAMAGE_TAKEN,
				base_damage_value,
				target_context
			)

			var final_damage = max(0, int(damage_after_defense))  # Clamp to 0 minimum

			unit.take_damage(final_damage, caster, is_crit)
			EventBus.unit_damaged.emit(unit, final_damage, caster, "physical")

			if OS.is_debug_build():
				var defense_mod_text = ""
				if abs(damage_after_defense - base_damage_value) > 0.1:
					defense_mod_text = " (%.0f → %.0f after defense modifiers)" % [base_damage_value, damage_after_defense]
					# Show relic names if target has them
					var relics = RelicManager.get_relics(unit)
					if not relics.is_empty():
						var relic_names = []
						for relic in relics:
							relic_names.append(relic.relic_name)
						defense_mod_text += " [Relics: %s]" % ", ".join(relic_names)
				print("[RangedProjectileIntent] ", caster.unit_name, " deals ", final_damage, " physical damage to ", unit.unit_name, defense_mod_text)

		if OS.is_debug_build():
			print("[RangedProjectileIntent] ", caster.unit_name, " projectile hits ", hit_units.size(), " target(s) at ", actual_hit_cell)

	# Mark as executed (even if missed)
	has_been_executed = true

	# Emit event (even if missed - hit_units might be empty)
	EventBus.intent_executed.emit(caster, self, hit_units)


## Spawns and animates the projectile sprite.
func _spawn_projectile():
	# Get grid reference from caster
	var grid = caster.grid
	if not grid:
		push_error("RangedProjectileIntent: Caster has no grid reference")
		return

	# Calculate world positions
	var start_pos = grid.calculate_map_position(caster.cell)
	var end_pos = grid.calculate_map_position(actual_hit_cell)

	# Get caster's sprite frames for projectile animation
	var sprite_frames = caster.sprite_frames
	if not sprite_frames or not sprite_frames.has_animation("projectile"):
		if OS.is_debug_build():
			print("[RangedProjectileIntent] Warning: ", caster.unit_name, " has no 'projectile' animation, skipping visual")
		return

	# Instantiate projectile
	var projectile = ProjectileScene.instantiate()

	# Add to scene tree (find GameBoard or Main node)
	var game_board = _get_game_board()
	if game_board:
		game_board.add_child(projectile)
	else:
		push_error("RangedProjectileIntent: Could not find GameBoard to spawn projectile")
		return

	# Setup projectile (straight line for projectile intent)
	projectile.setup(start_pos, end_pos, sprite_frames, Projectile.PathType.STRAIGHT)

	# Wait for projectile to reach target
	# Calculate time based on distance and projectile speed
	var distance = start_pos.distance_to(end_pos)
	var travel_time = distance / projectile.speed

	await caster.get_tree().create_timer(travel_time).timeout


## Helper to get GameBoard node.
func _get_game_board() -> Node:
	var tree = Engine.get_main_loop() as SceneTree
	if tree:
		var root = tree.root
		return root.get_node_or_null("Main/GameBoard")
	return null

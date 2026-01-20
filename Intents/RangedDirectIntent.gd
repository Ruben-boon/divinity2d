## Ranged direct attack intent - ignores blocking units.
## Shows a line from caster to target cell.
## Hits whoever is on the target tile when the intent executes.
class_name RangedDirectIntent
extends Intent

## Reference to the visual indicator node (created by IntentVisualizer).
var visual_indicator: Node2D = null

## Preload projectile scene
const ProjectileScene = preload("res://VFX/Projectile.tscn")


## Constructor for ranged direct intent.
func _init(p_caster: Unit, p_target_cell: Vector2, p_damage: int) -> void:
	super(p_caster, p_target_cell, p_damage)
	# Ranged direct intents use yellow color
	indicator_color = Color(0.91, 0.66, 0.30, 0.8)  # Yellow (#E8A94C with alpha)
	# Use danger_yellow.png texture for the end tile
	indicator_texture = load("res://UI Elements/Cursors/danger_yellow.png")


## Validates ranged direct intent - target must be within range.
## NOTE: Only works with EnemyUnit (requires attack_range property).
func is_valid() -> bool:
	if not super.is_valid():
		return false

	# Only EnemyUnit has attack_range
	if not caster is EnemyUnit:
		push_error("RangedDirectIntent requires EnemyUnit, got: " + str(caster.get_class()))
		return false

	# Check if target is within attack range
	var distance = abs(target_cell.x - caster.cell.x) + abs(target_cell.y - caster.cell.y)
	var effective_range = caster.attack_range

	# For diagonal attacks, reduce range by 33% (every 3 straight tiles = 2 diagonal tiles)
	var dx = abs(target_cell.x - caster.cell.x)
	var dy = abs(target_cell.y - caster.cell.y)
	if dx == dy and dx > 0:  # Diagonal line
		effective_range = int(caster.attack_range * 0.67)

	return distance > 0 and distance <= effective_range


## Shows the ranged direct intent indicator.
func visualize() -> void:
	if not is_valid():
		return

	# Get the IntentVisualizer
	var visualizer = _get_intent_visualizer()
	if visualizer:
		visual_indicator = visualizer.create_ranged_direct_indicator(
			caster.cell,
			target_cell,
			indicator_color,
			indicator_texture
		)

		# Store reference to this intent in the indicator for tooltip
		if visual_indicator:
			visual_indicator.set_meta("intent", self)


## Hides the ranged direct intent indicator.
func hide() -> void:
	if visual_indicator:
		visual_indicator.queue_free()
		visual_indicator = null


## Ranged direct intents move with the caster (Into the Breach style).
## When the caster is pushed/moved, the intent target updates to maintain relative position.
## Unlike projectile intents, direct attacks ignore blocking, so we only care about caster movement.
func on_unit_moved(moved_unit: Unit, from_cell: Vector2, to_cell: Vector2) -> void:
	# Check if the moved unit is the caster
	if moved_unit != caster:
		return

	# Calculate relative offset from old caster position to target
	var offset = target_cell - from_cell

	# Update target to maintain same relative position
	var new_target = to_cell + offset

	if OS.is_debug_build():
		print("[RangedDirectIntent] ", caster.unit_name, " moved from ", from_cell, " to ", to_cell)
		print("[RangedDirectIntent] Intent target updated: ", target_cell, " → ", new_target)

	# Update target cell
	target_cell = new_target

	# Re-visualize at new position
	hide()  # Hide old indicator
	visualize()  # Show new indicator


## Helper to get the IntentVisualizer singleton.
func _get_intent_visualizer() -> Node:
	var tree = Engine.get_main_loop() as SceneTree
	if tree:
		var root = tree.root
		# Look for IntentVisualizer in the scene tree
		return root.get_node_or_null("Main/GameBoard/IntentVisualizer")
	return null


## Returns preview info with ranged direct-specific details.
func get_preview_info() -> Dictionary:
	var info = super.get_preview_info()
	info["type"] = "Ranged Direct"
	info["range"] = caster.attack_range if (caster and caster is EnemyUnit) else 0
	info["ignores_blocking"] = true
	return info


## Executes the ranged direct intent with arc projectile animation.
## Override base Intent.execute() to spawn visual projectile with arc.
func execute(game_state: GameState):
	if not is_valid():
		if OS.is_debug_build():
			print("[RangedDirectIntent] ", caster.unit_name, "'s intent is invalid, not executing")
		return

	var hit_units = get_affected_units(game_state)

	# Play attack animation (unit throws/shoots)
	await caster.play_attack(target_cell)

	# Hide the intent visualization before spawning projectile
	hide()

	# Spawn and animate projectile with arc
	await _spawn_projectile()

	# Deal damage after projectile reaches target
	if hit_units.is_empty():
		# Intent executed but missed (no one at target cell)
		if OS.is_debug_build():
			print("[RangedDirectIntent] ", caster.unit_name, " projectile misses (no target at ", target_cell, ")")
	else:
		# Intent hit one or more targets
		for unit in hit_units:
			# Roll for critical hit
			var is_crit = false
			var final_damage = damage

			if caster.crit_chance > 0:
				var crit_roll = randi() % 100
				if crit_roll < caster.crit_chance:
					is_crit = true
					# Apply 1.5x crit multiplier
					final_damage = int(damage * 1.5)
					if OS.is_debug_build():
						print("[RangedDirectIntent] CRITICAL HIT! ", damage, " → ", final_damage, " damage")

			unit.take_damage(final_damage, caster, is_crit)
			EventBus.unit_damaged.emit(unit, final_damage, caster, "physical")

		if OS.is_debug_build():
			print("[RangedDirectIntent] ", caster.unit_name, " projectile hits ", hit_units.size(), " target(s) at ", target_cell)

	# Mark as executed (even if missed)
	has_been_executed = true

	# Emit event (even if missed - hit_units might be empty)
	EventBus.intent_executed.emit(caster, self, hit_units)


## Spawns and animates the projectile sprite with arc path.
func _spawn_projectile():
	# Get grid reference from caster
	var grid = caster.grid
	if not grid:
		push_error("RangedDirectIntent: Caster has no grid reference")
		return

	# Calculate world positions
	var start_pos = grid.calculate_map_position(caster.cell)
	var end_pos = grid.calculate_map_position(target_cell)

	# Get caster's sprite frames for projectile animation
	var sprite_frames = caster.sprite_frames
	if not sprite_frames or not sprite_frames.has_animation("projectile"):
		if OS.is_debug_build():
			print("[RangedDirectIntent] Warning: ", caster.unit_name, " has no 'projectile' animation, skipping visual")
		return

	# Instantiate projectile
	var projectile = ProjectileScene.instantiate()

	# Add to scene tree (find GameBoard or Main node)
	var game_board = _get_game_board()
	if game_board:
		game_board.add_child(projectile)
	else:
		push_error("RangedDirectIntent: Could not find GameBoard to spawn projectile")
		return

	# Setup projectile (arc path for direct intent - follows the curved visual indicator)
	projectile.setup(start_pos, end_pos, sprite_frames, Projectile.PathType.ARC)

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

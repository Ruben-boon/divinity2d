## Melee attack intent - shows enemy will attack an adjacent tile.
## The attack hits whoever is on the target tile when the intent executes.
class_name MeleeIntent
extends Intent

## Reference to the visual indicator node (created by IntentVisualizer).
var visual_indicator: Node2D = null


## Constructor for melee intent.
func _init(p_caster: Unit, p_target_cell: Vector2, p_damage: int) -> void:
	super(p_caster, p_target_cell, p_damage)
	# Melee intents use red color by default
	indicator_color = Color(1.0, 0.0, 0.0, 0.6)  # Semi-transparent red


## Validates melee intent - only checks if caster is alive.
## Range checking happens during execution (can swing at empty air if out of range).
func is_valid() -> bool:
	# Only check if caster is alive
	# Don't check range here - let the intent execute even if it will miss
	return super.is_valid()


## Shows the melee intent indicator at the target cell.
func visualize() -> void:
	if not is_valid():
		return

	# Check if target is in range for visual feedback
	var distance = abs(target_cell.x - caster.cell.x) + abs(target_cell.y - caster.cell.y)
	var is_in_range = distance == 1

	# Get the IntentVisualizer
	var visualizer = _get_intent_visualizer()
	if visualizer:
		visual_indicator = visualizer.create_melee_indicator(target_cell, indicator_color, indicator_texture)

		# Store reference to this intent in the indicator for tooltip
		if visual_indicator:
			visual_indicator.set_meta("intent", self)

			# Visual feedback: dim the indicator if out of range
			if not is_in_range and visual_indicator.has_method("set_modulate"):
				visual_indicator.modulate = Color(1.0, 1.0, 1.0, 0.3)  # Dim if will miss


## Hides the melee intent indicator.
func hide() -> void:
	if visual_indicator:
		visual_indicator.queue_free()
		visual_indicator = null


## Melee intents move with the caster (Into the Breach style).
## When the caster moves, the intent target updates to maintain relative position.
func on_unit_moved(moved_unit: Unit, from_cell: Vector2, to_cell: Vector2) -> void:
	# Check if the moved unit is the caster
	if moved_unit != caster:
		return

	# Calculate relative offset from old caster position to target
	var offset = target_cell - from_cell

	# Update target to maintain same relative position
	var new_target = to_cell + offset

	if OS.is_debug_build():
		print("[MeleeIntent] ", caster.unit_name, " moved from ", from_cell, " to ", to_cell)
		print("[MeleeIntent] Intent target updated: ", target_cell, " → ", new_target)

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


## Returns preview info with melee-specific details.
func get_preview_info() -> Dictionary:
	var info = super.get_preview_info()
	info["type"] = "Melee"
	info["range"] = 1
	info["is_opportunity_strike"] = true
	return info

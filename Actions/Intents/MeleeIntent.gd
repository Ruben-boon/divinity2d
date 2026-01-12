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


## Validates melee intent - target must be adjacent to caster.
func is_valid() -> bool:
	if not super.is_valid():
		return false

	# Check if target is adjacent (Manhattan distance = 1)
	var distance = abs(target_cell.x - caster.cell.x) + abs(target_cell.y - caster.cell.y)
	return distance == 1


## Shows the melee intent indicator at the target cell.
func visualize() -> void:
	if not is_valid():
		return

	# Get the IntentVisualizer (we'll create this next)
	var visualizer = _get_intent_visualizer()
	if visualizer:
		visual_indicator = visualizer.create_melee_indicator(target_cell, indicator_color, indicator_texture)

		# Store reference to this intent in the indicator for tooltip
		if visual_indicator:
			visual_indicator.set_meta("intent", self)


## Hides the melee intent indicator.
func hide() -> void:
	if visual_indicator:
		visual_indicator.queue_free()
		visual_indicator = null


## Melee intents don't need to recalculate on movement (target is fixed).
func on_unit_moved(moved_unit: Unit, from_cell: Vector2, to_cell: Vector2) -> void:
	# Nothing to do - melee intents target a fixed tile
	pass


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
	return info

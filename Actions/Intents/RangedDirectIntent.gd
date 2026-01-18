## Ranged direct attack intent - ignores blocking units.
## Shows a line from caster to target cell.
## Hits whoever is on the target tile when the intent executes.
class_name RangedDirectIntent
extends Intent

## Reference to the visual indicator node (created by IntentVisualizer).
var visual_indicator: Node2D = null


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


## Ranged direct intents don't recalculate - they target a fixed tile.
func on_unit_moved(moved_unit: Unit, from_cell: Vector2, to_cell: Vector2) -> void:
	# Nothing to do - ranged direct intents ignore blocking
	pass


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

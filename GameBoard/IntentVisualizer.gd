## Manages visual indicators for all enemy intents.
## Creates and destroys intent sprites/tiles on the game board.
class_name IntentVisualizer
extends Node2D

## Reference to Grid resource for coordinate conversion.
@export var grid: Resource

## Reference to IntentTooltip for showing damage previews.
var intent_tooltip: Node = null


func _ready() -> void:
	# Find or create tooltip
	intent_tooltip = get_node_or_null("../IntentTooltip")
	if not intent_tooltip:
		# Tooltip will be created separately
		pass


## Creates a melee intent indicator at the specified grid cell.
## Returns the created indicator node.
func create_melee_indicator(cell: Vector2, color: Color, texture: Texture = null) -> Node2D:
	var indicator = _create_indicator_base(cell, color, texture)
	indicator.name = "MeleeIndicator_" + str(cell)
	return indicator


## Creates a ranged direct intent indicator with line from caster to target.
## Returns a container node with line and hit indicator.
func create_ranged_direct_indicator(from_cell: Vector2, to_cell: Vector2, color: Color, texture: Texture = null) -> Node2D:
	var container = Node2D.new()
	container.name = "RangedDirectIndicator"
	add_child(container)

	# Draw line from caster to target
	var line = _create_attack_line(from_cell, to_cell, color)
	container.add_child(line)

	# Draw hit indicator at target position (build manually to avoid double-adding)
	var hit_indicator = Node2D.new()
	hit_indicator.position = grid.calculate_map_position(to_cell)
	hit_indicator.name = "HitIndicator"

	# Create colored background
	var colored_rect = ColorRect.new()
	colored_rect.size = grid.cell_size
	colored_rect.position = -grid.cell_size / 2  # Center on cell
	colored_rect.color = color
	colored_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE  # Don't block clicks
	hit_indicator.add_child(colored_rect)

	# Add texture if provided
	if texture:
		var sprite = Sprite2D.new()
		sprite.texture = texture
		sprite.centered = true
		hit_indicator.add_child(sprite)

	# Add mouse detection for tooltip
	var area = Area2D.new()
	var collision = CollisionShape2D.new()
	var shape = RectangleShape2D.new()
	shape.size = grid.cell_size
	collision.shape = shape
	area.add_child(collision)
	hit_indicator.add_child(area)

	# Connect mouse signals to container (so the whole intent shows tooltip)
	area.mouse_entered.connect(_on_indicator_mouse_entered.bind(container))
	area.mouse_exited.connect(_on_indicator_mouse_exited)

	container.add_child(hit_indicator)

	return container


## Creates a projectile path indicator with dotted line.
## Returns a container node with all path segments.
func create_projectile_indicator(from_cell: Vector2, path: Array[Vector2], hit_cell: Vector2, color: Color, texture: Texture = null) -> Node2D:
	var container = Node2D.new()
	container.name = "ProjectileIndicator"
	add_child(container)

	# Draw dotted line ONLY up to the hit cell (not beyond)
	for cell in path:
		# Stop drawing dots once we reach the hit cell
		if cell == hit_cell:
			break

		var dot = _create_path_dot(cell, color)
		container.add_child(dot)

	# Draw hit indicator at final position (manually to avoid double-add)
	var hit_indicator = Node2D.new()
	hit_indicator.position = grid.calculate_map_position(hit_cell)
	hit_indicator.name = "HitIndicator"

	# Create colored background
	var colored_rect = ColorRect.new()
	colored_rect.size = grid.cell_size
	colored_rect.position = -grid.cell_size / 2  # Center on cell
	colored_rect.color = color
	colored_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE  # Don't block clicks
	hit_indicator.add_child(colored_rect)

	# Add texture if provided
	if texture:
		var sprite = Sprite2D.new()
		sprite.texture = texture
		sprite.centered = true
		hit_indicator.add_child(sprite)

	# Add mouse detection for tooltip
	var area = Area2D.new()
	var collision = CollisionShape2D.new()
	var shape = RectangleShape2D.new()
	shape.size = grid.cell_size
	collision.shape = shape
	area.add_child(collision)
	hit_indicator.add_child(area)

	# Connect mouse signals to container (so the whole intent shows tooltip)
	area.mouse_entered.connect(_on_indicator_mouse_entered.bind(container))
	area.mouse_exited.connect(_on_indicator_mouse_exited)

	container.add_child(hit_indicator)

	return container


## Base indicator creation - a colored square with optional texture.
func _create_indicator_base(cell: Vector2, color: Color, texture: Texture = null) -> Node2D:
	var indicator = Node2D.new()
	indicator.position = grid.calculate_map_position(cell)
	add_child(indicator)

	# Create colored background
	var colored_rect = ColorRect.new()
	colored_rect.size = grid.cell_size
	colored_rect.position = -grid.cell_size / 2  # Center on cell
	colored_rect.color = color
	colored_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE  # Don't block clicks
	indicator.add_child(colored_rect)

	# Add texture if provided
	if texture:
		var sprite = Sprite2D.new()
		sprite.texture = texture
		sprite.centered = true
		indicator.add_child(sprite)

	# Add mouse detection for tooltip
	var area = Area2D.new()
	var collision = CollisionShape2D.new()
	var shape = RectangleShape2D.new()
	shape.size = grid.cell_size
	collision.shape = shape
	area.add_child(collision)
	indicator.add_child(area)

	# Connect mouse signals
	area.mouse_entered.connect(_on_indicator_mouse_entered.bind(indicator))
	area.mouse_exited.connect(_on_indicator_mouse_exited)

	return indicator


## Creates a line for ranged attack visualization.
func _create_attack_line(from_cell: Vector2, to_cell: Vector2, color: Color) -> Line2D:
	var line = Line2D.new()

	var from_pos = grid.calculate_map_position(from_cell)
	var to_pos = grid.calculate_map_position(to_cell)

	line.add_point(from_pos)
	line.add_point(to_pos)

	line.default_color = color
	line.width = 3.0
	line.antialiased = true

	return line


## Creates a small dot for projectile path visualization.
func _create_path_dot(cell: Vector2, color: Color) -> Node2D:
	var dot = Node2D.new()
	dot.position = grid.calculate_map_position(cell)

	# Small colored circle
	var circle = ColorRect.new()
	var dot_size = grid.cell_size * 0.2  # 20% of cell size
	circle.size = Vector2(dot_size.x, dot_size.y)
	circle.position = -Vector2(dot_size.x, dot_size.y) / 2  # Center
	circle.color = color
	dot.add_child(circle)

	return dot


## Called when mouse enters an intent indicator.
func _on_indicator_mouse_entered(indicator: Node2D) -> void:
	if not indicator.has_meta("intent"):
		return

	var intent: Intent = indicator.get_meta("intent")
	_show_tooltip(intent)


## Called when mouse exits an intent indicator.
func _on_indicator_mouse_exited() -> void:
	_hide_tooltip()


## Shows the intent tooltip with damage info.
func _show_tooltip(intent: Intent) -> void:
	if not intent_tooltip:
		# Find tooltip
		intent_tooltip = get_node_or_null("/root/Main/IntentTooltip")

	if intent_tooltip and intent_tooltip.has_method("show_intent"):
		intent_tooltip.show_intent(intent)


## Hides the intent tooltip.
func _hide_tooltip() -> void:
	if intent_tooltip and intent_tooltip.has_method("hide_tooltip"):
		intent_tooltip.hide_tooltip()

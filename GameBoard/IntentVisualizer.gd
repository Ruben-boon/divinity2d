## Manages visual indicators for all enemy intents.
## Creates and destroys intent sprites/tiles on the game board.
class_name IntentVisualizer
extends Node2D

## Reference to Grid resource for coordinate conversion.
@export var grid: Resource

## Reference to IntentTooltip for showing damage previews.
var intent_tooltip: Node = null

## Preloaded danger cursor texture for red (melee) indicators.
const DANGER_RED_TEXTURE = preload("res://UI Elements/Cursors/danger_red.png")

## Preloaded corner cursor texture for melee opportunity attacks (rotated 45 degrees).
const CORNER_CURSOR_TEXTURE = preload("res://UI Elements/Cursors/Cursor_04.png")

## Preloaded danger cursor texture for purple/pink (ranged projectile) indicators.
const DANGER_PINK_TEXTURE = preload("res://UI Elements/Cursors/danger_pink.png")

## Preloaded danger cursor texture for yellow (ranged direct) indicators.
const DANGER_YELLOW_TEXTURE = preload("res://UI Elements/Cursors/danger_yellow.png")


func _ready() -> void:
	# Find or create tooltip
	intent_tooltip = get_node_or_null("../IntentTooltip")
	if not intent_tooltip:
		# Tooltip will be created separately
		pass


## Creates a melee intent indicator at the specified grid cell.
## Returns the created indicator node.
func create_melee_indicator(cell: Vector2, color: Color, texture: Texture = null) -> Node2D:
	var indicator = Node2D.new()
	indicator.position = grid.calculate_map_position(cell)
	indicator.name = "MeleeIndicator_" + str(cell)
	indicator.set_meta("target_cell", cell)  # Store cell for tooltip lookup
	add_child(indicator)

	# Check if this is a red indicator (melee opportunity attack)
	var is_red = _is_color_red(color)

	if is_red:
		# Use rotated corner cursor for melee opportunity attacks
		var cursor_sprite = Sprite2D.new()
		cursor_sprite.texture = CORNER_CURSOR_TEXTURE
		cursor_sprite.centered = true
		cursor_sprite.rotation_degrees = 45  # Rotate 45 degrees
		cursor_sprite.modulate = Color(1.0, 0.0, 0.0, 0.85)  # Red tint with opacity

		# Scale sprite to fit cell size
		if CORNER_CURSOR_TEXTURE:
			var texture_size = CORNER_CURSOR_TEXTURE.get_size()
			var scale_factor = (grid.cell_size / texture_size) * 1.3  # 30% larger
			cursor_sprite.scale = scale_factor

		indicator.add_child(cursor_sprite)

		# Add pulsing animation
		var animation_player = AnimationPlayer.new()
		animation_player.name = "AnimationPlayer"
		indicator.add_child(animation_player)

		# Create pulsing animation (opacity + scale)
		var animation = Animation.new()
		animation.length = 1.0  # 1.0 second cycle (faster)
		animation.loop_mode = Animation.LOOP_LINEAR

		# Track 1: Animate alpha channel (opacity pulse)
		var alpha_track = animation.add_track(Animation.TYPE_VALUE)
		animation.track_set_path(alpha_track, ".:modulate:a")
		animation.track_insert_key(alpha_track, 0.0, 0.6)   # Start at 60% opacity
		animation.track_insert_key(alpha_track, 0.5, 1.0)   # Peak at 100% opacity
		animation.track_insert_key(alpha_track, 1.0, 0.6)   # Return to 60% opacity

		# Track 2: Animate scale (grow and shrink)
		var scale_track = animation.add_track(Animation.TYPE_VALUE)
		animation.track_set_path(scale_track, ".:scale")
		var base_scale = cursor_sprite.scale
		var small_scale = base_scale * 0.9   # 90% of base size
		var large_scale = base_scale * 1.1   # 110% of base size
		animation.track_insert_key(scale_track, 0.0, small_scale)   # Start small
		animation.track_insert_key(scale_track, 0.5, large_scale)   # Grow to large
		animation.track_insert_key(scale_track, 1.0, small_scale)   # Shrink back

		# Add animation to library and play
		var library = AnimationLibrary.new()
		library.add_animation("pulse", animation)
		animation_player.add_animation_library("", library)
		animation_player.play("pulse")
	else:
		# For non-red colors, use the old behavior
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


## Creates a ranged direct intent indicator with curved path from caster to target.
## Returns a container node with curved diamond path and hit indicator.
func create_ranged_direct_indicator(from_cell: Vector2, to_cell: Vector2, color: Color, texture: Texture = null) -> Node2D:
	var container = Node2D.new()
	container.name = "RangedDirectIndicator"
	container.set_meta("target_cell", to_cell)  # Store cell for tooltip lookup
	add_child(container)

	# Generate curved path between caster and target
	var curved_path = _generate_curved_path(from_cell, to_cell)

	# Draw orange diamonds with black borders along the curved path
	for point in curved_path:
		var diamond = _create_path_diamond(point, color)
		container.add_child(diamond)

	# Draw hit indicator at target position (build manually to avoid double-adding)
	var hit_indicator = Node2D.new()
	hit_indicator.position = grid.calculate_map_position(to_cell)
	hit_indicator.name = "HitIndicator"

	# Check if this is a red, pink, or yellow indicator
	var is_red = _is_color_red(color)
	var is_pink = _is_color_pink(color)
	var is_yellow = _is_color_yellow(color)

	if is_red:
		# Use danger_red.png sprite for red indicators
		var danger_sprite = Sprite2D.new()
		danger_sprite.texture = DANGER_RED_TEXTURE
		danger_sprite.centered = true
		danger_sprite.modulate = Color(1.0, 1.0, 1.0, 0.85)  # Increased opacity for better visibility

		# Scale sprite to fit cell size
		if DANGER_RED_TEXTURE:
			var texture_size = DANGER_RED_TEXTURE.get_size()
			var scale_factor = grid.cell_size / texture_size
			danger_sprite.scale = scale_factor

		hit_indicator.add_child(danger_sprite)
	elif is_pink:
		# Use danger_pink.png sprite for pink indicators
		var danger_sprite = Sprite2D.new()
		danger_sprite.texture = DANGER_PINK_TEXTURE
		danger_sprite.centered = true
		danger_sprite.modulate = Color(1.0, 1.0, 1.0, 0.85)  # Increased opacity for better visibility

		# Scale sprite to fit cell size
		if DANGER_PINK_TEXTURE:
			var texture_size = DANGER_PINK_TEXTURE.get_size()
			var scale_factor = grid.cell_size / texture_size
			danger_sprite.scale = scale_factor

		hit_indicator.add_child(danger_sprite)
	elif is_yellow:
		# Use danger_yellow.png sprite for yellow indicators (or provided texture)
		var danger_sprite = Sprite2D.new()
		danger_sprite.texture = texture if texture else DANGER_YELLOW_TEXTURE
		danger_sprite.centered = true
		danger_sprite.modulate = Color(1.0, 1.0, 1.0, 0.85)  # Increased opacity for better visibility

		# Scale sprite to fit cell size
		var sprite_texture = danger_sprite.texture
		if sprite_texture:
			var texture_size = sprite_texture.get_size()
			var scale_factor = grid.cell_size / texture_size
			danger_sprite.scale = scale_factor

		hit_indicator.add_child(danger_sprite)
	else:
		# Use colored rectangle for other colors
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
	area.input_pickable = true
	area.monitorable = false
	area.monitoring = false
	var collision = CollisionShape2D.new()
	var shape = RectangleShape2D.new()
	shape.size = grid.cell_size
	collision.shape = shape
	area.add_child(collision)
	hit_indicator.add_child(area)

	# Connect mouse signals to container (so the whole intent shows tooltip)
	area.mouse_entered.connect(_on_indicator_mouse_entered.bind(container))
	area.mouse_exited.connect(_on_indicator_mouse_exited.bind(container))

	container.add_child(hit_indicator)

	return container


## Creates a projectile path indicator with dotted line.
## Returns a container node with all path segments.
func create_projectile_indicator(_from_cell: Vector2, path: Array[Vector2], hit_cell: Vector2, color: Color, texture: Texture = null) -> Node2D:
	var container = Node2D.new()
	container.name = "ProjectileIndicator"
	container.set_meta("target_cell", hit_cell)  # Store cell for tooltip lookup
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

	# Check if this is a red or pink indicator
	var is_red = _is_color_red(color)
	var is_pink = _is_color_pink(color)

	if is_red:
		# Use danger_red.png sprite for red indicators
		var danger_sprite = Sprite2D.new()
		danger_sprite.texture = DANGER_RED_TEXTURE
		danger_sprite.centered = true
		danger_sprite.modulate = Color(1.0, 1.0, 1.0, 0.85)  # Increased opacity for better visibility

		# Scale sprite to fit cell size
		if DANGER_RED_TEXTURE:
			var texture_size = DANGER_RED_TEXTURE.get_size()
			var scale_factor = grid.cell_size / texture_size
			danger_sprite.scale = scale_factor

		hit_indicator.add_child(danger_sprite)
	elif is_pink:
		# Use danger_pink.png sprite for pink indicators (no background - just the sprite)
		var danger_sprite = Sprite2D.new()
		danger_sprite.texture = DANGER_PINK_TEXTURE
		danger_sprite.centered = true
		danger_sprite.modulate = Color(1.0, 1.0, 1.0, 0.85)  # Increased opacity for better visibility

		# Scale sprite to fit cell size
		if DANGER_PINK_TEXTURE:
			var texture_size = DANGER_PINK_TEXTURE.get_size()
			var scale_factor = grid.cell_size / texture_size
			danger_sprite.scale = scale_factor

		hit_indicator.add_child(danger_sprite)
	else:
		# Use colored rectangle for other colors (orange, etc.)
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

	# Check if this is a red or purple indicator
	var is_red = _is_color_red(color)
	var is_pink = _is_color_pink(color)

	if is_red:
		# Use danger_red.png sprite for red indicators
		var danger_sprite = Sprite2D.new()
		danger_sprite.texture = DANGER_RED_TEXTURE
		danger_sprite.centered = true
		danger_sprite.modulate = Color(1.0, 1.0, 1.0, 0.85)  # Increased opacity for better visibility

		# Scale sprite to fit cell size
		if DANGER_RED_TEXTURE:
			var texture_size = DANGER_RED_TEXTURE.get_size()
			var scale_factor = grid.cell_size / texture_size
			danger_sprite.scale = scale_factor

		indicator.add_child(danger_sprite)
	elif is_pink:
		# Use danger_pink.png sprite for pink indicators
		var danger_sprite = Sprite2D.new()
		danger_sprite.texture = DANGER_PINK_TEXTURE
		danger_sprite.centered = true
		danger_sprite.modulate = Color(1.0, 1.0, 1.0, 0.85)  # Increased opacity for better visibility

		# Scale sprite to fit cell size
		if DANGER_PINK_TEXTURE:
			var texture_size = DANGER_PINK_TEXTURE.get_size()
			var scale_factor = grid.cell_size / texture_size
			danger_sprite.scale = scale_factor

		indicator.add_child(danger_sprite)
	else:
		# Use colored rectangle for other colors (orange, etc.)
		var colored_rect = ColorRect.new()
		colored_rect.size = grid.cell_size
		colored_rect.position = -grid.cell_size / 2  # Center on cell
		colored_rect.color = color
		colored_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE  # Don't block clicks
		indicator.add_child(colored_rect)

	# Add texture if provided (overlay on top of background)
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

	# Create a custom-drawn circle with border
	var circle_drawer = Node2D.new()
	circle_drawer.name = "CircleDrawer"

	# Calculate dot size
	var dot_radius = (grid.cell_size.x * 0.12) / 2  # 12% of cell size, radius not diameter
	var border_width = 2.0  # Black border

	# Store values for drawing
	circle_drawer.set_meta("radius", dot_radius)
	circle_drawer.set_meta("color", color)
	circle_drawer.set_meta("border_width", border_width)

	# Use draw callback
	circle_drawer.draw.connect(_draw_circle_with_border.bind(circle_drawer))

	dot.add_child(circle_drawer)
	circle_drawer.queue_redraw()  # Trigger drawing

	return dot


## Draws a circle with a thick black border (called via draw signal).
func _draw_circle_with_border(drawer: Node2D) -> void:
	var radius = drawer.get_meta("radius")
	var color = drawer.get_meta("color")
	var border_width = drawer.get_meta("border_width")

	# Draw black border (larger circle)
	drawer.draw_circle(Vector2.ZERO, radius + border_width, Color.BLACK)

	# Draw colored fill (smaller circle on top)
	drawer.draw_circle(Vector2.ZERO, radius, color)


## Generates a curved path of world positions between two grid cells using a quadratic Bezier curve.
## Returns an array of Vector2 positions in world space (not grid cells).
func _generate_curved_path(from_cell: Vector2, to_cell: Vector2) -> Array[Vector2]:
	var path: Array[Vector2] = []

	# Convert grid cells to world positions
	var start_pos = grid.calculate_map_position(from_cell)
	var end_pos = grid.calculate_map_position(to_cell)

	# Arc height is proportional to distance (creates a nice curve)
	var distance = start_pos.distance_to(end_pos)
	var arc_height = distance * 0.3  # 30% of distance for subtle curve

	# Determine if shot is primarily vertical (straight up/down)
	var dx = abs(end_pos.x - start_pos.x)
	var dy = abs(end_pos.y - start_pos.y)
	var is_vertical = dx < dy * 0.2  # Less than 20% horizontal movement

	# Calculate control point for quadratic Bezier curve
	var mid_point = (start_pos + end_pos) / 2.0
	var control_point: Vector2

	if is_vertical:
		# For vertical shots, arc horizontally (to the side)
		# Always arc to the right for consistency
		control_point = mid_point + Vector2(arc_height, 0)
	else:
		# For horizontal/diagonal shots, arc upward (always negative Y)
		# This matches the projectile arc behavior
		control_point = mid_point + Vector2(0, -arc_height)

	# Sample points along the Bezier curve
	var num_samples = max(int(distance / (grid.cell_size.x * 0.5)), 3)  # At least 3 samples, more for longer distances

	for i in range(num_samples):
		var t = float(i) / float(num_samples - 1)  # Parameter from 0 to 1

		# Quadratic Bezier formula: B(t) = (1-t)^2 * P0 + 2(1-t)t * P1 + t^2 * P2
		var point = pow(1 - t, 2) * start_pos + 2 * (1 - t) * t * control_point + pow(t, 2) * end_pos
		path.append(point)

	return path


## Creates a small diamond (rotated square) for ranged direct path visualization.
## Similar to _create_path_dot but uses a diamond shape instead of a circle.
func _create_path_diamond(world_pos: Vector2, color: Color) -> Node2D:
	var diamond = Node2D.new()
	diamond.position = world_pos

	# Create a custom-drawn diamond with border
	var diamond_drawer = Node2D.new()
	diamond_drawer.name = "DiamondDrawer"

	# Calculate diamond size (slightly larger than dots)
	var diamond_size = (grid.cell_size.x * 0.18) / 2  # 18% of cell size (50% larger than dots)
	var border_width = 2.0  # Black border

	# Store values for drawing
	diamond_drawer.set_meta("size", diamond_size)
	diamond_drawer.set_meta("color", color)
	diamond_drawer.set_meta("border_width", border_width)

	# Use draw callback
	diamond_drawer.draw.connect(_draw_diamond_with_border.bind(diamond_drawer))

	diamond.add_child(diamond_drawer)
	diamond_drawer.queue_redraw()  # Trigger drawing

	return diamond


## Draws a diamond (rotated square) with a thick black border (called via draw signal).
func _draw_diamond_with_border(drawer: Node2D) -> void:
	var size = drawer.get_meta("size")
	var color = drawer.get_meta("color")
	var border_width = drawer.get_meta("border_width")

	# Diamond vertices (rotated square - 45 degrees)
	var outer_size = size + border_width
	var inner_size = size

	# Create diamond shape using 4 points (top, right, bottom, left)
	var outer_points = PackedVector2Array([
		Vector2(0, -outer_size),      # Top
		Vector2(outer_size, 0),       # Right
		Vector2(0, outer_size),       # Bottom
		Vector2(-outer_size, 0)       # Left
	])

	var inner_points = PackedVector2Array([
		Vector2(0, -inner_size),      # Top
		Vector2(inner_size, 0),       # Right
		Vector2(0, inner_size),       # Bottom
		Vector2(-inner_size, 0)       # Left
	])

	# Draw black border (larger diamond)
	drawer.draw_colored_polygon(outer_points, Color.BLACK)

	# Draw colored fill (smaller diamond on top)
	drawer.draw_colored_polygon(inner_points, color)


## Called when mouse enters an intent indicator.
func _on_indicator_mouse_entered(indicator: Node2D) -> void:
	if not indicator.has_meta("target_cell"):
		return

	var target_cell = indicator.get_meta("target_cell")

	# Gather all intents targeting this cell
	var intents_at_cell = []
	for child in get_children():
		if child.has_meta("target_cell") and child.get_meta("target_cell") == target_cell:
			if child.has_meta("intent"):
				intents_at_cell.append(child.get_meta("intent"))

	# Show merged tooltip
	if intents_at_cell.size() > 1:
		_show_tooltips(intents_at_cell)
	elif intents_at_cell.size() == 1:
		_show_tooltip(intents_at_cell[0])
	else:
		_hide_tooltip()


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


## Shows the intent tooltip with multiple intents.
func _show_tooltips(intents: Array) -> void:
	if not intent_tooltip:
		# Find tooltip
		intent_tooltip = get_node_or_null("/root/Main/IntentTooltip")

	if intent_tooltip and intent_tooltip.has_method("show_intents"):
		intent_tooltip.show_intents(intents)


## Hides the intent tooltip.
func _hide_tooltip() -> void:
	if intent_tooltip and intent_tooltip.has_method("hide_tooltip"):
		intent_tooltip.hide_tooltip()


## Helper function to check if a color is red (melee attack).
## Returns true if the color is predominantly red.
func _is_color_red(color: Color) -> bool:
	# Check if red component is high and green/blue are low
	return color.r > 0.8 and color.g < 0.3 and color.b < 0.3


## Helper function to check if a color is purple/pink (ranged projectile attack).
## Returns true if the color is predominantly purple.
func _is_color_pink(color: Color) -> bool:
	# Check if red component is high, blue is medium, and green is low-medium (pink = red + some blue)
	return color.r > 0.8 and color.b > 0.5 and color.g < 0.6


## Helper function to check if a color is yellow (ranged direct attack).
## Returns true if the color is predominantly yellow.
func _is_color_yellow(color: Color) -> bool:
	# Check if red and green components are high, and blue is low (yellow = red + green)
	# Yellow (#E8A94C) = RGB(0.91, 0.66, 0.30)
	return color.r > 0.7 and color.g > 0.5 and color.b < 0.5

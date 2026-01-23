## Floating damage number that tracks a world position and converts to screen space.
class_name DamageNumber
extends Label

var world_position: Vector2 = Vector2.ZERO
var camera: Camera2D = null
var viewport: Viewport = null
var start_time: float = 0.0
var duration: float = 1.0


func _ready() -> void:
	start_time = Time.get_ticks_msec() / 1000.0


func _process(_delta: float) -> void:
	# Update screen position from world position
	if viewport:
		var screen_pos = viewport.get_canvas_transform() * world_position
		# Center the label on the position (label position is top-left corner)
		position = screen_pos - (size / 2.0)
	else:
		position = world_position - (size / 2.0)

	# Float upward
	var elapsed = (Time.get_ticks_msec() / 1000.0) - start_time
	position.y -= elapsed * 80.0

	# Fade out
	if elapsed > 0.6:
		modulate.a = 1.0 - ((elapsed - 0.6) / 0.4)

	# Auto-destroy
	if elapsed >= duration:
		queue_free()


## Sets the damage value and color.
func setup(damage: int, is_critical: bool, is_heal: bool, vp: Viewport, world_pos: Vector2, is_collision: bool = false) -> void:
	viewport = vp
	world_position = world_pos

	text = str(damage)

	# Size the label (bigger)
	size = Vector2(150, 80)

	# Center pivot
	pivot_offset = size / 2.0

	# Color coding
	if is_heal:
		modulate = Color.GREEN
		add_theme_font_size_override("font_size", 80)
	elif is_collision:
		modulate = Color.YELLOW
		add_theme_font_size_override("font_size", 80)
	elif is_critical:
		modulate = Color.ORANGE_RED
		text += "!"
		add_theme_font_size_override("font_size", 120)  # Extra big for crits
	else:
		modulate = Color.WHITE
		add_theme_font_size_override("font_size", 80)  # Bigger base size

	# Start at smaller scale
	scale = Vector2(0.5, 0.5)

## Floating damage number that tracks a world position and converts to screen space.
class_name DamageNumber
extends RichTextLabel

var world_position: Vector2 = Vector2.ZERO
var camera: Camera2D = null
var viewport: Viewport = null
var start_time: float = 0.0
var duration: float = 1.0


func _ready() -> void:
	start_time = Time.get_ticks_msec() / 1000.0


func _process(_delta: float) -> void:
	# Update screen position from world position
	# Center the label on the position (position is top-left corner)
	if viewport:
		var screen_pos = viewport.get_canvas_transform() * world_position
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
func setup(damage: int, is_critical: bool, is_heal: bool, vp: Viewport, world_pos: Vector2, is_collision: bool = false, blocked_damage: int = 0, is_protect: bool = false) -> void:
	viewport = vp
	world_position = world_pos

	# Enable BBCode for multi-color text
	bbcode_enabled = true
	fit_content = false  # Use fixed width for consistent centering
	scroll_active = false
	autowrap_mode = TextServer.AUTOWRAP_OFF

	# Fixed width for centering, height auto
	size = Vector2(400, 80)

	# Base font size (same for all types)
	add_theme_font_size_override("normal_font_size", 32)
	add_theme_font_size_override("bold_font_size", 32)

	# Build formatted text with BBCode and center it
	var damage_color = "white"
	var damage_text = str(damage)

	if is_protect:
		# Protect values in light blue with + prefix (same family as blocked damage)
		damage_color = "#5599ff"  # Lighter blue
		damage_text = "+" + str(damage)
	elif is_heal:
		damage_color = "green"
	elif is_collision:
		damage_color = "yellow"
	elif is_critical:
		damage_color = "orange"
		damage_text += "!"

	# Format text with blocked damage if applicable
	# Use [center] tag to center the text within the fixed-width label
	if blocked_damage > 0:
		# Damage in white/orange, blocked part in blue
		text = "[center][color=" + damage_color + "]" + damage_text + "[/color] [color=blue](" + str(blocked_damage) + " blocked)[/color][/center]"
	else:
		text = "[center][color=" + damage_color + "]" + damage_text + "[/color][/center]"

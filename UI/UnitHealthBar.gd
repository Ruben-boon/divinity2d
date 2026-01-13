## Health bar that displays above a unit, showing current/max HP.
## Updates automatically when unit takes damage or is healed.
class_name UnitHealthBar
extends Node2D

## Reference to the unit this health bar belongs to
var unit: Unit = null

## Visual elements
var background: ColorRect
var health_fill: ColorRect
var border: ColorRect
var label: Label

## Health bar dimensions
const BAR_WIDTH := 60.0
const BAR_HEIGHT := 8.0
const BORDER_WIDTH := 1.0

## Colors
const COLOR_HEALTH_HIGH := Color(0.2, 0.8, 0.2)  # Green
const COLOR_HEALTH_MED := Color(0.9, 0.7, 0.1)   # Yellow
const COLOR_HEALTH_LOW := Color(0.9, 0.2, 0.2)   # Red
const COLOR_BG := Color(0.2, 0.2, 0.2, 0.8)      # Dark gray
const COLOR_BORDER := Color(0.1, 0.1, 0.1, 1.0)  # Black

## Offset above the unit (negative = above)
@export var y_offset := -45.0

## Whether to always show or only on damage
@export var always_visible := true

## Whether to show HP text numbers
@export var show_numbers := true

## Fade out settings (if not always visible)
var fade_timer := 0.0
const FADE_DURATION := 3.0
const FADE_OUT_TIME := 0.5


func _ready() -> void:
	# Create visual elements
	_create_visuals()

	# Position above unit
	position.y = y_offset

	# Connect to unit events if unit is set
	if unit:
		_connect_unit_signals()
		_update_bar()

	# Set initial visibility
	if not always_visible:
		modulate.a = 0.0


func set_unit(target_unit: Unit) -> void:
	unit = target_unit
	if unit and is_inside_tree():
		_connect_unit_signals()
		_update_bar()


func _connect_unit_signals() -> void:
	# Listen for damage/heal events via EventBus
	if not EventBus.unit_damaged.is_connected(_on_unit_damaged):
		EventBus.unit_damaged.connect(_on_unit_damaged)
	if not EventBus.unit_healed.is_connected(_on_unit_healed):
		EventBus.unit_healed.connect(_on_unit_healed)


func _create_visuals() -> void:
	# Border (black outline)
	border = ColorRect.new()
	border.size = Vector2(BAR_WIDTH + BORDER_WIDTH * 2, BAR_HEIGHT + BORDER_WIDTH * 2)
	border.position = Vector2(-(BAR_WIDTH + BORDER_WIDTH * 2) / 2, 0)
	border.color = COLOR_BORDER
	add_child(border)

	# Background (dark gray)
	background = ColorRect.new()
	background.size = Vector2(BAR_WIDTH, BAR_HEIGHT)
	background.position = Vector2(-BAR_WIDTH / 2, BORDER_WIDTH)
	background.color = COLOR_BG
	add_child(background)

	# Health fill (colored based on HP)
	health_fill = ColorRect.new()
	health_fill.size = Vector2(BAR_WIDTH, BAR_HEIGHT)
	health_fill.position = Vector2(-BAR_WIDTH / 2, BORDER_WIDTH)
	health_fill.color = COLOR_HEALTH_HIGH
	add_child(health_fill)

	# Text label (HP numbers)
	label = Label.new()
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	label.position = Vector2(-BAR_WIDTH / 2, BAR_HEIGHT + BORDER_WIDTH * 2 + 2)
	label.size = Vector2(BAR_WIDTH, 20)
	label.add_theme_font_size_override("font_size", 10)
	label.add_theme_color_override("font_outline_color", Color.BLACK)
	label.add_theme_constant_override("outline_size", 2)
	add_child(label)


func _update_bar() -> void:
	if not unit:
		return

	var hp_percent = float(unit.current_health) / float(unit.max_health)

	# Update fill width
	health_fill.size.x = BAR_WIDTH * hp_percent

	# Update color based on HP percentage
	if hp_percent > 0.6:
		health_fill.color = COLOR_HEALTH_HIGH
	elif hp_percent > 0.3:
		health_fill.color = COLOR_HEALTH_MED
	else:
		health_fill.color = COLOR_HEALTH_LOW

	# Update text
	if show_numbers:
		label.text = str(unit.current_health) + "/" + str(unit.max_health)
		label.visible = true
	else:
		label.visible = false

	# Show bar when updated (if not always visible)
	if not always_visible:
		_show_bar()


func _on_unit_damaged(damaged_unit: Unit, damage: int, _attacker, _damage_type: String) -> void:
	if damaged_unit == unit:
		_update_bar()


func _on_unit_healed(healed_unit: Unit, _amount: int) -> void:
	if healed_unit == unit:
		_update_bar()


func _show_bar() -> void:
	fade_timer = FADE_DURATION
	var tween = create_tween()
	tween.tween_property(self, "modulate:a", 1.0, 0.2).set_trans(Tween.TRANS_CUBIC)


func _process(delta: float) -> void:
	if not always_visible and fade_timer > 0:
		fade_timer -= delta

		# Start fading out
		if fade_timer <= FADE_OUT_TIME:
			modulate.a = fade_timer / FADE_OUT_TIME

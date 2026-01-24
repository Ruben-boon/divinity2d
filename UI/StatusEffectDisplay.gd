## Displays status effect icons below the health bar on a unit.
## Shows icons for each active status effect, with a placeholder color if no icon is set.
class_name StatusEffectDisplay
extends Node2D

## Reference to the unit this display belongs to
var unit: Unit = null

## Visual elements - container for all icon slots
var icon_container: HBoxContainer

## Icon display settings
const ICON_SIZE := 16.0  # Size of each icon in pixels
const ICON_SPACING := 2.0  # Space between icons
const MAX_ICONS := 5  # Maximum number of icons to display

## Placeholder color for status effects without icons
const PLACEHOLDER_BUFF_COLOR := Color(0.2, 0.7, 1.0, 0.8)  # Light blue for buffs
const PLACEHOLDER_DEBUFF_COLOR := Color(1.0, 0.3, 0.2, 0.8)  # Red for debuffs

## Offset below the health bar (positive = below)
@export var y_offset := -28.0

## Currently displayed icon slots
var icon_slots: Array[Control] = []


func _ready() -> void:
	# Create container for icons
	_create_container()

	# Position below health bar
	position.y = y_offset

	# Update display if unit is set
	if unit:
		_update_display()


func set_unit(target_unit: Unit) -> void:
	unit = target_unit
	if unit and is_inside_tree():
		_update_display()


func _create_container() -> void:
	# Create HBoxContainer to hold icons horizontally
	icon_container = HBoxContainer.new()
	icon_container.add_theme_constant_override("separation", ICON_SPACING)
	icon_container.anchor_left = 0.5
	icon_container.anchor_right = 0.5
	icon_container.grow_horizontal = Control.GROW_DIRECTION_BOTH
	icon_container.position = Vector2(-30, 0)  # Center approximately
	add_child(icon_container)


## Updates the display to show current status effects
func update_display() -> void:
	_update_display()


func _update_display() -> void:
	if not unit:
		return

	# Clear existing icons
	for slot in icon_slots:
		slot.queue_free()
	icon_slots.clear()

	# Get active status effects (limit to MAX_ICONS)
	var effects_to_show = unit.status_effects.slice(0, MAX_ICONS)

	# Create icon for each effect
	for effect in effects_to_show:
		var icon_slot = _create_icon_slot(effect)
		icon_container.add_child(icon_slot)
		icon_slots.append(icon_slot)

	# Center the container based on number of icons
	var total_width = effects_to_show.size() * (ICON_SIZE + ICON_SPACING) - ICON_SPACING
	icon_container.position.x = -total_width / 2.0

	# Hide if no effects
	visible = effects_to_show.size() > 0


## Creates a visual slot for a single status effect
func _create_icon_slot(effect: StatusEffect) -> Control:
	var slot = Control.new()
	slot.custom_minimum_size = Vector2(ICON_SIZE, ICON_SIZE)
	slot.size = Vector2(ICON_SIZE, ICON_SIZE)

	# Background (placeholder color or transparent if icon exists)
	var background = ColorRect.new()
	background.size = Vector2(ICON_SIZE, ICON_SIZE)

	# Use placeholder color if no icon is set
	if effect.icon == null:
		background.color = PLACEHOLDER_DEBUFF_COLOR if not effect.is_buff else PLACEHOLDER_BUFF_COLOR
	else:
		background.color = Color(0, 0, 0, 0.3)  # Semi-transparent background

	slot.add_child(background)

	# Icon (if available)
	if effect.icon != null:
		var icon_rect = TextureRect.new()
		icon_rect.texture = effect.icon
		icon_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon_rect.custom_minimum_size = Vector2(ICON_SIZE, ICON_SIZE)
		icon_rect.size = Vector2(ICON_SIZE, ICON_SIZE)
		icon_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		slot.add_child(icon_rect)

	# Border
	var border = ReferenceRect.new()
	border.border_color = Color(0.1, 0.1, 0.1, 1.0)
	border.border_width = 1.0
	border.size = Vector2(ICON_SIZE, ICON_SIZE)
	slot.add_child(border)

	# Tooltip (optional - for future enhancement)
	slot.tooltip_text = effect.get_tooltip()

	return slot

## Turn Order UI overlay that displays the initiative queue.
## Shows current unit and upcoming units in turn order.
class_name TurnOrderUI
extends CanvasLayer

## Scene for individual unit portraits
const PORTRAIT_SCENE = preload("res://UI/UnitPortrait.tscn")

## Maximum number of portraits to display
@export var max_portraits: int = 7

## Container for portraits
@onready var _portrait_container: VBoxContainer = $Panel/MarginContainer/VBoxContainer/PortraitContainer

## Panel node for animations
@onready var _panel: PanelContainer = $Panel

## Currently displayed portraits
var _portraits: Array[UnitPortrait] = []


## Updates the turn order display with new queue.
func update_queue(queue: Array) -> void:
	# Wait for node to be ready
	if not is_node_ready():
		await ready

	if not _portrait_container:
		push_error("TurnOrderUI: _portrait_container is null!")
		return

	# Clear existing portraits
	_clear_portraits()

	# Create portraits for visible units (up to max_portraits)
	var count = min(queue.size(), max_portraits)
	for i in range(count):
		var unit = queue[i]
		var portrait = PORTRAIT_SCENE.instantiate()
		portrait.unit = unit
		portrait.is_current = (i == 0)  # First is current
		_portrait_container.add_child(portrait)
		_portraits.append(portrait)


## Highlights the current unit in the display.
func highlight_current(current_unit: Unit) -> void:
	for portrait in _portraits:
		portrait.is_current = (portrait.unit == current_unit)


## Clears all portraits from the display.
func _clear_portraits() -> void:
	for portrait in _portraits:
		portrait.queue_free()
	_portraits.clear()


## Animates transition when turn changes (optional enhancement).
func animate_transition() -> void:
	# Wait for node to be ready
	if not is_node_ready():
		await ready

	if not _panel:
		return

	# Simple fade effect on the panel
	var tween = create_tween()
	tween.tween_property(_panel, "modulate:a", 0.7, 0.1)
	tween.tween_property(_panel, "modulate:a", 1.0, 0.1)

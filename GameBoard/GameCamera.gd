## Game camera with zoom and pan controls.
class_name GameCamera
extends Camera2D

## Current zoom level (1.0 = normal, 0.5 = zoomed in, 2.0 = zoomed out)
var current_zoom := 1.0

## Zoom speed
@export var zoom_speed := 0.1

## Min/max zoom bounds
@export var min_zoom := 0.3
@export var max_zoom := 4.0

## Pan speed (pixels per second when dragging)
@export var pan_speed := 800.0

## Whether the camera is being dragged
var is_panning := false
var pan_start_position := Vector2.ZERO
var camera_start_position := Vector2.ZERO


func _ready() -> void:
	# Start centered on the board
	# Grid is 20x20 cells at 80x80 pixels = 1600x1600 total
	# Center is at 800, 800
	position = Vector2(800, 800)

	# Set initial zoom
	zoom = Vector2(current_zoom, current_zoom)


func _unhandled_input(event: InputEvent) -> void:
	# Touchpad/trackpad pinch-to-zoom gesture
	if event is InputEventMagnifyGesture:
		# factor > 1.0 means pinch out (zoom in), factor < 1.0 means pinch in (zoom out)
		var zoom_delta = (event.factor - 1.0) * 0.5  # Scale down the sensitivity
		current_zoom = clamp(current_zoom + zoom_delta, min_zoom, max_zoom)
		zoom = Vector2(current_zoom, current_zoom)
		get_viewport().set_input_as_handled()

	# Touchpad two-finger pan gesture
	elif event is InputEventPanGesture:
		# Pan the camera based on gesture delta
		position -= event.delta * 20.0 / current_zoom  # Scale by zoom level
		get_viewport().set_input_as_handled()

	# Zoom with mouse wheel (also works with two-finger scroll on most touchpads)
	elif event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP and event.pressed:
			zoom_in()
			get_viewport().set_input_as_handled()
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN and event.pressed:
			zoom_out()
			get_viewport().set_input_as_handled()

		# Pan with middle mouse button
		elif event.button_index == MOUSE_BUTTON_MIDDLE:
			if event.pressed:
				start_pan(event.position)
			else:
				stop_pan()
			get_viewport().set_input_as_handled()

	# Pan dragging
	elif event is InputEventMouseMotion:
		if is_panning:
			update_pan(event.position)

	# Keyboard zoom controls (optional)
	elif event is InputEventKey and event.pressed:
		if event.keycode == KEY_EQUAL or event.keycode == KEY_PLUS:  # + key
			zoom_in()
			get_viewport().set_input_as_handled()
		elif event.keycode == KEY_MINUS:  # - key
			zoom_out()
			get_viewport().set_input_as_handled()
		elif event.keycode == KEY_0:  # Reset zoom
			reset_zoom()
			get_viewport().set_input_as_handled()


## Zoom in (closer view)
func zoom_in() -> void:
	current_zoom = clamp(current_zoom + zoom_speed, min_zoom, max_zoom)
	zoom = Vector2(current_zoom, current_zoom)


## Zoom out (farther view)
func zoom_out() -> void:
	current_zoom = clamp(current_zoom - zoom_speed, min_zoom, max_zoom)
	zoom = Vector2(current_zoom, current_zoom)


## Reset to default zoom
func reset_zoom() -> void:
	current_zoom = 1.0
	zoom = Vector2(1.0, 1.0)


## Start panning the camera
func start_pan(mouse_pos: Vector2) -> void:
	is_panning = true
	pan_start_position = mouse_pos
	camera_start_position = position


## Update pan position
func update_pan(mouse_pos: Vector2) -> void:
	if not is_panning:
		return

	# Calculate delta in screen space, then convert to world space
	var delta = (mouse_pos - pan_start_position) / current_zoom
	position = camera_start_position - delta


## Stop panning
func stop_pan() -> void:
	is_panning = false


## Smoothly move camera to a specific position
func move_to(target_position: Vector2, duration: float = 0.3) -> void:
	var tween = create_tween()
	tween.tween_property(self, "position", target_position, duration).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)

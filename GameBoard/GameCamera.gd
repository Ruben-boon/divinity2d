## Game camera with zoom and pan controls.
class_name GameCamera
extends Camera2D

## Current zoom level (In Godot Camera2D: 1.0 = normal, 2.0 = zoomed IN, 0.5 = zoomed OUT)
var current_zoom := 1.0

## Zoom speed
@export var zoom_speed := 0.1

## Min/max zoom bounds (Note: In Godot Camera2D, higher zoom = more zoomed IN)
## min_zoom = most zoomed OUT (see most area), max_zoom = most zoomed IN (see least area)
@export var min_zoom := 0.3
@export var max_zoom := 4.0

## Pan speed (pixels per second when dragging)
@export var pan_speed := 800.0

## Background image dimensions (set to match your background sprite after scaling)
@export var background_width := 1920
@export var background_height := 2880

## Whether the camera is being dragged
var is_panning := false
var pan_start_position := Vector2.ZERO
var camera_start_position := Vector2.ZERO



func _ready() -> void:
	# Calculate min zoom to prevent zooming out beyond background width
	var viewport_size = get_viewport_rect().size
	# In Godot Camera2D: higher zoom = MORE zoomed IN (see less)
	# To see entire background width: viewport_width / min_zoom = background_width
	# So: min_zoom = viewport_width / background_width
	var calculated_min_zoom = viewport_size.x / background_width
	min_zoom = max(min_zoom, calculated_min_zoom)

	print("[GameCamera] _ready() called")
	print("  Viewport size: ", viewport_size)
	print("  Background size: ", background_width, " x ", background_height)
	print("  Calculated min zoom (max zoom out): ", calculated_min_zoom)
	print("  Final min zoom: ", min_zoom)
	print("  Max zoom (max zoom in): ", max_zoom)

	# Set camera limits to background bounds
	limit_left = 0
	limit_right = background_width
	limit_top = 0
	limit_bottom = background_height

	print("  Camera limits: L=", limit_left, " R=", limit_right, " T=", limit_top, " B=", limit_bottom)

	# Start centered on the background
	position = Vector2(background_width / 2.0, background_height / 2.0)
	print("  Initial position: ", position)

	# Set initial zoom
	current_zoom = clamp(current_zoom, min_zoom, max_zoom)
	zoom = Vector2(current_zoom, current_zoom)
	print("  Initial zoom: ", current_zoom)


var _last_logged_zoom := -1.0
var _frame_count := 0

func _process(_delta: float) -> void:
	# Enforce camera position limits dynamically based on zoom
	# In Godot Camera2D: higher zoom = MORE zoomed IN = see LESS area
	# visible_width = viewport_width / zoom
	var viewport_size = get_viewport_rect().size
	var half_viewport_width = (viewport_size.x / 2.0) / current_zoom
	var half_viewport_height = (viewport_size.y / 2.0) / current_zoom

	var old_position = position

	# Clamp camera position to prevent showing area outside background
	position.x = clamp(position.x, half_viewport_width, background_width - half_viewport_width)
	position.y = clamp(position.y, half_viewport_height, background_height - half_viewport_height)

	# Log every 60 frames or when zoom changes
	_frame_count += 1
	if _frame_count % 60 == 0 or abs(current_zoom - _last_logged_zoom) > 0.01:
		var visible_left = position.x - half_viewport_width
		var visible_right = position.x + half_viewport_width
		var visible_top = position.y - half_viewport_height
		var visible_bottom = position.y + half_viewport_height

		print("[GameCamera] Process update:")
		print("  Current zoom: ", current_zoom, " (Camera2D.zoom = ", zoom, ")")
		print("  Viewport size: ", viewport_size)
		print("  Half viewport (world): ", half_viewport_width, " x ", half_viewport_height)
		print("  Camera position: ", position)
		print("  Visible area: X[", visible_left, " to ", visible_right, "] Y[", visible_top, " to ", visible_bottom, "]")
		print("  Background: X[0 to ", background_width, "] Y[0 to ", background_height, "]")
		print("  Overshoot: Left=", min(0, visible_left), " Right=", max(0, visible_right - background_width))
		_last_logged_zoom = current_zoom


func _unhandled_input(event: InputEvent) -> void:
	# Touchpad/trackpad pinch-to-zoom gesture
	if event is InputEventMagnifyGesture:
		# factor > 1.0 means pinch out (zoom in), factor < 1.0 means pinch in (zoom out)
		# In Godot Camera2D: zoom in = INCREASE zoom value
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


## Zoom in (closer view) - INCREASE zoom value to see less area (Godot Camera2D behavior)
func zoom_in() -> void:
	var old_zoom = current_zoom
	current_zoom = clamp(current_zoom + zoom_speed, min_zoom, max_zoom)
	zoom = Vector2(current_zoom, current_zoom)
	print("[GameCamera] Zoom IN: ", old_zoom, " -> ", current_zoom, " (min: ", min_zoom, ", max: ", max_zoom, ")")


## Zoom out (farther view) - DECREASE zoom value to see more area (Godot Camera2D behavior)
func zoom_out() -> void:
	var old_zoom = current_zoom
	current_zoom = clamp(current_zoom - zoom_speed, min_zoom, max_zoom)
	zoom = Vector2(current_zoom, current_zoom)
	print("[GameCamera] Zoom OUT: ", old_zoom, " -> ", current_zoom, " (min: ", min_zoom, ", max: ", max_zoom, ")")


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

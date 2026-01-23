## Player-controlled cursor. Allows them to navigate the game grid, select units, and move them.
## Supports both keyboard and mouse (or touch) input.
@tool
class_name Cursor
extends Node2D

## Emitted when clicking on the currently hovered cell or when pressing "ui_accept".
signal accept_pressed(cell)
## Emitted when the cursor moved to a new cell.
signal moved(new_cell)

## Grid resource, giving the node access to the grid size, and more.
@export var grid: Resource
## Time before the cursor can move again in seconds.
@export var ui_cooldown := 0.1

## Visual state of the cursor
var is_targeting_enemy := false

## Whether the cursor sprite should be hidden (e.g., when a target marker is shown)
var hide_cursor := false

## Coordinates of the current cell the cursor is hovering.
var cell := Vector2.ZERO:
	set(value):
		# We first clamp the cell coordinates and ensure that we aren't
		#	trying to move outside the grid boundaries
		var new_cell: Vector2 = grid.grid_clamp(value)
		if new_cell.is_equal_approx(cell):
			return

		cell = new_cell
		# If we move to a new cell, we update the cursor's position, emit
		#	a signal, and start the cooldown timer that will limit the rate
		#	at which the cursor moves when we keep the direction key held
		#	down
		position = grid.calculate_map_position(cell)
		emit_signal("moved", cell)
		_timer.start()

@onready var _timer: Timer = $Timer
@onready var _square_sprite: Sprite2D = $Square


func _ready() -> void:
	_timer.wait_time = ui_cooldown
	position = grid.calculate_map_position(cell)


func _process(_delta: float) -> void:
	# Update cursor visibility based on hide_cursor flag
	if _square_sprite:
		_square_sprite.visible = not hide_cursor


func _unhandled_input(event: InputEvent) -> void:
	# Navigating cells with the mouse.
	if event is InputEventMouseMotion:
		# Use global mouse position to account for camera zoom/pan
		cell = grid.calculate_grid_coordinates(get_global_mouse_position())
	# Trying to select something in a cell.
	elif event.is_action_pressed("click"):
		emit_signal("accept_pressed", cell)
		get_viewport().set_input_as_handled()
	# Accept with Enter key (not Space - Space is reserved for end turn)
	elif event.is_action_pressed("ui_accept"):
		# Ignore if it's the Space key (let GameBoard handle it for end turn)
		if event is InputEventKey and event.keycode == KEY_SPACE:
			return
		emit_signal("accept_pressed", cell)
		get_viewport().set_input_as_handled()

	var should_move := event.is_pressed() 
	if event.is_echo():
		should_move = should_move and _timer.is_stopped()

	if not should_move:
		return

	# Moves the cursor by one grid cell.
	if event.is_action("ui_right"):
		cell += Vector2.RIGHT
	elif event.is_action("ui_up"):
		cell += Vector2.UP
	elif event.is_action("ui_left"):
		cell += Vector2.LEFT
	elif event.is_action("ui_down"):
		cell += Vector2.DOWN


## Note: Visual cursor border is now handled by the BorderSprite child node
## The is_targeting_enemy variable can be used to change the sprite texture/modulate if needed
#func _draw() -> void:
#	var color = Color.RED if is_targeting_enemy else Color.ALICE_BLUE
#	draw_rect(Rect2(-grid.cell_size / 2, grid.cell_size), color, false, 2.0)

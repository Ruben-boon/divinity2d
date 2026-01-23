## Global cursor manager that handles custom cursor display
## Uses a software cursor for reliable cursor changes with proper focus handling
extends CanvasLayer

## Cursor textures
const CURSOR_DEFAULT = preload("res://UI Elements/Cursors/Cursor_01.png")
const CURSOR_POINTER = preload("res://UI Elements/Cursors/Cursor_02.png")
const CURSOR_ERROR = preload("res://UI Elements/Cursors/Cursor_03.png")

## Current cursor state
enum CursorState { DEFAULT, POINTER, ERROR }
var current_state: CursorState = CursorState.DEFAULT

## Cursor sprite node
var cursor_sprite: Sprite2D

## Hotspot offset for each cursor type (where the "click point" is on the image)
var cursor_offset: Vector2 = Vector2(-16, -16)

func _ready() -> void:
	# DISABLED - CursorManager is no longer used
	# Using default system cursor instead
	return

	# Set layer to always be on top
	layer = 100

	# Hide the hardware cursor and use only the custom cursor
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN

	# Create software cursor sprite
	cursor_sprite = Sprite2D.new()
	cursor_sprite.texture = CURSOR_DEFAULT
	cursor_sprite.centered = false  # Position from top-left
	add_child(cursor_sprite)

	print("[CursorManager] Software cursor initialized - hardware cursor remains visible")


func _process(_delta: float) -> void:
	# DISABLED - CursorManager is no longer used
	return

	# Update cursor position to follow mouse with offset
	if cursor_sprite:
		cursor_sprite.position = get_viewport().get_mouse_position() + cursor_offset


## Set cursor to default state
func set_default() -> void:
	_set_cursor(CursorState.DEFAULT, CURSOR_DEFAULT)


## Set cursor to pointer state (clickable)
func set_pointer() -> void:
	_set_cursor(CursorState.POINTER, CURSOR_POINTER)


## Set cursor to error state (invalid)
func set_error() -> void:
	_set_cursor(CursorState.ERROR, CURSOR_ERROR)


## Internal function to change cursor
func _set_cursor(state: CursorState, texture: Texture2D) -> void:
	if current_state == state:
		return  # Already in this state

	current_state = state

	if cursor_sprite:
		cursor_sprite.texture = texture
		print("[CursorManager] Cursor changed to: ", state)

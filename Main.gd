extends Node2D

func _ready() -> void:
	# Set custom mouse cursor
	var cursor_texture = load("res://UI Elements/Cursors/Cursor_02.png")
	if cursor_texture:
		Input.set_custom_mouse_cursor(cursor_texture, Input.CURSOR_ARROW, Vector2(16, 16))
	else:
		push_error("Failed to load cursor image")

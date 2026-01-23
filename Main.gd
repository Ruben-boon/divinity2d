extends Node2D

func _ready() -> void:
	# Ensure default system cursor is used
	Input.set_default_cursor_shape(Input.CURSOR_ARROW)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

## Global cursor manager. Sets a single custom hardware mouse cursor for the
## whole game. It does not react to anything under the mouse.
##
## The cursor image is imported as a CompressedTexture2D, which
## Input.set_custom_mouse_cursor handles unreliably, so we rebuild a plain
## ImageTexture from its pixel data once at startup and feed that instead.
extends Node

## Source cursor image (64x64).
const CURSOR_PATH := "res://UI Elements/Cursors/Cursor_01.png"

## Display size for the cursor in pixels (source art is 64x64, far too big as a
## live cursor). The image is scaled down to this before being handed to the OS.
const CURSOR_SIZE := 48

## Where the actual "click point" sits inside the (scaled) image, top-left origin.
const HOTSPOT := Vector2(3, 2)


func _ready() -> void:
	var tex := _build_cursor_texture(CURSOR_PATH)
	if tex:
		Input.set_custom_mouse_cursor(tex, Input.CURSOR_ARROW, HOTSPOT)


## Loads the cursor image from disk, scales it to CURSOR_SIZE, and wraps it in a
## fresh ImageTexture suitable for Input.set_custom_mouse_cursor.
func _build_cursor_texture(path: String) -> ImageTexture:
	var src: Texture2D = load(path)
	if src == null:
		push_warning("[CursorManager] Failed to load cursor: " + path)
		return null
	var img: Image = src.get_image()
	if img == null:
		push_warning("[CursorManager] Cursor has no image data: " + path)
		return null
	# Decompress if needed so resizing works on plain RGBA8 pixels.
	if img.is_compressed():
		img.decompress()
	img.resize(CURSOR_SIZE, CURSOR_SIZE, Image.INTERPOLATE_LANCZOS)
	return ImageTexture.create_from_image(img)

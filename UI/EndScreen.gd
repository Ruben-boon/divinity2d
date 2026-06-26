## Full-screen victory/defeat overlay shown when the game reaches an end-state.
## Built entirely in code (like the other UI layers) so it needs no .tscn.
## Call show_victory() or show_defeat() after adding it to the tree.
class_name EndScreen
extends CanvasLayer

const VICTORY_COLOR := Color(0.4, 0.85, 0.45)
const DEFEAT_COLOR := Color(0.9, 0.35, 0.35)

var _dim: ColorRect
var _panel: PanelContainer
var _title: Label


func _init() -> void:
	layer = 128  # Above gameplay and other UI


func _ready() -> void:
	# Dimmed full-screen background that also blocks clicks to the game beneath.
	_dim = ColorRect.new()
	_dim.color = Color(0, 0, 0, 0.6)
	_dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_dim.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_dim)

	# Centered panel with title + buttons.
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	_panel = PanelContainer.new()
	center.add_child(_panel)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 48)
	margin.add_theme_constant_override("margin_right", 48)
	margin.add_theme_constant_override("margin_top", 40)
	margin.add_theme_constant_override("margin_bottom", 40)
	_panel.add_child(margin)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 24)
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	margin.add_child(vbox)

	_title = Label.new()
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title.add_theme_font_size_override("font_size", 64)
	vbox.add_child(_title)

	var retry_button := Button.new()
	retry_button.text = "Retry"
	retry_button.custom_minimum_size = Vector2(240, 56)
	retry_button.pressed.connect(_on_retry_pressed)
	vbox.add_child(retry_button)

	var quit_button := Button.new()
	quit_button.text = "Quit"
	quit_button.custom_minimum_size = Vector2(240, 56)
	quit_button.pressed.connect(_on_quit_pressed)
	vbox.add_child(quit_button)

	# Start transparent and fade in.
	_dim.modulate.a = 0.0
	center.modulate.a = 0.0
	var tween := create_tween()
	tween.set_parallel(true)
	tween.tween_property(_dim, "modulate:a", 1.0, 0.4)
	tween.tween_property(center, "modulate:a", 1.0, 0.4)


## Configures the screen for a victory.
func show_victory() -> void:
	_set_result("VICTORY", VICTORY_COLOR)


## Configures the screen for a defeat.
func show_defeat() -> void:
	_set_result("DEFEAT", DEFEAT_COLOR)


func _set_result(text: String, color: Color) -> void:
	# _ready may not have run yet if called immediately after instancing.
	if not _title:
		await ready
	_title.text = text
	_title.add_theme_color_override("font_color", color)


func _on_retry_pressed() -> void:
	get_tree().reload_current_scene()


func _on_quit_pressed() -> void:
	get_tree().quit()

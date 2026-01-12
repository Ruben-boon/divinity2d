## Tooltip that appears when hovering over enemy intents.
## Shows damage and other intent information.
class_name IntentTooltip
extends CanvasLayer

## Offset from mouse cursor.
const CURSOR_OFFSET = Vector2(20, 20)

@onready var panel: PanelContainer = $Panel
@onready var label: RichTextLabel = $Panel/MarginContainer/Label


func _ready() -> void:
	# Start hidden
	visible = false

	# Make sure panel doesn't interfere with mouse input
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(_delta: float) -> void:
	if visible:
		# Follow mouse cursor
		var mouse_pos = get_viewport().get_mouse_position()
		panel.position = mouse_pos + CURSOR_OFFSET


## Shows tooltip for an intent.
func show_intent(intent: Intent) -> void:
	if not intent or not intent.is_valid():
		hide_tooltip()
		return

	var info = intent.get_preview_info()
	var text = ""

	# Build tooltip text
	if info.has("type"):
		text += "[b]" + info["type"] + " Attack[/b]\n"

	text += "Damage: " + str(info["damage"]) + "\n"
	text += "Target: " + str(info["target_cell"])

	if info.has("range"):
		text += "\nRange: " + str(info["range"])

	label.text = text
	visible = true


## Hides the tooltip.
func hide_tooltip() -> void:
	visible = false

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


## Shows tooltip for multiple intents targeting the same cell.
func show_intents(intents: Array) -> void:
	if intents.is_empty():
		hide_tooltip()
		return

	# Filter out invalid intents
	var valid_intents = []
	for intent in intents:
		if intent and intent.is_valid():
			valid_intents.append(intent)

	if valid_intents.is_empty():
		hide_tooltip()
		return

	var text = "[b]Multiple Attacks Incoming![/b]\n\n"
	var total_damage = 0

	for i in range(valid_intents.size()):
		var intent = valid_intents[i]
		var info = intent.get_preview_info()

		# Add attack info
		text += "[color=yellow]" + str(i + 1) + ".[/color] "
		if info.has("type"):
			text += info["type"] + " Attack"
		text += " (" + str(info["damage"]) + " dmg)\n"

		# Add caster name if available
		if intent.caster and intent.caster.unit_name:
			text += "   From: " + intent.caster.unit_name + "\n"

		total_damage += info.get("damage", 0)

	text += "\n[b]Total Damage: " + str(total_damage) + "[/b]"

	label.text = text
	visible = true


## Hides the tooltip.
func hide_tooltip() -> void:
	visible = false

## Tooltip that appears when hovering over enemy intents.
## Shows damage and other intent information.
class_name IntentTooltip
extends CanvasLayer

## Offset from mouse cursor.
const CURSOR_OFFSET = Vector2(20, 20)

@onready var panel: PanelContainer = $Panel
@onready var attack_type_label: Label = $Panel/MarginContainer/VBoxContainer/AttackTypeLabel
@onready var damage_label: Label = $Panel/MarginContainer/VBoxContainer/DamageLabel
@onready var warning_label: Label = $Panel/MarginContainer/VBoxContainer/WarningLabel
@onready var effects_label: Label = $Panel/MarginContainer/VBoxContainer/EffectsLabel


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

	# Check if this is an ability intent
	if info.has("is_ability") and info["is_ability"]:
		# Show ability-specific information
		attack_type_label.text = info.get("ability_name", "Ability")

		# For self-buffs with no damage, show description instead
		if info.get("damage", 0) == 0:
			damage_label.text = info.get("description", "Self-buff ability")
		else:
			damage_label.text = "Damage: " + str(info["damage"])

		# Check for effects
		if info.has("effects") and not info["effects"].is_empty():
			effects_label.text = "Effects: " + ", ".join(info["effects"])
			effects_label.visible = true
		else:
			effects_label.visible = false
	else:
		# Standard attack display
		# Set attack type
		if info.has("type"):
			attack_type_label.text = info["type"] + " Attack"
		else:
			attack_type_label.text = "Attack"

		# Set damage
		damage_label.text = "Damage: " + str(info["damage"])

		# Check for opportunity strike warning (melee attacks)
		if info.has("is_opportunity_strike") and info["is_opportunity_strike"]:
			warning_label.text = "⚠ Opportunity Strike!"
			warning_label.visible = true
		else:
			warning_label.visible = false

		# Check for effects (for future use)
		if info.has("effects") and not info["effects"].is_empty():
			effects_label.text = "Effects: " + ", ".join(info["effects"])
			effects_label.visible = true
		else:
			effects_label.visible = false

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

	# For multiple intents, build a summary
	var total_damage = 0
	var attack_types = []
	var has_opportunity_strike = false

	for intent in valid_intents:
		var info = intent.get_preview_info()
		total_damage += info.get("damage", 0)

		if info.has("type"):
			var type_str = info["type"]
			if intent.caster and intent.caster.unit_name:
				type_str += " (" + intent.caster.unit_name + ")"
			attack_types.append(type_str)

		# Check if any intent is an opportunity strike
		if info.has("is_opportunity_strike") and info["is_opportunity_strike"]:
			has_opportunity_strike = true

	# Set labels for multiple attacks
	attack_type_label.text = "Multiple Attacks!"

	damage_label.text = "Total Damage: " + str(total_damage)

	# Show opportunity strike warning if any melee attack
	if has_opportunity_strike:
		warning_label.text = "⚠ Opportunity Strike!"
		warning_label.visible = true
	else:
		warning_label.visible = false

	# Show attack breakdown in effects label
	if not attack_types.is_empty():
		effects_label.text = "\n".join(attack_types)
		effects_label.visible = true
	else:
		effects_label.visible = false

	visible = true


## Hides the tooltip.
func hide_tooltip() -> void:
	visible = false

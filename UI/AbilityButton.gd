## Individual ability button in the ability bar (WoW-style icon button).
## Shows only the icon by default, displays tooltip on hover.
class_name AbilityButton
extends Control

## Emitted when this button is clicked
signal ability_clicked(ability: Ability)

## The ability this button represents
var ability: Ability = null
## The unit that owns this ability
var owner_unit: Unit = null

## UI elements
@onready var placeholder_color: ColorRect = $PlaceholderColor
@onready var placeholder_label: Label = $PlaceholderColor/PlaceholderLabel
@onready var icon_button: TextureButton = $IconButton
@onready var cooldown_overlay: Panel = $IconButton/CooldownOverlay
@onready var cooldown_number: Label = $IconButton/CooldownOverlay/CooldownLabel
@onready var tooltip: PanelContainer = $Tooltip
@onready var tooltip_name: Label = $Tooltip/MarginContainer/VBoxContainer/AbilityNameLabel
@onready var tooltip_description: Label = $Tooltip/MarginContainer/VBoxContainer/DescriptionLabel
@onready var tooltip_ap: Label = $Tooltip/MarginContainer/VBoxContainer/APCostLabel
@onready var tooltip_cooldown: Label = $Tooltip/MarginContainer/VBoxContainer/CooldownLabel
@onready var tooltip_range: Label = $Tooltip/MarginContainer/VBoxContainer/RangeLabel


func _ready() -> void:
	if icon_button:
		icon_button.pressed.connect(_on_button_pressed)
		icon_button.mouse_entered.connect(_on_mouse_entered)
		icon_button.mouse_exited.connect(_on_mouse_exited)

		# Apply irregular border shader
		_apply_border_shader()


## Sets up the button with an ability and owner
func setup(p_ability: Ability, p_owner: Unit) -> void:
	ability = p_ability
	owner_unit = p_owner

	if not ability or not owner_unit:
		return

	# Set icon texture or show placeholder
	if icon_button:
		if ability.icon:
			icon_button.texture_normal = ability.icon
			if placeholder_color:
				placeholder_color.visible = false
		else:
			# No icon - show colored placeholder
			icon_button.texture_normal = null
			if placeholder_color:
				placeholder_color.visible = true
				# Random color based on ability name for variety
				var hash_val = ability.ability_name.hash()
				var hue = float(hash_val % 360) / 360.0
				placeholder_color.color = Color.from_hsv(hue, 0.5, 0.6)

			# Show first letter of ability name
			if placeholder_label and ability.ability_name.length() > 0:
				placeholder_label.text = ability.ability_name.substr(0, 1).to_upper()

	# Set tooltip content
	if tooltip_name:
		tooltip_name.text = ability.ability_name

	if tooltip_description:
		tooltip_description.text = ability.description if ability.description else "No description available."

	if tooltip_ap:
		tooltip_ap.text = "AP Cost: %d" % ability.action_point_cost

	if tooltip_range:
		tooltip_range.text = "Range: %d" % ability.range

	# Initial refresh
	refresh()


## Refreshes button state (enabled/disabled, cooldown display)
func refresh() -> void:
	if not ability or not owner_unit:
		return

	# Check if ability can be used
	var game_state = _get_current_game_state()
	var can_use = ability.can_use(owner_unit, game_state) if game_state else false

	# Check if player has enough AP (only for PlayerUnit)
	var has_enough_ap = true
	if owner_unit.has_method("can_afford"):
		has_enough_ap = owner_unit.can_afford(ability.action_point_cost)

	# Update button state
	if icon_button:
		icon_button.disabled = not can_use

	# Update cooldown overlay
	if cooldown_overlay and cooldown_number:
		if ability.current_cooldown > 0:
			cooldown_overlay.visible = true
			cooldown_overlay.modulate = Color(0, 0, 0, 0.7)  # Dark overlay
			cooldown_number.text = str(ability.current_cooldown)

			# Update tooltip cooldown
			if tooltip_cooldown:
				tooltip_cooldown.text = "Cooldown: %d turns" % ability.current_cooldown
				tooltip_cooldown.visible = true
		else:
			cooldown_overlay.visible = false
			if tooltip_cooldown:
				tooltip_cooldown.visible = false



## Show tooltip on hover
func _on_mouse_entered() -> void:
	if tooltip:
		tooltip.visible = true


## Hide tooltip when mouse leaves
func _on_mouse_exited() -> void:
	if tooltip:
		tooltip.visible = false


## Called when button is clicked
func _on_button_pressed() -> void:
	if ability and owner_unit:
		emit_signal("ability_clicked", ability)


## Gets current game state (helper for can_use check)
func _get_current_game_state() -> GameState:
	# Find GameBoard in scene tree
	var game_board = get_tree().root.get_node_or_null("Main/GameBoard")
	if not game_board:
		return null

	# Build game state
	var all_units = game_board.get_all_units()
	var grid = game_board.grid
	var round_num = game_board.turn_manager.round_number if game_board.turn_manager else 1

	return GameState.new(all_units, grid, round_num)


## Applies the irregular border shader to the icon button
func _apply_border_shader() -> void:
	# Load the border shader
	var shader = load("res://UI/AbilityButtonBorder.gdshader")
	if not shader:
		push_error("Failed to load AbilityButtonBorder.gdshader")
		return

	# Create shader material
	var shader_material = ShaderMaterial.new()
	shader_material.shader = shader

	# Configure border appearance
	shader_material.set_shader_parameter("border_color", Color(0.1, 0.1, 0.1, 1.0))  # Very dark gray (almost black) border
	shader_material.set_shader_parameter("border_width", 0.08)  # Border thickness
	shader_material.set_shader_parameter("roughness", 0.8)  # How irregular the edge is
	shader_material.set_shader_parameter("noise_scale", 10.0)  # Detail of irregularity
	shader_material.set_shader_parameter("corner_radius", 0.15)  # Rounded corners

	# Apply to icon button
	if icon_button:
		icon_button.material = shader_material

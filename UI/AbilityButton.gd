## Individual ability button in the ability bar (WoW-style icon button).
## Shows only the icon by default, displays tooltip on hover.
class_name AbilityButton
extends Control

## Emitted when this button is clicked
signal ability_clicked(ability: Ability, button: AbilityButton)
## Emitted when mouse enters this button (for ability range preview)
signal ability_hovered(ability: Ability, button: AbilityButton)
## Emitted when mouse leaves this button
signal ability_unhovered(ability: Ability, button: AbilityButton)

## The ability this button represents
var ability: Ability = null
## The unit that owns this ability
var owner_unit: Unit = null
## Whether this ability is currently selected (in targeting mode)
var is_selected: bool = false

## UI elements
@onready var border_bg: Panel = $BorderBackground
@onready var placeholder_color: ColorRect = $PlaceholderColor
@onready var placeholder_label: Label = $PlaceholderColor/PlaceholderLabel
@onready var icon_button: TextureButton = $IconButton
@onready var hotkey_label: Label = $HotkeyLabel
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

	# Setup irregular border style
	_setup_irregular_border()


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
		# Show range as "min-max" if there's a minimum, otherwise just "max"
		if ability.min_range > 0:
			tooltip_range.text = "Range: %d-%d" % [ability.min_range, ability.range]
		else:
			tooltip_range.text = "Range: %d" % ability.range

	# Initial refresh
	refresh()


## Sets the number-key hotkey label shown on this button.
## An empty string hides the label (for slots beyond the hotkey range).
func set_hotkey(hotkey: String) -> void:
	if not hotkey_label:
		return
	hotkey_label.text = hotkey
	hotkey_label.visible = hotkey != ""


## Refreshes button state (enabled/disabled, cooldown display)
func refresh() -> void:
	if not ability or not owner_unit:
		print("[AbilityButton] refresh() - No ability or owner_unit")
		return

	# Check if ability can be used
	var game_state = _get_current_game_state()
	var can_use = ability.can_use(owner_unit, game_state) if game_state else false

	# Check if player has enough AP (only for PlayerUnit)
	var has_enough_ap = true
	if owner_unit.has_method("can_afford"):
		has_enough_ap = owner_unit.can_afford(ability.action_point_cost)

	# Ability is usable only if both conditions are met
	var is_usable = can_use and has_enough_ap

	print("[AbilityButton] refresh() - Ability: %s, can_use: %s, has_enough_ap: %s, is_usable: %s, cooldown: %d" % [
		ability.ability_name,
		can_use,
		has_enough_ap,
		is_usable,
		ability.current_cooldown
	])

	# Update button state
	if icon_button:
		icon_button.disabled = not is_usable

		# Visual feedback: reduce opacity when disabled (not on cooldown)
		# Only modulate icon_button and placeholder_color, NOT the entire Control (keeps tooltip at full opacity)
		if not is_usable and ability.current_cooldown == 0:
			print("[AbilityButton] Setting %s to DISABLED (0.4 opacity)" % ability.ability_name)
			icon_button.modulate = Color(1.0, 1.0, 1.0, 0.4)
			if placeholder_color:
				placeholder_color.modulate = Color(1.0, 1.0, 1.0, 0.4)
			if border_bg:
				border_bg.modulate = Color(1.0, 1.0, 1.0, 0.4)
		elif not is_selected:
			print("[AbilityButton] Setting %s to ENABLED (1.0 opacity)" % ability.ability_name)
			icon_button.modulate = Color(1.0, 1.0, 1.0, 1.0)
			if placeholder_color:
				placeholder_color.modulate = Color(1.0, 1.0, 1.0, 1.0)
			if border_bg:
				border_bg.modulate = Color(1.0, 1.0, 1.0, 1.0)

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

	# Change cursor to pointer when hovering ability button
	if icon_button and not icon_button.disabled:
		pass # CursorManager.set_pointer()

	# Emit hover signal for ability range preview (only if ability can be used)
	if ability and owner_unit and icon_button and not icon_button.disabled:
		emit_signal("ability_hovered", ability, self)


## Hide tooltip when mouse leaves
func _on_mouse_exited() -> void:
	if tooltip:
		tooltip.visible = false

	# Reset cursor to default when leaving ability button
	pass # CursorManager.set_default()

	# Emit unhover signal to clear ability range preview
	if ability and owner_unit:
		emit_signal("ability_unhovered", ability, self)


## Called when button is clicked
func _on_button_pressed() -> void:
	if ability and owner_unit:
		emit_signal("ability_clicked", ability, self)


## Triggers this ability as if the button were clicked (used by number-key hotkeys).
## Ignored when the button is disabled (on cooldown / not enough AP / unusable).
func trigger() -> void:
	if icon_button and icon_button.disabled:
		return
	_on_button_pressed()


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


## Sets up irregular border using StyleBox (no shader needed)
func _setup_irregular_border() -> void:
	if not border_bg:
		return

	# Create a StyleBoxFlat with irregular appearance
	var style = StyleBoxFlat.new()

	# Dark border color (almost black)
	style.bg_color = Color(0.05, 0.05, 0.05, 1.0)

	# Border settings
	style.border_color = Color(0.1, 0.1, 0.1, 1.0)
	style.set_border_width_all(3)

	# Rounded corners for irregular look
	style.corner_radius_top_left = 8
	style.corner_radius_top_right = 6
	style.corner_radius_bottom_left = 7
	style.corner_radius_bottom_right = 9

	# Add some anti-aliasing for smoother edges
	style.anti_aliasing = true
	style.anti_aliasing_size = 2

	# Apply to border background
	border_bg.add_theme_stylebox_override("panel", style)


## Sets the selected state of this button (visual feedback for targeting mode)
func set_selected(selected: bool) -> void:
	is_selected = selected

	if not icon_button:
		return

	# Set pivot to center for scaling from center
	pivot_offset = size / 2.0

	# Animate the transition
	var tween = create_tween()
	tween.set_parallel(true)
	tween.set_ease(Tween.EASE_OUT)
	tween.set_trans(Tween.TRANS_CUBIC)

	if selected:
		# SELECTED STATE: Scaled up, bright glow
		# Scale up to 1.15x
		tween.tween_property(self, "scale", Vector2(1.15, 1.15), 0.2)

		# Add warm glow effect - modulate icon_button only (not tooltip!)
		tween.tween_property(icon_button, "modulate", Color(1.3, 1.2, 1.0, 1.0), 0.2)

		# Change border to warm beige when selected
		if border_bg:
			var selected_style = StyleBoxFlat.new()
			selected_style.bg_color = Color(0.96, 0.87, 0.70, 1.0)  # Beige
			selected_style.set_border_width_all(4)
			selected_style.border_color = Color(0.9, 0.8, 0.6, 1.0)
			selected_style.corner_radius_top_left = 8
			selected_style.corner_radius_top_right = 6
			selected_style.corner_radius_bottom_left = 7
			selected_style.corner_radius_bottom_right = 9
			selected_style.anti_aliasing = true
			selected_style.anti_aliasing_size = 2
			border_bg.add_theme_stylebox_override("panel", selected_style)

	else:
		# NORMAL STATE: Normal scale, check if disabled
		# Scale back to normal
		tween.tween_property(self, "scale", Vector2(1.0, 1.0), 0.2)

		# Restore border to dark
		if border_bg:
			_setup_irregular_border()

		# Restore normal appearance - respect disabled state (modulate icon_button only!)
		if icon_button.disabled and ability and ability.current_cooldown == 0:
			# Keep the disabled opacity
			tween.tween_property(icon_button, "modulate", Color(1.0, 1.0, 1.0, 0.4), 0.2)
			if border_bg:
				tween.tween_property(border_bg, "modulate", Color(1.0, 1.0, 1.0, 0.4), 0.2)
		else:
			# Restore full opacity
			tween.tween_property(icon_button, "modulate", Color(1.0, 1.0, 1.0, 1.0), 0.2)
			if border_bg:
				tween.tween_property(border_bg, "modulate", Color(1.0, 1.0, 1.0, 1.0), 0.2)

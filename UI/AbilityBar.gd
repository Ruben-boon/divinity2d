## UI panel displaying the current unit's abilities at the bottom of the screen.
## Shows ability buttons with icons, names, cooldowns, and AP costs.
class_name AbilityBar
extends CanvasLayer

## Emitted when player clicks an ability button
signal ability_selected(ability: Ability)
## Emitted when player hovers over an ability button (for range preview)
signal ability_hovered(ability: Ability)
## Emitted when player stops hovering over an ability button
signal ability_unhovered(ability: Ability)
## Emitted when player clicks the always-present Movement button (cancels ability targeting, returns to movement mode)
signal movement_selected()

## Reference to the current unit whose abilities are displayed
var current_unit: Unit = null

## Container for ability buttons
@onready var ability_container: HBoxContainer = $Panel/MarginContainer/VBoxContainer/AbilityContainer

## AP indicator elements
@onready var ap_indicator: TextureButton = $APIndicator
@onready var ap_label: Label = $APIndicator/APLabel

## End turn button
@onready var end_turn_button: TextureButton = $EndTurnButton

## Preload ability button scene
const AbilityButtonScene = preload("res://UI/AbilityButton.tscn")

## Array of current ability button instances
var ability_buttons: Array[Node] = []

## Currently selected ability button (for targeting mode)
var selected_button: AbilityButton = null

## The always-present Movement button (last slot in the ability container)
var movement_button: Button = null

## Slot size used for the Movement button (matches AbilityButton minimum size)
const MOVEMENT_BUTTON_SIZE := Vector2(64, 64)


func _ready() -> void:
	visible = false

	EventBus.turn_started.connect(_on_turn_started)
	EventBus.turn_ended.connect(_on_turn_ended)
	EventBus.action_points_changed.connect(_on_action_points_changed)

	# Connect end turn button
	end_turn_button.pressed.connect(_on_end_turn_pressed)
	end_turn_button.mouse_entered.connect(_on_end_turn_button_mouse_entered)
	end_turn_button.mouse_exited.connect(_on_end_turn_button_mouse_exited)

	# Hide AP indicator initially (only shown for player units)
	ap_indicator.visible = false


## Shows the ability bar for the specified unit
func show_abilities(unit: Unit) -> void:
	if not unit:
		hide_abilities()
		return

	current_unit = unit
	_clear_ability_buttons()

	# Get abilities to display (all of the unit's abilities)
	var abilities_to_show: Array[Ability] = []
	abilities_to_show.assign(unit.abilities)

	# Create buttons for each ability
	var slot_index := 0
	for ability in abilities_to_show:
		var button = AbilityButtonScene.instantiate()
		if not button:
			continue

		ability_container.add_child(button)
		ability_buttons.append(button)

		# Setup button - call_deferred ensures the node is ready
		button.call_deferred("setup", ability, unit)
		# Assign a number-key hotkey to slots 1-9 (0 for a 10th slot); none beyond that
		var hotkey := _slot_hotkey_label(slot_index)
		button.call_deferred("set_hotkey", hotkey)
		button.ability_clicked.connect(_on_ability_clicked)
		button.ability_hovered.connect(_on_ability_hovered)
		button.ability_unhovered.connect(_on_ability_unhovered)
		slot_index += 1

	# Always add the Movement button in the last slot
	_create_movement_button()

	# Update AP indicator for player units
	update_ap_indicator()

	visible = true


## Hides the ability bar
func hide_abilities() -> void:
	visible = false
	current_unit = null
	_clear_ability_buttons()


## Updates all ability button states (cooldowns, AP costs, availability)
func refresh_buttons() -> void:
	if not current_unit:
		return

	for button in ability_buttons:
		if button.has_method("refresh"):
			button.refresh()


## Greys out abilities that wouldn't be affordable if `amount` AP were spent
## elsewhere first (used to preview a hovered movement destination's cost).
func set_simulated_ap_spent(amount: int) -> void:
	for button in ability_buttons:
		if button.has_method("set_simulated_ap_spent"):
			button.set_simulated_ap_spent(amount)


## Marks a specific ability as selected (for visual feedback)
func set_ability_selected(ability: Ability, selected: bool) -> void:
	# Only select the specific button that was clicked (stored in selected_button)
	# This prevents multiple copies of the same ability from all selecting
	for button in ability_buttons:
		if button == selected_button and selected:
			# This is the button that was clicked
			if button.has_method("set_selected"):
				button.set_selected(true)
		else:
			# Deselect all other buttons
			if button.has_method("set_selected"):
				button.set_selected(false)


## Clears all ability selections
func clear_selections() -> void:
	selected_button = null
	for button in ability_buttons:
		if button.has_method("set_selected"):
			button.set_selected(false)


## Clears all ability buttons (and the movement button)
func _clear_ability_buttons() -> void:
	selected_button = null
	for button in ability_buttons:
		button.queue_free()
	ability_buttons.clear()

	if movement_button:
		movement_button.queue_free()
		movement_button = null


## Creates the always-present Movement button as the last slot in the ability container.
## Clicking it cancels any active ability targeting and returns to movement mode.
func _create_movement_button() -> void:
	movement_button = Button.new()
	movement_button.custom_minimum_size = MOVEMENT_BUTTON_SIZE
	movement_button.text = "Move\n[R]"
	movement_button.tooltip_text = "Movement (R)"
	movement_button.focus_mode = Control.FOCUS_NONE

	# Match the dark, rounded look of the ability buttons
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.12, 0.18, 0.28, 1.0)
	style.border_color = Color(0.4, 0.55, 0.8, 1.0)
	style.set_border_width_all(3)
	style.corner_radius_top_left = 8
	style.corner_radius_top_right = 6
	style.corner_radius_bottom_left = 7
	style.corner_radius_bottom_right = 9
	style.anti_aliasing = true
	movement_button.add_theme_stylebox_override("normal", style)
	movement_button.add_theme_stylebox_override("hover", style)
	movement_button.add_theme_stylebox_override("pressed", style)
	movement_button.add_theme_font_size_override("font_size", 14)

	ability_container.add_child(movement_button)
	# Always keep it in the last slot
	ability_container.move_child(movement_button, ability_container.get_child_count() - 1)

	movement_button.pressed.connect(_on_movement_pressed)


## Called when the Movement button is pressed
func _on_movement_pressed() -> void:
	emit_signal("movement_selected")


## Returns the hotkey label for an ability slot (0-based index).
## Slots 0-8 → "1".."9", slot 9 → "0", beyond that → "" (no hotkey).
func _slot_hotkey_label(slot_index: int) -> String:
	if slot_index < 9:
		return str(slot_index + 1)
	elif slot_index == 9:
		return "0"
	return ""


## Keyboard hotkeys: number keys trigger ability slots, R triggers Movement.
func _unhandled_input(event: InputEvent) -> void:
	if not visible or not current_unit:
		return
	if not (event is InputEventKey and event.pressed and not event.echo):
		return

	# Movement hotkey (R)
	if event.keycode == KEY_R:
		if movement_button:
			emit_signal("movement_selected")
			get_viewport().set_input_as_handled()
		return

	# Ability slot hotkeys: 1-9 then 0 (maps to slots 0-9)
	var slot := _keycode_to_slot(event.keycode)
	if slot >= 0 and slot < ability_buttons.size():
		var button = ability_buttons[slot]
		if button and button.has_method("trigger"):
			button.trigger()
			get_viewport().set_input_as_handled()


## Maps a number-row keycode to a 0-based ability slot index, or -1 if not a slot key.
func _keycode_to_slot(keycode: int) -> int:
	if keycode >= KEY_1 and keycode <= KEY_9:
		return keycode - KEY_1
	if keycode == KEY_0:
		return 9
	return -1


## Called when an ability button is clicked
func _on_ability_clicked(ability: Ability, button: AbilityButton) -> void:
	# Store which button was clicked for proper selection tracking
	selected_button = button
	emit_signal("ability_selected", ability)


## Called when an ability button is hovered
func _on_ability_hovered(ability: Ability, button: AbilityButton) -> void:
	emit_signal("ability_hovered", ability)


## Called when an ability button is unhovered
func _on_ability_unhovered(ability: Ability, button: AbilityButton) -> void:
	emit_signal("ability_unhovered", ability)


## Called when a unit's turn starts
func _on_turn_started(unit: Unit) -> void:
	if unit.team == Unit.Team.PLAYER:
		show_abilities(unit)
	else:
		hide_abilities()


## Called when a unit's turn ends
func _on_turn_ended(unit: Unit) -> void:
	# Keep visible but disable buttons during enemy turns
	pass


## Called when any unit's action points change
func _on_action_points_changed(unit: Unit, current_ap: int, max_ap: int) -> void:
	if unit == current_unit:
		refresh_buttons()
		update_ap_indicator()


## Updates the AP indicator display
func update_ap_indicator() -> void:
	if not current_unit or current_unit.team != Unit.Team.PLAYER:
		ap_indicator.visible = false
		return

	ap_indicator.visible = true
	ap_label.text = "%d/%d" % [current_unit.current_action_points, current_unit.max_action_points]


## Called when the End Turn button is pressed
func _on_end_turn_pressed() -> void:
	if not current_unit or current_unit.team != Unit.Team.PLAYER:
		return

	# Get GameBoard reference (it's in the scene tree)
	var game_board = get_tree().get_first_node_in_group("gameboard")
	if game_board and game_board.has_method("get"):
		var turn_manager = game_board.turn_manager
		if turn_manager:
			print("[AbilityBar] End Turn button pressed - ending turn...")
			turn_manager.advance_turn()


## Called when mouse enters the End Turn button
func _on_end_turn_button_mouse_entered() -> void:
	if not end_turn_button.disabled:
		pass # CursorManager.set_pointer()


## Called when mouse exits the End Turn button
func _on_end_turn_button_mouse_exited() -> void:
	pass # CursorManager.set_default()

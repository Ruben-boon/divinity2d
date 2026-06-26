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
	for ability in abilities_to_show:
		var button = AbilityButtonScene.instantiate()
		if not button:
			continue

		ability_container.add_child(button)
		ability_buttons.append(button)

		# Setup button - call_deferred ensures the node is ready
		button.call_deferred("setup", ability, unit)
		button.ability_clicked.connect(_on_ability_clicked)
		button.ability_hovered.connect(_on_ability_hovered)
		button.ability_unhovered.connect(_on_ability_unhovered)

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


## Clears all ability buttons
func _clear_ability_buttons() -> void:
	selected_button = null
	for button in ability_buttons:
		button.queue_free()
	ability_buttons.clear()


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

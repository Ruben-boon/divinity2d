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

## Card deck counter labels (created dynamically)
var deck_label: Label = null
var discard_label: Label = null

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

	# Connect card system events
	EventBus.card_drawn.connect(_on_card_drawn)
	EventBus.card_discarded.connect(_on_card_discarded)
	EventBus.deck_shuffled.connect(_on_deck_shuffled)

	# Connect end turn button
	end_turn_button.pressed.connect(_on_end_turn_pressed)
	end_turn_button.mouse_entered.connect(_on_end_turn_button_mouse_entered)
	end_turn_button.mouse_exited.connect(_on_end_turn_button_mouse_exited)

	# Hide AP indicator initially (only shown for player units)
	ap_indicator.visible = false

	# Create deck counter labels
	_create_deck_counter_labels()


## Shows the ability bar for the specified unit
func show_abilities(unit: Unit) -> void:
	if not unit:
		hide_abilities()
		return

	current_unit = unit
	_clear_ability_buttons()

	# Get abilities to display
	var abilities_to_show: Array[Ability] = []

	# For PlayerUnits with card system, show only hand
	if unit is PlayerUnit and unit.team_card_deck:
		abilities_to_show = unit.team_card_deck.hand.duplicate()
		if OS.is_debug_build():
			print("[AbilityBar] Showing %d cards from hand" % abilities_to_show.size())
	else:
		# For other units (EnemyUnit), show all abilities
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

	# Update deck counter for player units
	update_deck_counter()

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


## Creates the deck counter labels and positions them
func _create_deck_counter_labels() -> void:
	# ===== DECK LABEL (LEFT) =====
	deck_label = Label.new()
	deck_label.name = "DeckLabel"

	# Position it to the left of the AP indicator
	deck_label.anchors_preset = Control.PRESET_TOP_LEFT
	deck_label.anchor_left = 0.5
	deck_label.anchor_top = 1.0
	deck_label.anchor_right = 0.5
	deck_label.anchor_bottom = 1.0
	deck_label.offset_left = -500  # Left of AP indicator
	deck_label.offset_top = -90
	deck_label.offset_right = -420
	deck_label.offset_bottom = -60
	deck_label.grow_horizontal = Control.GROW_DIRECTION_END
	deck_label.grow_vertical = Control.GROW_DIRECTION_BEGIN

	# Styling
	deck_label.add_theme_color_override("font_color", Color.WHITE)
	deck_label.add_theme_color_override("font_outline_color", Color.BLACK)
	deck_label.add_theme_constant_override("outline_size", 6)
	deck_label.add_theme_font_size_override("font_size", 16)
	deck_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	deck_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER

	# Initial text
	deck_label.text = "Deck: 0"
	deck_label.visible = false

	# Add to scene
	add_child(deck_label)

	# ===== DISCARD LABEL (RIGHT) =====
	discard_label = Label.new()
	discard_label.name = "DiscardLabel"

	# Position it to the right of the End Turn button
	discard_label.anchors_preset = Control.PRESET_TOP_LEFT
	discard_label.anchor_left = 0.5
	discard_label.anchor_top = 1.0
	discard_label.anchor_right = 0.5
	discard_label.anchor_bottom = 1.0
	discard_label.offset_left = 410  # Right of End Turn button
	discard_label.offset_top = -90
	discard_label.offset_right = 510
	discard_label.offset_bottom = -60
	discard_label.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	discard_label.grow_vertical = Control.GROW_DIRECTION_BEGIN

	# Styling
	discard_label.add_theme_color_override("font_color", Color.WHITE)
	discard_label.add_theme_color_override("font_outline_color", Color.BLACK)
	discard_label.add_theme_constant_override("outline_size", 6)
	discard_label.add_theme_font_size_override("font_size", 16)
	discard_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	discard_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER

	# Initial text
	discard_label.text = "Discard: 0"
	discard_label.visible = false

	# Add to scene
	add_child(discard_label)


## Updates the deck counter labels with current stats
func update_deck_counter() -> void:
	if not current_unit or not current_unit is PlayerUnit:
		if deck_label:
			deck_label.visible = false
		if discard_label:
			discard_label.visible = false
		return

	var player_unit = current_unit as PlayerUnit
	if not player_unit.team_card_deck:
		if deck_label:
			deck_label.visible = false
		if discard_label:
			discard_label.visible = false
		return

	var stats = player_unit.team_card_deck.get_stats()

	# Update deck label (left)
	if deck_label:
		deck_label.text = "Deck: %d" % stats.draw
		deck_label.visible = true

	# Update discard label (right)
	if discard_label:
		discard_label.text = "Discard: %d" % stats.discard
		discard_label.visible = true


## Called when a card is drawn
func _on_card_drawn(unit: Unit, card: Ability) -> void:
	# With shared team deck, refresh if current unit is on the same team
	if current_unit and current_unit is PlayerUnit and unit and unit.team == current_unit.team:
		# Rebuild ability bar to show new hand
		show_abilities(current_unit)


## Called when a card is discarded
func _on_card_discarded(unit: Unit, card: Ability) -> void:
	# With shared team deck, refresh if current unit is on the same team
	if current_unit and current_unit is PlayerUnit and unit and unit.team == current_unit.team:
		# Rebuild ability bar to show new hand
		show_abilities(current_unit)


## Called when deck is shuffled
func _on_deck_shuffled(unit: Unit) -> void:
	# With shared team deck, refresh if current unit is on the same team
	if current_unit and current_unit is PlayerUnit and unit and unit.team == current_unit.team:
		update_deck_counter()

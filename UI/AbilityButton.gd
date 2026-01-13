## Individual ability button in the ability bar.
## Shows ability icon, name, AP cost, and cooldown.
class_name AbilityButton
extends PanelContainer

## Emitted when this button is clicked
signal ability_clicked(ability: Ability)

## The ability this button represents
var ability: Ability = null
## The unit that owns this ability
var owner_unit: Unit = null

## UI elements
@onready var button: Button = $MarginContainer/VBoxContainer/Button
@onready var ability_name_label: Label = $MarginContainer/VBoxContainer/AbilityNameLabel
@onready var ap_cost_label: Label = $MarginContainer/VBoxContainer/EnergyCostLabel
@onready var cooldown_label: Label = $MarginContainer/VBoxContainer/CooldownLabel


func _ready() -> void:
	if button:
		button.pressed.connect(_on_button_pressed)


## Sets up the button with an ability and owner
func setup(p_ability: Ability, p_owner: Unit) -> void:
	ability = p_ability
	owner_unit = p_owner

	if not ability or not owner_unit:
		return

	# Set ability name
	if ability_name_label:
		ability_name_label.text = ability.ability_name

	# Set action point cost
	if ap_cost_label:
		ap_cost_label.text = "%d AP" % ability.action_point_cost

	# Set icon (if available)
	if button and ability.icon:
		button.icon = ability.icon

	# Initial refresh
	refresh()


## Refreshes button state (enabled/disabled, cooldown display)
func refresh() -> void:
	if not ability or not owner_unit:
		return

	# Check if ability can be used
	var game_state = _get_current_game_state()
	var can_use = ability.can_use(owner_unit, game_state) if game_state else false

	# Update button state
	if button:
		button.disabled = not can_use

	# Update cooldown display
	if cooldown_label:
		if ability.current_cooldown > 0:
			cooldown_label.text = "Cooldown: %d" % ability.current_cooldown
			cooldown_label.visible = true
		else:
			cooldown_label.visible = false

	# Update visual style
	if can_use:
		modulate = Color(1.0, 1.0, 1.0, 1.0)  # Full opacity
	else:
		modulate = Color(0.6, 0.6, 0.6, 0.8)  # Dimmed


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

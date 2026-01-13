## UI panel displaying the current unit's abilities at the bottom of the screen.
## Shows ability buttons with icons, names, cooldowns, and AP costs.
class_name AbilityBar
extends CanvasLayer

## Emitted when player clicks an ability button
signal ability_selected(ability: Ability)

## Reference to the current unit whose abilities are displayed
var current_unit: Unit = null

## Container for ability buttons
@onready var ability_container: HBoxContainer = $Panel/MarginContainer/VBoxContainer/AbilityContainer
@onready var unit_name_label: Label = $Panel/MarginContainer/VBoxContainer/UnitNameLabel
@onready var energy_label: Label = $Panel/MarginContainer/VBoxContainer/EnergyLabel

## Preload ability button scene
const AbilityButtonScene = preload("res://UI/AbilityButton.tscn")

## Array of current ability button instances
var ability_buttons: Array[Node] = []


func _ready() -> void:
	# Start hidden
	visible = false

	# Connect to turn events
	EventBus.turn_started.connect(_on_turn_started)
	EventBus.turn_ended.connect(_on_turn_ended)
	EventBus.action_points_changed.connect(_on_action_points_changed)


## Shows the ability bar for the specified unit
func show_abilities(unit: Unit) -> void:
	if not unit:
		hide_abilities()
		return

	current_unit = unit

	# Update unit info
	unit_name_label.text = unit.unit_name
	_update_energy_display()

	# Clear existing buttons
	_clear_ability_buttons()

	# Create buttons for each ability
	for ability in unit.abilities:
		var button = AbilityButtonScene.instantiate()
		ability_container.add_child(button)
		ability_buttons.append(button)

		# Setup button
		button.setup(ability, unit)
		button.ability_clicked.connect(_on_ability_clicked)

	visible = true

	if OS.is_debug_build():
		print("[AbilityBar] Showing abilities for ", unit.unit_name, " (", unit.abilities.size(), " abilities)")


## Hides the ability bar
func hide_abilities() -> void:
	visible = false
	current_unit = null
	_clear_ability_buttons()


## Updates all ability button states (cooldowns, AP costs, availability)
func refresh_buttons() -> void:
	if not current_unit:
		return

	_update_energy_display()

	for button in ability_buttons:
		if button.has_method("refresh"):
			button.refresh()


## Clears all ability buttons
func _clear_ability_buttons() -> void:
	for button in ability_buttons:
		button.queue_free()
	ability_buttons.clear()


## Updates the action points display label
func _update_energy_display() -> void:
	if current_unit and current_unit is PlayerUnit:
		energy_label.text = "AP: %d / %d" % [current_unit.current_action_points, current_unit.max_action_points]
	elif current_unit:
		# Non-PlayerUnit (shouldn't happen but handle gracefully)
		energy_label.text = "AP: N/A"


## Called when an ability button is clicked
func _on_ability_clicked(ability: Ability) -> void:
	if OS.is_debug_build():
		print("[AbilityBar] Ability clicked: ", ability.ability_name)

	emit_signal("ability_selected", ability)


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

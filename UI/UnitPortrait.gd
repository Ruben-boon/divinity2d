## Visual representation of a unit in the turn order UI.
## Shows unit name and provides visual feedback for current/upcoming turns.
class_name UnitPortrait
extends PanelContainer

@onready var _name_label: Label = $MarginContainer/VBoxContainer/NameLabel
@onready var _speed_label: Label = $MarginContainer/VBoxContainer/SpeedLabel
@onready var _health_label: Label = $MarginContainer/VBoxContainer/HealthLabel
@onready var _team_indicator: ColorRect = $MarginContainer/VBoxContainer/TeamIndicator

var unit: Unit:
	set(value):
		unit = value
		_update_display()

var is_current: bool = false:
	set(value):
		is_current = value
		_update_style()


func _ready() -> void:
	if unit:
		_update_display()

	# Connect to EventBus to update HP when unit takes damage or heals
	EventBus.unit_damaged.connect(_on_unit_damaged)
	EventBus.unit_healed.connect(_on_unit_healed)
	EventBus.unit_died.connect(_on_unit_died)
	EventBus.action_points_changed.connect(_on_action_points_changed)


## Updates the display with unit information.
func _update_display() -> void:
	if not unit:
		return

	# Wait for nodes to be ready
	if not _name_label:
		await ready

	_name_label.text = unit.unit_name
	_speed_label.text = "SPD: " + str(unit.speed)
	_health_label.text = "HP: " + str(unit.current_health) + "/" + str(unit.max_health)

	# Set team color
	if unit.team == Unit.Team.PLAYER:
		_team_indicator.color = Color(0.2, 0.6, 1.0)  # Blue for player
	elif unit.team == Unit.Team.ENEMY:
		_team_indicator.color = Color(1.0, 0.3, 0.3)  # Red for enemy

	_update_style()


## Updates visual style based on current/future turn status.
func _update_style() -> void:
	if not is_node_ready():
		return

	if is_current:
		# Highlight current unit
		modulate = Color(1.2, 1.2, 1.0)  # Bright yellow tint
		var style = StyleBoxFlat.new()
		style.bg_color = Color(0.2, 0.2, 0.2, 0.8)
		style.border_width_left = 3
		style.border_width_right = 3
		style.border_width_top = 3
		style.border_width_bottom = 3
		style.border_color = Color.YELLOW
		add_theme_stylebox_override("panel", style)
	else:
		# Normal display
		modulate = Color(1.0, 1.0, 1.0)
		remove_theme_stylebox_override("panel")


## Called when any unit takes damage - update if it's this unit.
func _on_unit_damaged(damaged_unit: Unit, damage: int, attacker, damage_type: String) -> void:
	if damaged_unit == unit:
		_update_health_display()


## Called when any unit heals - update if it's this unit.
func _on_unit_healed(healed_unit: Unit, amount: int, source) -> void:
	if healed_unit == unit:
		_update_health_display()


## Called when any unit dies - update if it's this unit.
func _on_unit_died(dead_unit: Unit, _killer) -> void:
	if dead_unit == unit:
		_update_health_display()
		# Visual indication of death - gray out and add "DEAD" text
		modulate = Color(0.5, 0.5, 0.5, 0.7)  # Grey out and semi-transparent
		if _name_label:
			_name_label.text = unit.unit_name + " (DEAD)"


## Updates only the health label (faster than full update).
func _update_health_display() -> void:
	if not unit or not _health_label:
		return
	_health_label.text = "HP: " + str(unit.current_health) + "/" + str(unit.max_health)


## Called when any unit's action points change.
func _on_action_points_changed(changed_unit: Unit, current_ap: int, max_ap: int) -> void:
	if changed_unit == unit:
		# Could add AP display to portrait if needed
		pass

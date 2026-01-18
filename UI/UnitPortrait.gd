## Visual representation of a unit in the turn order UI.
## Shows unit portrait, health bar, name, and status effects.
class_name UnitPortrait
extends Control

@onready var _portrait_texture: TextureRect = $MarginContainer/VBoxContainer/PortraitTexture
@onready var _info_container: Control = $MarginContainer/VBoxContainer/InfoContainer
@onready var _info_background: TextureRect = $MarginContainer/VBoxContainer/InfoContainer/InfoBackground
@onready var _health_bar: ProgressBar = $MarginContainer/VBoxContainer/InfoContainer/MarginContainer/VBoxContainer/HealthBar
@onready var _name_label: Label = $MarginContainer/VBoxContainer/InfoContainer/MarginContainer/VBoxContainer/NameHealthContainer/NameLabel
@onready var _health_label: Label = $MarginContainer/VBoxContainer/InfoContainer/MarginContainer/VBoxContainer/NameHealthContainer/HealthLabel
@onready var _status_effects_container: HBoxContainer = $MarginContainer/VBoxContainer/InfoContainer/MarginContainer/VBoxContainer/StatusEffectsContainer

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

	# Set portrait image
	if unit.portrait:
		_portrait_texture.texture = unit.portrait
		_portrait_texture.visible = true
	else:
		_portrait_texture.visible = false

	# Set unit-specific background for info container
	if unit.info_background:
		_info_background.texture = unit.info_background
		_info_background.visible = true
	else:
		_info_background.visible = false

	# Set name and health
	_name_label.text = unit.unit_name
	_update_health_display()

	_update_style()


## Updates visual style based on current/future turn status.
func _update_style() -> void:
	if not is_node_ready():
		return

	# Animate position offset
	var tween = create_tween()
	tween.set_ease(Tween.EASE_OUT)
	tween.set_trans(Tween.TRANS_CUBIC)

	if is_current:
		# Highlight current unit - just use subtle tint
		modulate = Color(1.1, 1.1, 1.1)  # Slightly brighter
		# Slide to the right
		tween.tween_property(self, "position:x", 40.0, 0.3)
	else:
		# Normal display
		modulate = Color(1.0, 1.0, 1.0)
		# Slide back to original position
		tween.tween_property(self, "position:x", 0.0, 0.3)


## Called when any unit takes damage - update if it's this unit.
func _on_unit_damaged(damaged_unit: Unit, _damage: int, _attacker, _damage_type: String) -> void:
	if damaged_unit == unit:
		_update_health_display()


## Called when any unit heals - update if it's this unit.
func _on_unit_healed(healed_unit: Unit, _amount: int, _source) -> void:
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


## Updates only the health display (health bar and label).
func _update_health_display() -> void:
	if not unit or not _health_label or not _health_bar:
		return

	# Update health label
	_health_label.text = str(unit.current_health) + "/" + str(unit.max_health)

	# Update health bar
	_health_bar.max_value = unit.max_health
	_health_bar.value = unit.current_health

	# Color the health bar based on health percentage
	var health_percent = float(unit.current_health) / float(unit.max_health)
	if health_percent > 0.6:
		_health_bar.modulate = Color(0.2, 1.0, 0.2)  # Green
	elif health_percent > 0.3:
		_health_bar.modulate = Color(1.0, 0.8, 0.2)  # Yellow
	else:
		_health_bar.modulate = Color(1.0, 0.2, 0.2)  # Red


## Called when any unit's action points change.
func _on_action_points_changed(changed_unit: Unit, _current_ap: int, _max_ap: int) -> void:
	if changed_unit == unit:
		# Could add AP display to portrait if needed
		pass


## Adds a status effect icon to the display.
func add_status_effect_icon(icon: Texture) -> void:
	if not _status_effects_container:
		return

	var icon_rect = TextureRect.new()
	icon_rect.texture = icon
	icon_rect.custom_minimum_size = Vector2(16, 16)
	icon_rect.expand_mode = TextureRect.EXPAND_FIT_WIDTH_PROPORTIONAL
	icon_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_status_effects_container.add_child(icon_rect)


## Clears all status effect icons.
func clear_status_effect_icons() -> void:
	if not _status_effects_container:
		return

	for child in _status_effects_container.get_children():
		child.queue_free()

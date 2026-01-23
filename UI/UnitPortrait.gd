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

	# Connect to status effect events
	EventBus.status_effect_applied.connect(_on_status_effect_changed)
	EventBus.status_effect_expired.connect(_on_status_effect_changed)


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

	# Update status effect icons
	_update_status_effects()

	_update_style()


## Updates visual style based on current/future turn status.
func _update_style() -> void:
	if not is_node_ready():
		return

	# Animate position offset and scale
	var tween = create_tween()
	tween.set_ease(Tween.EASE_OUT)
	tween.set_trans(Tween.TRANS_CUBIC)
	tween.set_parallel(true)

	if is_current:
		# Highlight current unit - just use subtle tint
		modulate = Color(1.1, 1.1, 1.1)  # Slightly brighter
		# Slide to the right
		tween.tween_property(self, "position:x", 20.0, 0.3)
		# Scale to full size
		tween.tween_property(self, "scale", Vector2(1.0, 1.0), 0.3)
		# Bring to front
		z_index = 10
	else:
		# Normal display
		modulate = Color(1.0, 1.0, 1.0)
		# Slide back to original position
		tween.tween_property(self, "position:x", 0.0, 0.3)
		# Scale down
		tween.tween_property(self, "scale", Vector2(0.8, 0.8), 0.3)
		# Send to back
		z_index = 0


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


## Adds a status effect icon to the display with optional duration overlay.
func add_status_effect_icon(icon: Texture, duration: int = -1, tooltip: String = "") -> void:
	if not _status_effects_container:
		return

	# Create container for icon + duration label
	var icon_container = Control.new()
	icon_container.custom_minimum_size = Vector2(16, 16)
	icon_container.tooltip_text = tooltip

	var icon_rect = TextureRect.new()
	icon_rect.texture = icon
	icon_rect.custom_minimum_size = Vector2(16, 16)
	icon_rect.expand_mode = TextureRect.EXPAND_FIT_WIDTH_PROPORTIONAL
	icon_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	icon_container.add_child(icon_rect)

	# Add duration label if duration > 0
	if duration > 0:
		var duration_label = Label.new()
		duration_label.text = str(duration)
		duration_label.set_anchors_preset(Control.PRESET_TOP_LEFT)
		duration_label.add_theme_font_size_override("font_size", 14)
		duration_label.add_theme_color_override("font_color", Color.WHITE)
		duration_label.add_theme_color_override("font_outline_color", Color.BLACK)
		duration_label.add_theme_constant_override("outline_size", 3)
		icon_container.add_child(duration_label)

	_status_effects_container.add_child(icon_container)


## Clears all status effect icons.
func clear_status_effect_icons() -> void:
	if not _status_effects_container:
		return

	for child in _status_effects_container.get_children():
		child.queue_free()


## Updates status effect icons based on unit's current status effects.
func _update_status_effects() -> void:
	if not unit or not _status_effects_container:
		return

	# Clear existing icons
	clear_status_effect_icons()

	# Add icon for each status effect
	for effect in unit.status_effects:
		if effect.icon:
			add_status_effect_icon(effect.icon, effect.duration, effect.get_tooltip())
		else:
			# Use a default icon if status effect doesn't have one
			_add_default_status_icon(effect)


## Called when any unit's status effects change.
func _on_status_effect_changed(affected_unit: Unit, _effect_name: String = "", _duration: int = 0) -> void:
	if affected_unit == unit:
		_update_status_effects()


## Adds a default colored icon for status effects without custom icons.
func _add_default_status_icon(effect: StatusEffect) -> void:
	if not _status_effects_container:
		return

	# Create container for colored square + duration
	var icon_container = Control.new()
	icon_container.custom_minimum_size = Vector2(16, 16)
	icon_container.tooltip_text = effect.get_tooltip()

	# Create a simple colored square as placeholder
	var color_rect = ColorRect.new()
	color_rect.custom_minimum_size = Vector2(16, 16)
	color_rect.set_anchors_preset(Control.PRESET_FULL_RECT)

	# Color based on buff/debuff
	if effect.is_buff:
		color_rect.color = Color(0.2, 0.8, 0.2, 0.8)  # Green for buffs
	else:
		color_rect.color = Color(0.8, 0.2, 0.2, 0.8)  # Red for debuffs

	icon_container.add_child(color_rect)

	# Add duration label if duration > 0
	if effect.duration > 0:
		var duration_label = Label.new()
		duration_label.text = str(effect.duration)
		duration_label.set_anchors_preset(Control.PRESET_TOP_LEFT)
		duration_label.add_theme_font_size_override("font_size", 14)
		duration_label.add_theme_color_override("font_color", Color.WHITE)
		duration_label.add_theme_color_override("font_outline_color", Color.BLACK)
		duration_label.add_theme_constant_override("outline_size", 3)
		icon_container.add_child(duration_label)

	_status_effects_container.add_child(icon_container)

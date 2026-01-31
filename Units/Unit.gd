## Base class for all units on the game board.
## The board manages its position inside the game grid.
## The unit itself holds stats and a visual representation that moves smoothly in the game world.
@tool
class_name Unit
extends Path2D

## Unit teams/factions
enum Team {
	PLAYER,
	ENEMY
}

## Emitted when the unit reached the end of a path along which it was walking.
signal walk_finished

## Shared resource of type Grid, used to calculate map coordinates.
@export var grid: Resource
## The team this unit belongs to.
@export var team: Team = Team.PLAYER
## Unit name for display and debugging.
@export var unit_name: String = "Unit"
## Speed stat determines turn order (higher = acts first). Range: 1-10
@export_range(1, 10) var speed: int = 5
## Maximum health points.
@export var max_health: int = 10
## Current health points.
var current_health: int = 10

## Combat stats
@export_group("Combat Stats")
## Physical attack power (used by abilities and AI actions).
@export var attack: int = 1
## Magical attack power (used by magical abilities).
@export var magic_attack: int = 1
## Critical hit chance (0-100 percentage).
@export_range(0, 100) var crit_chance: int = 10
## Temporary defense points that absorb damage before HP.
var current_defense: int = 0

@export_group("Movement")
## Distance to which the unit can walk in cells.
@export var move_range := 6
## The unit's move speed when it's moving along a path (pixels/second).
@export var move_speed := 600.0
## Portrait texture for UI display.
@export var portrait: Texture
## Info background texture for turn order UI display.
@export var info_background: Texture
## SpriteFrames resource containing all animations (idle, walk, attack, etc.)
@export var sprite_frames: SpriteFrames:
	set(value):
		sprite_frames = value
		if value and _sprite:
			_sprite.sprite_frames = value
		elif value and not _sprite:
			await ready
			_sprite.sprite_frames = value

## Coordinates of the current cell the cursor moved to.
var cell := Vector2.ZERO:
	set(value):
		# When changing the cell's value, we don't want to allow coordinates outside
		#	the grid, so we clamp them
		cell = grid.grid_clamp(value)
## Toggles the "selected" animation on the unit.
var is_selected := false:
	set(value):
		is_selected = value
		if is_selected:
			_anim_player.play("selected")
		else:
			_anim_player.play("idle")

var _is_walking := false:
	set(value):
		_is_walking = value
		set_process(_is_walking)

## Active status effects on this unit.
var status_effects: Array[StatusEffect] = []

@onready var _sprite: AnimatedSprite2D = $PathFollow2D/Sprite
@onready var _anim_player: AnimationPlayer = $AnimationPlayer
@onready var _path_follow: PathFollow2D = $PathFollow2D

## Preload damage number scene
const DamageNumberScene = preload("res://UI/DamageNumber.tscn")

## Health bar above the unit
var health_bar: UnitHealthBar = null

## Status effect display below the health bar
var status_effect_display: StatusEffectDisplay = null


func _ready() -> void:
	set_process(false)
	_path_follow.rotates = false

	# Initialize health to max
	current_health = max_health

	cell = grid.calculate_grid_coordinates(position)
	position = grid.calculate_map_position(cell)

	# We create the curve resource here because creating it in the editor prevents us from
	# moving the unit.
	if not Engine.is_editor_hint():
		curve = Curve2D.new()

		# Create health bar above unit
		health_bar = UnitHealthBar.new()
		health_bar.set_unit(self)
		health_bar.always_visible = true  # Always show health bar
		_path_follow.add_child(health_bar)

		# Create status effect display below health bar
		status_effect_display = StatusEffectDisplay.new()
		status_effect_display.set_unit(self)
		_path_follow.add_child(status_effect_display)

		# Start with idle animation (deferred to ensure sprite_frames are set)
		call_deferred("play_idle")


func _process(delta: float) -> void:
	_path_follow.progress += move_speed * delta

	if _path_follow.progress_ratio >= 1.0:
		_is_walking = false
		# Setting this value to 0.0 causes a Zero Length Interval error
		_path_follow.progress = 0.00001
		position = grid.calculate_map_position(cell)
		curve.clear_points()
		play_idle()
		emit_signal("walk_finished")


## Starts walking along the `path`.
## `path` is an array of grid coordinates that the function converts to map coordinates.
func walk_along(path: PackedVector2Array) -> void:
	if path.is_empty():
		return

	# If path only has current cell, finish immediately
	if path.size() == 1 and path[0] == cell:
		emit_signal("walk_finished")
		return

	# Face the direction of movement
	# If path starts with current cell, use path[1], otherwise use path[0]
	var target_cell_index = 0
	if path.size() > 1 and path[0] == cell:
		target_cell_index = 1

	if path.size() > target_cell_index:
		face_towards(path[target_cell_index])

	curve.add_point(Vector2.ZERO)
	for point in path:
		var map_pos = grid.calculate_map_position(point) - position
		# Skip if this would create a zero-length segment
		if map_pos.length_squared() > 0.01:
			curve.add_point(map_pos)

	# Check if we actually have a valid path after filtering
	if curve.get_point_count() < 2:
		curve.clear_points()
		emit_signal("walk_finished")
		return

	cell = path[-1]
	_is_walking = true
	play_walk()


## Plays the idle animation.
func play_idle() -> void:
	if _sprite and _sprite.sprite_frames and _sprite.sprite_frames.has_animation("idle"):
		_sprite.play("idle")


## Plays the walk/run animation.
func play_walk() -> void:
	if _sprite and _sprite.sprite_frames and _sprite.sprite_frames.has_animation("walk"):
		_sprite.play("walk")


## Plays the attack animation.
## If target_cell is provided, unit will face that direction.
func play_attack(target_cell: Vector2 = Vector2.INF) -> void:
	# Face the target if provided
	if target_cell != Vector2.INF:
		face_towards(target_cell)

	if _sprite and _sprite.sprite_frames and _sprite.sprite_frames.has_animation("attack"):
		_sprite.play("attack")
		# Wait for animation to finish, then return to idle
		await _sprite.animation_finished
		play_idle()


## Plays a flash animation for self-buff abilities.
## Flashes the sprite with a color to indicate buff activation.
func play_buff_flash(flash_color: Color = Color(0.2, 0.8, 0.2, 0.8)) -> void:
	if not _sprite:
		return

	var original_modulate = _sprite.modulate
	var flash_duration = 0.15  # Duration of each flash
	var num_flashes = 3

	for i in range(num_flashes):
		# Flash to buff color
		_sprite.modulate = flash_color
		await get_tree().create_timer(flash_duration).timeout

		# Flash back to original
		_sprite.modulate = original_modulate
		await get_tree().create_timer(flash_duration).timeout

	# Ensure we end on original color
	_sprite.modulate = original_modulate


## Faces the unit towards a target cell.
## Flips sprite horizontally if target is to the left.
func face_towards(target_cell: Vector2) -> void:
	if not _sprite:
		return

	# Calculate direction
	var direction = target_cell.x - cell.x

	# Flip sprite if target is to the left
	if direction < 0:
		_sprite.flip_h = true
		print("[Unit] ", unit_name, " facing LEFT (flip_h = true)")
	elif direction > 0:
		_sprite.flip_h = false
		print("[Unit] ", unit_name, " facing RIGHT (flip_h = false)")
	# If direction == 0 (same column), keep current facing


## Returns the initiative value for turn order calculation.
## Includes status effect modifiers.
func get_initiative_value() -> int:
	return get_effective_speed()


## Returns speed including status effect modifiers.
func get_effective_speed() -> int:
	var total_speed = speed
	for effect in status_effects:
		total_speed += effect.speed_modifier
	return max(1, total_speed)  # Minimum speed of 1


## Returns movement range including status effect modifiers.
func get_effective_move_range() -> int:
	var total_range = move_range
	for effect in status_effects:
		total_range += effect.movement_modifier
		if effect.prevents_movement:
			return 0
	return max(0, total_range)


## Returns attack including status effect modifiers.
func get_effective_attack() -> int:
	var total_attack = attack

	if OS.is_debug_build() and not status_effects.is_empty():
		print("[Unit] ", unit_name, " calculating effective attack:")
		print("  Base attack: ", attack)

	for effect in status_effects:
		if effect.attack_modifier != 0:
			total_attack += effect.attack_modifier
			if OS.is_debug_build():
				print("  + ", effect.effect_name, ": ", effect.attack_modifier, " (total: ", total_attack, ")")

	if OS.is_debug_build() and not status_effects.is_empty():
		print("  → Final effective attack: ", total_attack)

	return max(0, total_attack)


## Returns magic attack including status effect modifiers.
func get_effective_magic_attack() -> int:
	var total_magic_attack = magic_attack

	if OS.is_debug_build() and not status_effects.is_empty():
		print("[Unit] ", unit_name, " calculating effective magic attack:")
		print("  Base magic attack: ", magic_attack)

	for effect in status_effects:
		if effect.has("magic_attack_modifier") and effect.magic_attack_modifier != 0:
			total_magic_attack += effect.magic_attack_modifier
			if OS.is_debug_build():
				print("  + ", effect.effect_name, ": ", effect.magic_attack_modifier, " (total: ", total_magic_attack, ")")

	if OS.is_debug_build() and not status_effects.is_empty():
		print("  → Final effective magic attack: ", total_magic_attack)

	return max(0, total_magic_attack)


## Applies damage to the unit.
func take_damage(amount: int, attacker: Unit = null, is_critical: bool = false, is_collision: bool = false) -> void:
	# Apply damage reduction from DefensiveStanceEffect status effects
	var final_damage = amount
	for effect in status_effects:
		if effect is DefensiveStanceEffect:
			var reduction = effect.calculate_damage_reduction(final_damage)
			final_damage -= reduction
			if OS.is_debug_build():
				print("[Unit] ", unit_name, "'s Defensive Stance blocked ", reduction, " damage (", amount, " → ", final_damage, ")")

	# Ensure damage is at least 0
	final_damage = max(0, final_damage)

	# Consume defense before HP
	var blocked_damage = 0
	if current_defense > 0:
		blocked_damage = min(current_defense, final_damage)
		current_defense -= blocked_damage
		final_damage -= blocked_damage

		if OS.is_debug_build():
			print("[Unit] ", unit_name, "'s defense absorbed ", blocked_damage, " damage (defense: ", current_defense + blocked_damage, " → ", current_defense, ", remaining damage: ", final_damage, ")")

	current_health = max(0, current_health - final_damage)

	# Spawn damage number with blocked amount
	_spawn_damage_number(final_damage, is_critical, false, is_collision, blocked_damage)

	# Shake and flash white effect
	_shake_sprite()
	_flash_white()

	# Emit event to EventBus
	EventBus.emit_signal("unit_damaged", self, final_damage, attacker, "physical")

	if current_health == 0:
		die(attacker)


## Heals the unit.
func heal(amount: int, source: Unit = null) -> int:
	var actual_heal = min(max_health - current_health, amount)
	current_health = min(max_health, current_health + amount)

	# Spawn heal number
	if actual_heal > 0:
		_spawn_damage_number(actual_heal, false, true)

	# Emit event to EventBus
	if actual_heal > 0:
		EventBus.emit_signal("unit_healed", self, actual_heal, source)

	return actual_heal


## Returns whether unit is alive.
func is_alive() -> bool:
	return current_health > 0


## Called when unit reaches 0 health.
func die(killer: Unit = null) -> void:
	print("[Unit] ", unit_name, " has died!")

	# Emit event to EventBus
	EventBus.emit_signal("unit_died", self, killer)

	# Play death poof animation
	_play_death_poof()


## Adds a status effect to this unit.
func add_status_effect(effect: StatusEffect) -> void:
	# The effect should already be duplicated by the caller (e.g., ApplyStatusEffect)
	# Don't duplicate again or we'll lose custom properties like TauntedEffect.taunter
	status_effects.append(effect)
	effect.on_applied(self)

	if OS.is_debug_build():
		print("[Unit] ", unit_name, " gained status effect: ", effect.effect_name)
		print("  Duration: ", effect.duration)
		print("  Attack modifier: ", effect.attack_modifier)
		print("  Total status effects: ", status_effects.size())

	# Update status effect display
	if status_effect_display:
		status_effect_display.update_display()


## Removes a status effect by name.
func remove_status_effect(effect_name: String) -> bool:
	for i in range(status_effects.size()):
		if status_effects[i].effect_name == effect_name:
			status_effects.remove_at(i)

			# Special handling for Stealth removal - restore opacity
			if effect_name == "Stealth":
				if has_node("PathFollow2D/Sprite"):
					var sprite = get_node("PathFollow2D/Sprite")
					sprite.modulate.a = 1.0
					if OS.is_debug_build():
						print("[Unit] Restored ", unit_name, " opacity (stealth removed)")

			# Update status effect display
			if status_effect_display:
				status_effect_display.update_display()

			return true
	return false


## Checks if unit has a specific status effect.
func has_status_effect(effect_name: String) -> bool:
	for effect in status_effects:
		if effect.effect_name == effect_name:
			return true
	return false


## Returns whether unit can act (not stunned/frozen).
func can_act() -> bool:
	for effect in status_effects:
		if effect.prevents_action:
			return false
	return true


## Returns whether unit is stealthed (hidden from enemy AI targeting).
func is_stealthed() -> bool:
	return has_status_effect("Stealth")


## Processes status effects at turn start.
func process_status_effects_start_turn() -> void:
	print("[Unit] %s processing %d status effects at turn start" % [unit_name, status_effects.size()])
	for effect in status_effects:
		effect.on_turn_start(self)


## Processes status effects at turn end.
func process_status_effects_end_turn() -> void:
	print("[Unit] %s processing %d status effects at turn end" % [unit_name, status_effects.size()])

	# Process effects
	for effect in status_effects:
		effect.on_turn_end(self)

	# Remove expired effects
	var expired_effects = status_effects.filter(func(e): return e.is_expired())

	# Check if Stealth is expiring (for opacity restoration)
	var stealth_expired = false
	for effect in expired_effects:
		if effect.effect_name == "Stealth":
			stealth_expired = true
			break

	# Filter out expired effects
	status_effects = status_effects.filter(func(e): return not e.is_expired())

	# Restore opacity if stealth expired
	if stealth_expired:
		if has_node("PathFollow2D/Sprite"):
			var sprite = get_node("PathFollow2D/Sprite")
			sprite.modulate.a = 1.0
			if OS.is_debug_build():
				print("[Unit] Restored ", unit_name, " opacity (stealth expired)")

	if expired_effects.size() > 0:
		print("[Unit] %s removed %d expired status effects" % [unit_name, expired_effects.size()])
	print("[Unit] %s has %d active status effects remaining" % [unit_name, status_effects.size()])

	# Update status effect display
	if status_effect_display:
		status_effect_display.update_display()


## Spawns a floating protect number at the unit's center (for defense gained).
func spawn_protect_number(protect_amount: int) -> void:
	_spawn_number(protect_amount, false, false, false, 0, true)


## Spawns a floating damage number at the unit's center.
func _spawn_damage_number(damage: int, is_critical: bool, is_heal: bool, is_collision: bool = false, blocked_damage: int = 0) -> void:
	_spawn_number(damage, is_critical, is_heal, is_collision, blocked_damage, false)


## Internal helper to spawn any floating number.
func _spawn_number(amount: int, is_critical: bool, is_heal: bool, is_collision: bool = false, blocked_damage: int = 0, is_protect: bool = false) -> void:
	# Get world position centered on the tile
	var world_pos: Vector2 = grid.calculate_map_position(cell)

	# Add random offset
	world_pos.x += randf_range(-20, 20)

	# Create damage number
	var damage_number = DamageNumberScene.instantiate()

	# Get or create canvas layer
	var canvas_layer = get_tree().root.get_node_or_null("DamageNumberLayer")
	if not canvas_layer:
		canvas_layer = CanvasLayer.new()
		canvas_layer.name = "DamageNumberLayer"
		canvas_layer.layer = 100
		get_tree().root.add_child(canvas_layer)

	# Add to canvas layer
	canvas_layer.add_child(damage_number)

	# Setup with world position - the label will track it
	damage_number.setup(amount, is_critical, is_heal, get_viewport(), world_pos, is_collision, blocked_damage, is_protect)

	if is_protect:
		print("[ProtectNumber] Spawned +%d at world pos: %s" % [amount, world_pos])
	else:
		print("[DamageNumber] Spawned at world pos: ", world_pos)


## Shakes the unit sprite when hit.
func _shake_sprite() -> void:
	if not _sprite:
		return

	var tween = create_tween()
	var original_pos = _sprite.position

	# Shake back and forth
	tween.tween_property(_sprite, "position", original_pos + Vector2(5, 0), 0.05)
	tween.tween_property(_sprite, "position", original_pos + Vector2(-5, 0), 0.05)
	tween.tween_property(_sprite, "position", original_pos + Vector2(3, 0), 0.05)
	tween.tween_property(_sprite, "position", original_pos + Vector2(-3, 0), 0.05)
	tween.tween_property(_sprite, "position", original_pos, 0.05)


## Flashes the sprite white when taking damage.
func _flash_white() -> void:
	if not _sprite:
		return

	var tween = create_tween()
	# Flash bright white then return to normal
	tween.tween_property(_sprite, "modulate", Color(3.0, 3.0, 3.0, 1.0), 0.08)
	tween.tween_property(_sprite, "modulate", Color(1.0, 1.0, 1.0, 1.0), 0.12)


## Plays the death poof animation and hides the unit.
func _play_death_poof() -> void:
	# Load the death poof sprite frames
	var death_poof_frames = preload("res://Abilities/Spriteframes/death_poof.tres")

	# Create an AnimatedSprite2D for the death animation
	var death_sprite = AnimatedSprite2D.new()
	death_sprite.sprite_frames = death_poof_frames

	# Double the size of the poof animation
	death_sprite.scale = Vector2(2.0, 2.0)

	# Position it at the unit's current sprite position
	if _sprite:
		death_sprite.global_position = _sprite.global_position
	else:
		death_sprite.global_position = global_position

	# Add it to the scene tree (add to root so it's not a child of this dying unit)
	get_tree().root.add_child(death_sprite)

	# Play the death animation
	death_sprite.play("death")

	# Hide the unit immediately
	hide()

	# Wait for animation to finish
	await death_sprite.animation_finished

	# Clean up the death sprite
	death_sprite.queue_free()

## Represents a unit on the game board.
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

## Attack types for intent system
enum AttackType {
	MELEE,              # Adjacent tile attacks (range 1)
	RANGED_DIRECT,      # Line of sight, ignores blocking units
	RANGED_PROJECTILE   # Physical projectile, blocked by first unit in path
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
@export var max_health: int = 100
## Current health points.
var current_health: int = 100

## Combat stats
@export_group("Combat Stats")
## Physical attack power.
@export var attack: int = 10
## Physical defense.
@export var defense: int = 5
## Hit accuracy (0-100, higher = more likely to hit).
@export_range(0, 100) var accuracy: int = 90
## Evasion (0-100, higher = more likely to dodge).
@export_range(0, 100) var evasion: int = 10
## Critical hit chance (0-100).
@export_range(0, 100) var crit_chance: int = 10
## Critical damage multiplier.
@export var crit_multiplier: float = 1.5
## Attack range in cells (1 = melee, >1 = ranged).
@export var attack_range: int = 1
## Attack type determines intent visualization.
@export var attack_type: AttackType = AttackType.MELEE
## Damage dealt by intent attacks (base damage before defense).
@export var attack_damage: int = 20

@export_group("Movement")
## Distance to which the unit can walk in cells.
@export var move_range := 6
## The unit's move speed when it's moving along a path (pixels/second).
@export var move_speed := 600.0
## Portrait texture for UI display.
@export var portrait: Texture
## Texture representing the unit.
@export var skin: Texture:
	set(value):
		skin = value
		if not _sprite:
			# This will resume execution after this node's _ready()
			await ready
		_sprite.texture = value
## Offset to apply to the `skin` sprite in pixels.
@export var skin_offset := Vector2.ZERO:
	set(value):
		skin_offset = value
		if not _sprite:
			await ready
		_sprite.position = value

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

@onready var _sprite: Sprite2D = $PathFollow2D/Sprite
@onready var _anim_player: AnimationPlayer = $AnimationPlayer
@onready var _path_follow: PathFollow2D = $PathFollow2D

## Preload damage number scene
const DamageNumberScene = preload("res://UI/DamageNumber.tscn")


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


func _process(delta: float) -> void:
	_path_follow.progress += move_speed * delta

	if _path_follow.progress_ratio >= 1.0:
		_is_walking = false
		# Setting this value to 0.0 causes a Zero Length Interval error
		_path_follow.progress = 0.00001
		position = grid.calculate_map_position(cell)
		curve.clear_points()
		emit_signal("walk_finished")


## Starts walking along the `path`.
## `path` is an array of grid coordinates that the function converts to map coordinates.
func walk_along(path: PackedVector2Array) -> void:
	if path.is_empty():
		return

	curve.add_point(Vector2.ZERO)
	for point in path:
		curve.add_point(grid.calculate_map_position(point) - position)
	cell = path[-1]
	_is_walking = true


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
	for effect in status_effects:
		total_attack += effect.attack_modifier
	return max(0, total_attack)


## Returns defense including status effect modifiers.
func get_effective_defense() -> int:
	var total_defense = defense
	for effect in status_effects:
		total_defense += effect.defense_modifier
	return max(0, total_defense)


## Applies damage to the unit.
func take_damage(amount: int, attacker: Unit = null, is_critical: bool = false) -> void:
	current_health = max(0, current_health - amount)

	# Spawn damage number
	_spawn_damage_number(amount, is_critical, false)

	# Shake effect
	_shake_sprite()

	# Emit event to EventBus
	EventBus.emit_signal("unit_damaged", self, amount, attacker, "physical")

	if current_health == 0:
		die(attacker)


## Heals the unit.
func heal(amount: int, source: Unit = null) -> void:
	var actual_heal = min(max_health - current_health, amount)
	current_health = min(max_health, current_health + amount)

	# Spawn heal number
	if actual_heal > 0:
		_spawn_damage_number(actual_heal, false, true)

	# Emit event to EventBus
	if actual_heal > 0:
		EventBus.emit_signal("unit_healed", self, actual_heal, source)


## Returns whether unit is alive.
func is_alive() -> bool:
	return current_health > 0


## Called when unit reaches 0 health.
func die(killer: Unit = null) -> void:
	print("[Unit] ", unit_name, " has died!")

	# Emit event to EventBus
	EventBus.emit_signal("unit_died", self, killer)

	# Future: Play death animation, remove from game, etc.


## Adds a status effect to this unit.
func add_status_effect(effect: StatusEffect) -> void:
	# Duplicate the effect so each unit has its own instance
	var effect_instance = effect.duplicate()
	status_effects.append(effect_instance)
	effect_instance.on_applied(self)


## Removes a status effect by name.
func remove_status_effect(effect_name: String) -> bool:
	for i in range(status_effects.size()):
		if status_effects[i].effect_name == effect_name:
			status_effects.remove_at(i)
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


## Processes status effects at turn start.
func process_status_effects_start_turn() -> void:
	for effect in status_effects:
		effect.on_turn_start(self)


## Processes status effects at turn end.
func process_status_effects_end_turn() -> void:
	# Process effects
	for effect in status_effects:
		effect.on_turn_end(self)

	# Remove expired effects
	status_effects = status_effects.filter(func(e): return not e.is_expired())


## Spawns a floating damage number at the unit's center.
func _spawn_damage_number(damage: int, is_critical: bool, is_heal: bool) -> void:
	# Get world position
	var world_pos: Vector2
	if _sprite:
		world_pos = _sprite.global_position
	else:
		world_pos = global_position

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
	damage_number.setup(damage, is_critical, is_heal, get_viewport(), world_pos)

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

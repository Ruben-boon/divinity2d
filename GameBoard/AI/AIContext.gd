## Context object containing state for AI decision making.
## Includes game state, cached queries, and unit memory.
class_name AIContext
extends RefCounted

## Current immutable game state.
var game_state: GameState

## Cached queries (performance optimization).
var walkable_cells: Array = []
var attackable_targets: Array = []
var visible_enemies: Array = []
var nearby_allies: Array = []

## Unit memory (persistent between turns).
var memory: Dictionary = {}
# Examples:
# - "last_damaged_by": Unit reference
# - "target_priority": Unit reference
# - "retreat_threshold": float (0.0-1.0)
# - "turns_since_combat": int
# - "preferred_position": Vector2

## Combat system reference (for damage predictions).
var combat_system = null  # CombatSystem type when available


## Constructor.
func _init(p_game_state: GameState, p_combat_system = null):
	game_state = p_game_state
	combat_system = p_combat_system


## Caches walkable cells for a unit.
func cache_walkable_cells(cells: Array) -> void:
	walkable_cells = cells


## Caches attackable targets for a unit.
func cache_attackable_targets(targets: Array) -> void:
	attackable_targets = targets


## Gets or creates memory value.
func get_memory(key: String, default_value = null):
	return memory.get(key, default_value)


## Sets memory value.
func set_memory(key: String, value) -> void:
	memory[key] = value


## Clears all memory.
func clear_memory() -> void:
	memory.clear()

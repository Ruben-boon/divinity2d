## Context object for AI decision-making.
## Contains all data needed for evaluation and scoring.
class_name AIContext
extends RefCounted

## Core data
var actor: EnemyUnit
var game_state: GameState
var combat_system
var game_board
var intent_manager

## Cached data (precomputed for performance)
var walkable_cells: Array[Vector2] = []
var attackable_targets: Array[Unit] = []
var visible_enemies: Array[Unit] = []

## Memory (persistent across turns)
var memory: Dictionary = {}


func cache_walkable_cells(cells: Array) -> void:
	walkable_cells.clear()
	for cell in cells:
		if cell is Vector2:
			walkable_cells.append(cell)


func cache_attackable_targets(targets: Array) -> void:
	attackable_targets.clear()
	for target in targets:
		if target is Unit:
			attackable_targets.append(target)

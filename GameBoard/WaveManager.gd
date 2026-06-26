## Schedules timed enemy spawns (waves) at authored cells.
## One round before a spawn, the cell is telegraphed: a marker appears and the cell is
## reserved as a temporary wall (unwalkable + un-pushable) so it's guaranteed empty when
## the enemy spawns. Spawned enemies are inserted into the turn order and spatial index.
##
## Driven by GameBoard at the start of each round via on_round_started().
class_name WaveManager
extends Node

## The full spawn schedule for this level, authored in the inspector.
@export var waves: Array[WaveEntry] = []

## Cells currently telegraphed/reserved: Vector2 -> WaveEntry.
var _reserved_cells: Dictionary = {}

## Wave entries that have already spawned (so we don't spawn them twice).
var _spawned: Array[WaveEntry] = []


## Returns true if any wave has not yet spawned (telegraphed or still in the future).
func has_pending_waves() -> bool:
	for entry in waves:
		if entry not in _spawned:
			return true
	return false


## Returns true if a cell is currently reserved (temporary wall around an imminent spawn).
func is_cell_reserved(cell: Vector2) -> bool:
	return _reserved_cells.has(cell)


## Returns the list of currently reserved cells (for pathfinding obstacles + marker drawing).
func get_reserved_cells() -> Array:
	return _reserved_cells.keys()


## Called at the start of each round. Spawns this round's enemies, then telegraphs next round's.
func on_round_started(round_number: int, game_board) -> void:
	# 1. SPAWN: any wave scheduled for this round (its cell was reserved last round).
	for entry in waves:
		if entry in _spawned:
			continue
		if entry.spawn_round == round_number:
			_spawn_entry(entry, game_board)

	# 2. TELEGRAPH: any wave scheduled for next round becomes a reserved/marked cell.
	for entry in waves:
		if entry in _spawned:
			continue
		if entry.spawn_round == round_number + 1:
			_reserve_entry(entry)


## Instantiates the enemy, places it, registers it, and inserts it into the turn order.
func _spawn_entry(entry: WaveEntry, game_board) -> void:
	# Lift the reservation for this cell (it's about to become a real occupant).
	_reserved_cells.erase(entry.spawn_cell)

	if not entry.enemy_scene:
		push_error("[WaveManager] Wave entry for round %d has no enemy_scene!" % entry.spawn_round)
		_spawned.append(entry)
		return

	var enemy = entry.enemy_scene.instantiate()
	if not enemy is Unit:
		push_error("[WaveManager] Spawned scene is not a Unit!")
		enemy.queue_free()
		_spawned.append(entry)
		return

	# Position the unit on its cell. Unit._ready derives `cell` from `position`,
	# so set position before adding to the tree, then pin cell explicitly.
	enemy.position = game_board.grid.calculate_map_position(entry.spawn_cell)
	game_board.add_child(enemy)
	enemy.cell = entry.spawn_cell

	# Register in the spatial index and the turn order.
	game_board._units[entry.spawn_cell] = enemy
	game_board.turn_manager.insert_unit(enemy)

	_spawned.append(entry)

	EventBus.enemy_spawned.emit(enemy, entry.spawn_cell)


## Reserves a cell for an imminent spawn (temporary wall + marker).
func _reserve_entry(entry: WaveEntry) -> void:
	_reserved_cells[entry.spawn_cell] = entry
	EventBus.wave_telegraphed.emit(entry.spawn_cell, entry.spawn_round)

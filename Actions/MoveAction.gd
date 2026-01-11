## Movement action - moves unit to target cell.
class_name MoveAction
extends Action


func _init() -> void:
	action_name = "Move"
	description = "Move to a target cell"


## Check if actor can move to target cell.
func can_execute(actor: Unit, target: Variant, game_state: GameState) -> bool:
	if not target is Vector2:
		return false

	var target_cell = target as Vector2

	# Check if cell is within walkable range
	var walkable_cells = get_valid_targets(actor, game_state)
	if target_cell not in walkable_cells:
		return false

	# Check if cell is occupied
	if game_state.is_cell_occupied(target_cell):
		return false

	return true


## Returns all walkable cells for the actor.
func get_valid_targets(actor: Unit, game_state: GameState) -> Array:
	# Get walkable cells from game board
	# Note: This will be improved when we rewrite movement system with Dijkstra
	return []  # Placeholder - will be filled by GameBoard


## Execute movement.
func execute(actor: Unit, target: Variant, game_board: GameBoard) -> void:
	if not target is Vector2:
		push_error("MoveAction: target must be Vector2")
		return

	var target_cell = target as Vector2
	var from_cell = actor.cell

	# Build game state for validation
	var game_state = GameState.new(game_board._get_all_units(), game_board.grid, 0)

	# Validate move
	if not can_execute(actor, target_cell, game_state):
		EventBus.emit_signal("ability_failed", actor, action_name, "Invalid move target")
		return

	# Get walkable cells (temporary - will be refactored)
	var walkable_cells = game_board.get_walkable_cells(actor)

	# Execute the move
	await game_board._execute_move(actor, target_cell, walkable_cells)

	# Emit events
	EventBus.emit_signal("unit_moved", actor, from_cell, target_cell)
	EventBus.emit_signal("tile_exited", actor, from_cell)
	EventBus.emit_signal("tile_entered", actor, target_cell)


## Preview shows distance to target.
func get_preview_info(actor: Unit, target: Variant, game_state: GameState) -> Dictionary:
	var info = super.get_preview_info(actor, target, game_state)

	if target is Vector2:
		var distance = game_state.get_distance(actor.cell, target as Vector2)
		info["distance"] = distance
		info["movement_cost"] = distance  # Will be actual cost when Dijkstra is implemented

	return info


## AI priority based on strategic position.
func get_ai_priority(actor: Unit, target: Variant, game_state: GameState) -> float:
	# AI will use this in aggressive behavior to move toward enemies
	# Base priority is low - AttackAction should be preferred
	return 0.3

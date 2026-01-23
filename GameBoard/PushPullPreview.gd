## Displays directional arrows showing where units will be pushed or pulled.
## Uses the same arrows.svg tileset as UnitPath.
class_name PushPullPreview
extends TileMapLayer

@export var grid: Resource

## Atlas coordinates for directional arrows in arrows.svg
## Note: Coordinates are swapped because the tileset has reversed directions
const ARROW_LEFT = Vector2i(3, 2)   # Arrow pointing left (swapped from right)
const ARROW_RIGHT = Vector2i(3, 1)  # Arrow pointing right (swapped from left)
const ARROW_UP = Vector2i(2, 1)     # Arrow pointing up (swapped from down)
const ARROW_DOWN = Vector2i(2, 2)   # Arrow pointing down (swapped from up)

## Atlas coordinates for straight segments
const STRAIGHT_HORIZONTAL = Vector2i(1, 0)  # Horizontal line
const STRAIGHT_VERTICAL = Vector2i(2, 0)    # Vertical line

## Draws directional arrows showing the push/pull path for a single unit.
## path: Array of Vector2 cells from current position to final destination
## direction: Vector2 indicating push/pull direction (e.g., Vector2.RIGHT)
## is_pull: Boolean indicating if this is a pull effect (uses straight segment on last cell)
func draw_push_pull_path(path: Array, direction: Vector2, is_pull: bool = false) -> void:
	if path.is_empty():
		print("[PushPullPreview] ❌ Path is empty, skipping draw")
		return

	print("\n[PushPullPreview] ========== DRAWING PUSH/PULL PATH ==========")
	print("[PushPullPreview] 📏 Path size: ", path.size())
	print("[PushPullPreview] 🧭 Direction: ", direction)
	print("[PushPullPreview] 📍 Path cells: ", path)

	# Determine which arrow tile to use based on direction
	var arrow_tile = _get_arrow_tile_for_direction(direction)
	print("[PushPullPreview] 🎯 Arrow tile: ", arrow_tile)

	# For pull effects, use straight segment on first cell (closest to target)
	if is_pull and path.size() > 1:
		var straight_tile = _get_straight_tile_for_direction(direction)
		print("[PushPullPreview] ➡️ Straight tile: ", straight_tile)

		# Draw arrows: first cell gets straight segment, other cells get directional arrow
		for i in range(path.size()):
			var cell = path[i]
			# First cell (closest to target) gets straight segment
			if i == 0:
				print("[PushPullPreview] 📌 Cell[", i, "] at ", cell, " = STRAIGHT tile ", straight_tile)
				set_cell(cell, 0, straight_tile)
			else:
				# Other cells (closer to caster) get directional arrow
				print("[PushPullPreview] 📌 Cell[", i, "] at ", cell, " = ARROW tile ", arrow_tile)
				set_cell(cell, 0, arrow_tile)
	else:
		# For push effects, all cells get same directional arrow
		for i in range(path.size()):
			var cell = path[i]
			print("[PushPullPreview] 📌 Cell[", i, "] at ", cell, " = ARROW tile ", arrow_tile)
			set_cell(cell, 0, arrow_tile)

	print("[PushPullPreview] ========== DONE ==========\n")


## Draws push/pull arrows for multiple targets (e.g., Whirlwind)
## targets_paths: Dictionary with Unit as key and Array[Vector2] path as value
## caster_cell: Vector2 position of the ability caster
func draw_multiple_push_pull_paths(targets_paths: Dictionary, caster_cell: Vector2) -> void:
	clear()

	for target in targets_paths:
		var path = targets_paths[target]
		if path.is_empty():
			continue

		# Calculate direction from caster to target (for push) or target to caster (for pull)
		var direction = CollisionSystem.get_push_direction(caster_cell, target.cell)
		draw_push_pull_path(path, direction)


## Returns the appropriate arrow tile based on movement direction
func _get_arrow_tile_for_direction(direction: Vector2) -> Vector2i:
	if direction == Vector2.RIGHT:
		return ARROW_RIGHT
	elif direction == Vector2.LEFT:
		return ARROW_LEFT
	elif direction == Vector2.UP:
		return ARROW_UP
	elif direction == Vector2.DOWN:
		return ARROW_DOWN
	else:
		# Default to right if direction is unclear
		return ARROW_RIGHT


## Returns the appropriate straight tile based on movement direction
func _get_straight_tile_for_direction(direction: Vector2) -> Vector2i:
	if direction == Vector2.RIGHT or direction == Vector2.LEFT:
		return STRAIGHT_HORIZONTAL
	else:  # UP or DOWN
		return STRAIGHT_VERTICAL


## Clears all push/pull arrow previews
func clear_preview() -> void:
	clear()

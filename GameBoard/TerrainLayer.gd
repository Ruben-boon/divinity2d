@tool
class_name TerrainLayer
extends TileMapLayer

## TerrainLayer manages gameplay properties for each grid cell
## Tiles are painted in the editor to define walkable areas, obstacles, terrain types, etc.
## The visual appearance is provided by a separate background image

@export var grid: Resource

## Tileset indices for different terrain types
## These correspond to tiles in the tileset with different custom data
enum TerrainType {
	WALKABLE = 0,      # Green - Normal walkable terrain
	UNWALKABLE = 1,    # Red - Blocked (walls, obstacles)
	WATER = 2,         # Blue - Water (unwalkable, special properties)
	LOW_OBSTACLE = 3,  # Orange - Blocks movement but not line of sight
}

## Cache terrain data for performance
var _terrain_cache: Dictionary = {}  # Vector2 -> TerrainData

func _ready() -> void:
	if Engine.is_editor_hint():
		return
	print("[TerrainLayer] Initializing...")
	_rebuild_terrain_cache()
	print("[TerrainLayer] ✅ Loaded %d terrain tiles" % _terrain_cache.size())
	print_terrain_stats()

## Rebuild the terrain data cache from tileset custom data
func _rebuild_terrain_cache() -> void:
	_terrain_cache.clear()

	# Iterate through all used cells
	var used_cells = get_used_cells()
	print("[TerrainLayer] Found %d painted tiles" % used_cells.size())

	for cell in used_cells:
		var tile_data = get_cell_tile_data(cell)
		if tile_data:
			var terrain = _create_terrain_data_from_tile(tile_data)
			# CRITICAL: Convert Vector2i to Vector2 for consistent dictionary keys
			var cell_key = Vector2(cell.x, cell.y)
			_terrain_cache[cell_key] = terrain
			print("[TerrainLayer]   Cell %s -> %s" % [cell_key, terrain])

## Get terrain data for a specific cell
func get_terrain_at(cell: Vector2) -> TerrainData:
	# Ensure integer coordinates for dictionary lookup
	var int_cell = Vector2(int(cell.x), int(cell.y))

	if _terrain_cache.has(int_cell):
		return _terrain_cache[int_cell]

	# DEFAULT: Unpainted cells are walkable grass
	# Paint obstacles/walls where you want to block movement
	return TerrainData.create_grass()

## Check if a cell is walkable
func is_walkable(cell: Vector2) -> bool:
	var int_cell = Vector2(int(cell.x), int(cell.y))
	var terrain = get_terrain_at(int_cell)  # ← FIX: Use int_cell, not cell!
	var result = terrain.is_walkable

	# Log everything with the corrected integer coordinates
	var cached = _terrain_cache.has(int_cell)
	if cached:
		print("[TerrainLayer] is_walkable(%s) = %s (type: %s) ✅ CACHED" % [int_cell, result, terrain.terrain_type])
	else:
		print("[TerrainLayer] is_walkable(%s) = %s (type: %s) ⚠️ DEFAULT (BLOCKED)" % [int_cell, result, terrain.terrain_type])

	return result

## Check if a cell blocks line of sight
func blocks_line_of_sight(cell: Vector2) -> bool:
	var int_cell = Vector2(int(cell.x), int(cell.y))
	return get_terrain_at(int_cell).blocks_line_of_sight

## Get movement cost for a cell
func get_movement_cost(cell: Vector2) -> int:
	var int_cell = Vector2(int(cell.x), int(cell.y))
	return get_terrain_at(int_cell).movement_cost

## Create TerrainData from tile custom data
func _create_terrain_data_from_tile(tile_data: TileData) -> TerrainData:
	var terrain = TerrainData.new()

	# Read custom data from tile
	# Use get_custom_data_by_layer_id for safer access with defaults
	var walkable = tile_data.get_custom_data_by_layer_id(0) if tile_data else true
	var blocks_los = tile_data.get_custom_data_by_layer_id(1) if tile_data else false
	var move_cost = tile_data.get_custom_data_by_layer_id(2) if tile_data else 1
	var terrain_type = tile_data.get_custom_data_by_layer_id(3) if tile_data else "grass"
	var wettable = tile_data.get_custom_data_by_layer_id(4) if tile_data else false
	var flammable = tile_data.get_custom_data_by_layer_id(5) if tile_data else false
	var oilable = tile_data.get_custom_data_by_layer_id(6) if tile_data else false

	terrain.is_walkable = walkable
	terrain.blocks_line_of_sight = blocks_los
	terrain.movement_cost = move_cost
	terrain.terrain_type = terrain_type
	terrain.is_wettable = wettable
	terrain.is_flammable = flammable
	terrain.is_oilable = oilable

	print("[TerrainLayer]     → walkable=%s, type=%s, blocks_los=%s" % [walkable, terrain_type, blocks_los])

	return terrain

## Get all walkable cells within bounds (helper for GameBoard)
func get_all_walkable_cells() -> Array[Vector2]:
	var walkable: Array[Vector2] = []

	if not grid:
		push_error("TerrainLayer: Grid resource not set!")
		return walkable

	# Iterate through entire grid
	for x in range(grid.size.x):
		for y in range(grid.size.y):
			var cell = Vector2(x, y)
			if is_walkable(cell):
				walkable.append(cell)

	return walkable

## Debug: Print terrain stats
func print_terrain_stats() -> void:
	var walkable_count = 0
	var unwalkable_count = 0
	var los_blocking_count = 0

	for cell in _terrain_cache:
		var terrain = _terrain_cache[cell]
		if terrain.is_walkable:
			walkable_count += 1
		else:
			unwalkable_count += 1
		if terrain.blocks_line_of_sight:
			los_blocking_count += 1

	print("=== Terrain Stats ===")
	print("Walkable cells: %d" % walkable_count)
	print("Unwalkable cells: %d" % unwalkable_count)
	print("Line of sight blocking: %d" % los_blocking_count)
	print("Total defined cells: %d" % _terrain_cache.size())

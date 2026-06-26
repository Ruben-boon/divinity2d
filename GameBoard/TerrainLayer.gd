@tool
class_name TerrainLayer
extends TileMapLayer

## TerrainLayer manages gameplay properties for each grid cell
## Tiles are painted in the editor to define walkable areas, obstacles, terrain types, etc.
## The visual appearance is provided by a separate background image

@export var grid: Resource

## Cache terrain data for performance
var _terrain_cache: Dictionary = {}  # Vector2 -> TerrainData

func _ready() -> void:
	if Engine.is_editor_hint():
		# Visible in editor for painting
		visible = true
		return

	# Hide during gameplay (still functional, just invisible)
	visible = false
	_rebuild_terrain_cache()

## Rebuild the terrain data cache from tileset custom data
func _rebuild_terrain_cache() -> void:
	_terrain_cache.clear()

	var used_cells = get_used_cells()
	for cell in used_cells:
		var tile_data = get_cell_tile_data(cell)
		if tile_data:
			var terrain = _create_terrain_data_from_tile(tile_data)
			# Convert Vector2i to Vector2 for consistent dictionary keys
			var cell_key = Vector2(cell.x, cell.y)
			_terrain_cache[cell_key] = terrain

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
	return get_terrain_at(int_cell).is_walkable

## Check if a cell blocks line of sight
func blocks_line_of_sight(cell: Vector2) -> bool:
	var int_cell = Vector2(int(cell.x), int(cell.y))
	return get_terrain_at(int_cell).blocks_line_of_sight

## Get movement cost for a cell
func get_movement_cost(cell: Vector2) -> int:
	var int_cell = Vector2(int(cell.x), int(cell.y))
	return get_terrain_at(int_cell).movement_cost

## Check if a cell is currently on fire (units standing here should burn).
func is_on_fire(cell: Vector2) -> bool:
	var int_cell = Vector2(int(cell.x), int(cell.y))
	return get_terrain_at(int_cell).is_on_fire

## Check if a cell extinguishes fire (water or otherwise wet surface).
func is_wet(cell: Vector2) -> bool:
	var int_cell = Vector2(int(cell.x), int(cell.y))
	var terrain = get_terrain_at(int_cell)
	return terrain.is_wet or terrain.terrain_type == "water"

## Check if a cell is covered in oil (slick, flammable surface).
func is_oiled(cell: Vector2) -> bool:
	var int_cell = Vector2(int(cell.x), int(cell.y))
	return get_terrain_at(int_cell).is_oiled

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
	var on_fire = tile_data.get_custom_data_by_layer_id(7) if tile_data else false
	var oiled = tile_data.get_custom_data_by_layer_id(8) if tile_data else false

	terrain.is_walkable = walkable
	terrain.blocks_line_of_sight = blocks_los
	terrain.movement_cost = move_cost
	terrain.terrain_type = terrain_type
	terrain.is_wettable = wettable
	terrain.is_flammable = flammable
	terrain.is_oilable = oilable
	terrain.is_on_fire = on_fire
	terrain.is_oiled = oiled

	return terrain

## Returns all painted cells whose terrain matches a surface predicate.
## Used to draw persistent surface tints (fire/water/oil) in the overlay.
func get_cells_on_fire() -> Array[Vector2]:
	return _collect_cells(func(t): return t.is_on_fire)

func get_wet_cells() -> Array[Vector2]:
	return _collect_cells(func(t): return t.is_wet or t.terrain_type == "water")

func get_oiled_cells() -> Array[Vector2]:
	return _collect_cells(func(t): return t.is_oiled)

## Collects cached cells whose TerrainData satisfies `predicate`.
func _collect_cells(predicate: Callable) -> Array[Vector2]:
	var result: Array[Vector2] = []
	for cell in _terrain_cache.keys():
		if predicate.call(_terrain_cache[cell]):
			result.append(cell)
	return result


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

class_name TerrainData
extends RefCounted

## Encapsulates terrain properties for a single grid cell
## Inspired by Divinity: Original Sin's elemental surface system

## Basic properties
var is_walkable: bool = true
var blocks_line_of_sight: bool = false
var movement_cost: int = 1
var terrain_type: String = "grass"  # grass, stone, water, wood, etc.

## Elemental surface properties (Divinity-style)
var is_wettable: bool = false     # Can be affected by water spells
var is_flammable: bool = false    # Can catch fire
var is_oilable: bool = false      # Can be covered in oil

## Current surface state (for future use)
var is_wet: bool = false
var is_on_fire: bool = false
var is_oiled: bool = false

func _init(
	p_is_walkable: bool = true,
	p_blocks_los: bool = false,
	p_movement_cost: int = 1,
	p_terrain_type: String = "grass",
	p_is_wettable: bool = false,
	p_is_flammable: bool = false,
	p_is_oilable: bool = false,
	p_is_wet: bool = false,
	p_is_on_fire: bool = false,
	p_is_oiled: bool = false
):
	is_walkable = p_is_walkable
	blocks_line_of_sight = p_blocks_los
	movement_cost = p_movement_cost
	terrain_type = p_terrain_type
	is_wettable = p_is_wettable
	is_flammable = p_is_flammable
	is_oilable = p_is_oilable
	is_wet = p_is_wet
	is_on_fire = p_is_on_fire
	is_oiled = p_is_oiled

## Quick factory methods for common terrain types
static func create_grass() -> TerrainData:
	return TerrainData.new(true, false, 1, "grass", true, true, false)

static func create_stone() -> TerrainData:
	return TerrainData.new(true, false, 1, "stone", true, false, true)

static func create_wood() -> TerrainData:
	return TerrainData.new(true, false, 1, "wood", true, true, true)

static func create_water() -> TerrainData:
	return TerrainData.new(false, false, 999, "water", false, false, false)

static func create_wall() -> TerrainData:
	return TerrainData.new(false, true, 999, "wall", false, false, false)

static func create_low_obstacle() -> TerrainData:
	# Blocks movement but not line of sight (low walls, crates)
	return TerrainData.new(false, false, 999, "obstacle", false, true, false)

static func create_fire() -> TerrainData:
	# Walkable but burning surface — units standing here catch fire.
	# is_on_fire is the active state; is_flammable keeps it ignitable terrain.
	return TerrainData.new(true, false, 1, "fire", false, true, false, false, true, false)

static func create_oil() -> TerrainData:
	# Walkable but slick & flammable — costs extra movement and can be ignited.
	return TerrainData.new(true, false, 2, "oil", false, true, true, false, false, true)

func _to_string() -> String:
	return "TerrainData(%s, walkable=%s, blocks_los=%s, cost=%d)" % [
		terrain_type, is_walkable, blocks_line_of_sight, movement_cost
	]

# Terrain & Surface System

Per-cell terrain properties (walkable, sight-blocking, movement cost, elemental
surfaces) for the game board. Inspired by Divinity: Original Sin's surfaces.

## Where it lives

| Piece | File | Role |
|---|---|---|
| Per-cell data | `GameBoard/TerrainData.gd` | Properties + factory methods (`create_wall`, `create_water`, `create_fire`, `create_oil`, …) |
| Layer + cache | `GameBoard/TerrainLayer.gd` | `TileMapLayer` reading tile custom data; query API (`is_walkable`, `blocks_line_of_sight`, `get_movement_cost`, `is_on_fire`, `is_wet`, `is_oiled`) |
| Tileset | `GameBoard/terrain_tileset.tres` + `terrain_debug_tiles.svg` | Paintable tiles; atlas-x = terrain type |
| Painted map | `Main.tscn` → `GameBoard/TerrainLayer` node (`tile_map_data`) | The actual authored layout (NOT `TerrainLayer.tscn`, which is empty) |

## Tile palette (atlas-x in the tileset / SVG)

| x | Type | Walkable | Move cost | Notes |
|---|---|---|---|---|
| 0 | grass | yes | 1 | default for unpainted cells |
| 1 | wall | no | 999 | blocks line of sight |
| 2 | water | no | 999 | impassable; counts as wet (extinguishes fire if a unit could stand on it) |
| 3 | obstacle | no | 999 | cover — blocks movement, NOT sight |
| 4 | stone | yes | 1 | |
| 5 | wood | yes | 1 | flammable |
| 6 | fire | yes | 1 | `is_on_fire` — ignites units standing here |
| 7 | oil | yes | 2 | `is_oiled` + flammable — slows movement |

## Custom-data layers (tileset)

`0 is_walkable`, `1 blocks_line_of_sight`, `2 movement_cost`, `3 terrain_type`,
`4 is_wettable`, `5 is_flammable`, `6 is_oilable`, `7 is_on_fire`, `8 is_oiled`.

## Gameplay effects (implemented)

- **Movement blocking** — non-walkable cells are obstacles in both BFS reachability
  passes (`GameBoard.get_walkable_cells` / `_calculate_walkable_cells_no_overlay`)
  and A* (`Pathfinder.gd`), and stop push/pull (`CollisionSystem`).
- **Movement cost (oil slows)** — both reachability BFS passes weight neighbours by
  `terrain_layer.get_movement_cost` (`MovementOverlayManager` for the player overlay,
  `GameBoard._calculate_walkable_cells_no_overlay` for enemy AI). Oil = cost 2, so it
  shrinks how far a unit can reach. Note: the AP actually *charged* on a player move is
  still 1 per cell stepped — oil limits reach, it doesn't double-bill AP.
- **Fire / water surfaces** — `GameBoard._apply_terrain_surface_effects(unit, immediate)`,
  called on **tile entry** (from both movement paths: `_execute_move` for player walks and
  `move_unit_to_cell` for forced/AI moves) and at **turn start** (`_on_turn_started`):
  - On a fire cell → applies a fresh `BurnEffect`. Walking into fire deals the first burn
    tick **instantly** (`immediate` + not already burning) and shows the Burn icon on the
    spot. Camping refreshes the Burn each turn so it never expires while standing there,
    taking ~1 tick/turn (the normal status tick; no double hit from re-igniting).
  - On a wet cell (`is_wet` or `terrain_type == "water"`) → removes `Burn`.
  - Immovable structures (the tower) are immune.

## Visuals

The `TerrainLayer` TileMapLayer is hidden at runtime (`visible = false`) — it's logic
only, painted over the scene background. Surface tiles are shown to the player by a
**persistent tint overlay** instead:

- `UnitOverlay.draw_terrain_surfaces(fire, water, oil)` paints semi-transparent
  `ColorRect`s in its own `TerrainSurfaces` container (red=fire, blue=water, dark=oil),
  at `z_index = -1` so they sit above the background but below units.
- `GameBoard._refresh_terrain_surfaces()` feeds it the cell lists from
  `TerrainLayer.get_cells_on_fire()` / `get_wet_cells()` / `get_oiled_cells()`. Called
  once at setup; call again if terrain ever changes at runtime.
- A unit catching fire shows the **Burn** status icon (and damage numbers) via the
  existing `StatusEffectDisplay` — no terrain-specific UI needed for that.

## Not yet implemented

- Sight-blocking is read by terrain (`blocks_line_of_sight`) but the LOS checks in
  `CombatSystem` / `WorldQuery` still only consider blocking *units*, not terrain.
- Dynamic surface spread (fire spreading across oil/flammable terrain, igniting oil,
  steam/electrify interactions). The capability flags (`is_flammable`, `is_oilable`,
  `is_wettable`) exist for this but nothing mutates terrain state at runtime yet.
- Because water is impassable, "water extinguishes fire" only triggers for walkable wet
  surfaces; none are painted today (the logic is in place for future wet-grass tiles).

## Authoring terrain

Cells are stored as a base64 `PackedByteArray` on the `TerrainLayer` node in `Main.tscn`.
Each cell = 12 bytes after a 2-byte header: `int16 LE` ×6 = x, y, source_id(0),
atlas_x, atlas_y(0), alternative(0). Easiest path is to paint in the Godot editor;
hand-editing the byte array is possible but error-prone.

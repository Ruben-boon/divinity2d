<!-- # Tactical RPG Movement - Godot Project Documentation

## Project Overview

This is a **Tactical RPG Movement** system built in **Godot 4.5**. It implements a grid-based tactical movement system similar to games like Fire Emblem or Advance Wars, featuring:

- Grid-based unit movement with pathfinding
- Visual feedback for walkable tiles and movement paths
- Player-controlled cursor for unit selection and movement
- **Speed-based initiative turn system** with mixed player/enemy turns
- **AI-controlled enemy units** that pursue player units
- Turn order queue with automatic progression
- Health system with damage/heal mechanics

**Main Scene**: `Main.tscn`
**Godot Version**: 4.5
**Resolution**: 1280x720 (borderless window)

---

## 📋 Related Documentation

- **[SCALABILITY_ANALYSIS.md](SCALABILITY_ANALYSIS.md)** - Comprehensive analysis of architecture scalability for combat, tile effects, pushing, and abilities (read this first!)
- **[ARCHITECTURE_PROPOSAL.md](ARCHITECTURE_PROPOSAL.md)** - Detailed proposed architecture with Event Bus, Action System, and modular design
- **[ARCHITECTURE_SUMMARY.md](ARCHITECTURE_SUMMARY.md)** - Executive summary with quick recommendations

---

## 🔄 Refactoring Status (Phase 1 - Foundation)

**Last Updated**: January 2026

### ✅ Completed Systems

1. **EventBus (autoload/EventBus.gd)** ✅
   - Central event system for game-wide events
   - 40+ signals for combat, movement, status effects, turns
   - Enables loose coupling between systems
   - Integrated into Unit, GameBoard, TurnManager

2. **Action System (Actions/)** ✅
   - Base Action class with Command Pattern
   - MoveAction - Movement with validation
   - AttackAction - Basic combat (will be enhanced with CombatSystem)
   - WaitAction - End turn
   - Ready for abilities, items, and more

3. **StatusEffect System (StatusEffects/)** ✅
   - Base StatusEffect class
   - Concrete effects: Poison, Haste, Stun, Regeneration
   - Integrated into Unit with status_effects array
   - Turn-based processing in TurnManager
   - Stat modifiers (speed, attack, defense, movement)
   - Behavior flags (prevents_action, prevents_movement)

### 🚧 In Progress

None - Phase 1 Complete!

### 📋 Next Phase (Phase 2 - Combat Basics)

4. **CombatSystem** - Attack resolution and damage calculation
5. **DamageSystem** - Damage formulas with armor/resistances
6. **TargetingSystem** - Range checking and line of sight

---

## Project Structure

```
div22d/
├── Main.tscn                    # Main game scene
├── project.godot                # Godot project configuration
├── icon.png                     # Project icon
├── arrows.svg                   # Arrow graphics for path visualization
│
├── autoload/                    # 🆕 Autoload singletons
│   └── EventBus.gd              # Central event system
│
├── Actions/                     # 🆕 Action system (Command Pattern)
│   ├── Action.gd                # Base Action class
│   ├── MoveAction.gd            # Movement action
│   ├── AttackAction.gd          # Basic attack action
│   └── WaitAction.gd            # Wait/end turn action
│
├── StatusEffects/               # 🆕 Status effect system
│   ├── StatusEffect.gd          # Base StatusEffect class
│   ├── PoisonEffect.gd          # Poison damage over time
│   ├── HasteEffect.gd           # Speed boost
│   ├── StunEffect.gd            # Prevents actions
│   └── RegenerationEffect.gd   # Healing over time
│
├── GameBoard/                   # Core game logic and grid management
│   ├── GameBoard.gd            # Main game board orchestrator
│   ├── TurnManager.gd          # Initiative queue & turn management
│   ├── AIController.gd         # Enemy AI decision-making
│   ├── GameState.gd            # Immutable game state snapshot
│   ├── Grid.gd                 # Grid coordinate system (class)
│   ├── Grid.tres               # Grid resource (20x20, 80x80 cells)
│   ├── Pathfinder.gd           # A* pathfinding algorithm
│   ├── UnitPath.gd             # Visualizes unit movement path
│   ├── UnitPath.tscn           # UnitPath scene
│   ├── unit_path_tileset.tres  # Tileset for path visualization
│   └── Cursor/                 # Player cursor
│       ├── Cursor.gd           # Cursor controller with input handling
│       └── Cursor.tscn         # Cursor scene
│
├── Units/                       # Unit definitions and assets
│   ├── Unit.gd                 # Unit class (movement, animation, stats)
│   ├── Unit.tscn               # Unit scene template
│   ├── bear.png                # Bear unit sprite
│   ├── bugcat.png              # Cat unit sprite
│   ├── squirrel.png            # Squirrel unit sprite
│   └── unit_shadow.svg         # Unit shadow graphic
│
├── UnitOverlay/                 # Visual overlay for walkable tiles
│   ├── UnitOverlay.gd          # Overlay renderer
│   ├── UnitOverlay.tscn        # Overlay scene
│   ├── unit_overlay_tileset.tres    # Tileset for overlay
│   └── tileset_unit_overlay.svg     # Overlay graphics
│
├── UI/                          # User interface components
│   ├── TurnOrderUI.gd          # Turn order overlay (top of screen)
│   ├── TurnOrderUI.tscn        # Turn order UI scene
│   ├── UnitPortrait.gd         # Individual unit portrait card
│   └── UnitPortrait.tscn       # Portrait scene
│
└── Background/                  # Map background
    ├── Map.tscn                # Background map scene
    └── grasslands.png          # Grasslands tileset texture
```

---

## Core Architecture

### Scene Hierarchy

```
Main (Node2D)
├── Map2 (TileMapLayer)          # Background tiles
├── GameBoard (Node2D)            # Main game logic controller
│   ├── UnitOverlay (TileMapLayer)   # Shows walkable cells (semi-transparent)
│   ├── UnitPath (TileMapLayer)      # Shows movement path
│   ├── Cursor (Node2D)              # Player cursor
│   └── Units (Unit instances)
│       ├── Bear (Unit)              # Player, Speed: 5
│       ├── Cat (Unit)               # Player, Speed: 8
│       ├── Squirrel (Unit)          # Player, Speed: 3
│       ├── EnemyBear1 (Unit)        # Enemy, Speed: 4
│       └── EnemyBear2 (Unit)        # Enemy, Speed: 6
└── TurnOrderUI (CanvasLayer)     # Turn order overlay (top center)
    └── Panel (PanelContainer)
        └── MarginContainer
            └── VBoxContainer
                ├── TitleLabel ("TURN ORDER")
                └── HBoxContainer        # Contains UnitPortrait instances
```

### Component Relationships

```
┌──────────────┐       ┌──────────────┐
│ TurnManager  │◄──────│  GameBoard   │
│(Initiative)  │signals│ (Orchestrator)│
└──────────────┘       └──────────────┘
      │                       │
      │ turn_started          │ queries
      │ turn_ended            ▼
      │                ┌──────────────┐
      │                │  GameState   │
      │                │  (Snapshot)  │
      │                └──────────────┘
      │                       │
      ▼                       ▼
┌──────────────┐       ┌──────────────┐
│   Cursor     │       │AIController  │
│   (Input)    │       │(Enemy Brain) │
└──────────────┘       └──────────────┘
      │                       │
      └───────┬───────────────┘
              │
              ▼
       ┌──────────────┐
       │  GameBoard   │
       │   Execute    │
       │   Movement   │
       └──────────────┘
              │
    ┌─────────┼──────────┐
    │         │          │
    ▼         ▼          ▼
┌──────┐ ┌────────┐ ┌────────┐
│ Unit │ │Overlay │ │  Path  │
└──────┘ └────────┘ └────────┘
    │         │          │
    └─────────┼──────────┘
              ▼
        ┌──────────┐
        │PathFinder│
        └──────────┘
              │
              ▼
          ┌──────┐
          │ Grid │
          └──────┘
```

---

## Key Components

### 1. TurnManager (`GameBoard/TurnManager.gd`) 🆕

**Purpose**: Manages the initiative-based turn queue system.

**Key Responsibilities**:
- Maintains initiative queue sorted by speed (descending)
- Tracks current unit and round number
- Handles turn progression and round cycling
- Provides tie-breaking (player units first on speed ties)

**Important Methods**:
- `initialize(units: Array)` - Sorts units by speed, builds queue
- `get_current_unit() -> Unit` - Returns whose turn it is
- `advance_turn()` - Moves to next unit, wraps around for new rounds
- `recalculate_initiative()` - Re-sorts queue (for speed changes)
- `remove_unit(unit)` / `insert_unit(unit)` - Dynamic queue management

**Signals Emitted**:
- `turn_started(unit: Unit)` - New turn begins
- `turn_ended(unit: Unit)` - Turn completes
- `round_completed(round_num: int)` - Full cycle completes
- `initiative_order_changed(queue: Array)` - Queue changes (for UI)

**File Location**: `GameBoard/TurnManager.gd:1`

---

### 2. AIController (`GameBoard/AIController.gd`) 🆕

**Purpose**: Enemy AI decision-making system.

**Key Responsibilities**:
- Analyzes game state for enemy units
- Decides actions (move, wait, attack, etc.)
- Finds optimal moves toward targets
- Supports multiple AI behavior patterns

**AI Behaviors**:
- `AGGRESSIVE` - Always moves toward nearest player
- `DEFENSIVE` - Only moves if player nearby
- `SUPPORT` - Future: moves toward allies
- `IDLE` - Does not move

**Important Methods**:
- `decide_action(actor: Unit, game_state: GameState, walkable_cells: Array) -> Dictionary`
  - Returns action dictionary: `{type, target_cell, target_unit}`
- `_find_closest_cell_to_target()` - Pathfinding toward objective
- `_evaluate_threat_level()` - Future: risk assessment

**File Location**: `GameBoard/AIController.gd:1`

---

### 3. GameState (`GameBoard/GameState.gd`) 🆕

**Purpose**: Immutable snapshot of game for AI decision-making.

**Key Responsibilities**:
- Provides spatial queries without exposing GameBoard internals
- Prevents AI from "cheating" by accessing private data
- Cached unit lists by team for performance

**Properties**:
- `all_units`, `player_units`, `enemy_units` - Unit arrays
- `units_by_cell: Dictionary` - Spatial index (Vector2 → Unit)
- `grid: Grid` - Grid reference
- `round_number: int` - Current round

**Important Methods**:
- `get_unit_at(cell: Vector2) -> Unit` - Cell occupancy check
- `is_cell_occupied(cell: Vector2) -> bool` - Quick check
- `get_units_in_range(center: Vector2, range: int) -> Array` - Spatial query
- `get_distance(from: Vector2, to: Vector2) -> int` - Manhattan distance
- `find_nearest_unit(from: Vector2, candidates: Array) -> Unit` - Nearest target

**File Location**: `GameBoard/GameState.gd:1`

---

### 4. GameBoard (`GameBoard/GameBoard.gd`)

**Purpose**: Orchestrates turn-based gameplay, delegates to managers.

**Key Responsibilities**:
- Maintains `_units` dictionary (spatial index)
- Executes movement for all units (player & AI)
- Responds to TurnManager signals
- Handles player input via Cursor
- Builds GameState snapshots for AI

**Important Methods**:
- `get_walkable_cells(unit: Unit) -> Array` - Flood fill for movement range
- `_execute_move(unit, target_cell, walkable_cells)` - Universal move execution
- `_execute_ai_turn(enemy: Unit)` - AI turn processing
- `_on_turn_started(unit: Unit)` - Auto-selects player units
- `_on_Cursor_accept_pressed(cell: Vector2)` - Player move input

**Signals Listened To**:
- `TurnManager.turn_started` - Begin turn (player or AI)
- `TurnManager.turn_ended` - Clean up after turn
- `Cursor.accept_pressed` - Player clicks destination
- `Cursor.moved` - Preview path update

**File Location**: `GameBoard/GameBoard.gd:1`

---

### 2. Grid (`GameBoard/Grid.gd` + `Grid.tres`)

**Purpose**: Shared resource providing grid coordinate system and conversion utilities.

**Properties**:
- `size: Vector2` - Grid dimensions (default: 20x20 cells)
- `cell_size: Vector2` - Cell size in pixels (default: 80x80)

**Key Methods**:
- `calculate_map_position(grid_position: Vector2) -> Vector2` - Converts grid coords to pixel position
- `calculate_grid_coordinates(map_position: Vector2) -> Vector2` - Converts pixel position to grid coords
- `is_within_bounds(cell_coordinates: Vector2) -> bool` - Checks if cell is within grid
- `grid_clamp(grid_position: Vector2) -> Vector2` - Clamps position to grid bounds

**Usage**: Shared across GameBoard, Cursor, Unit, and pathfinding systems.

**File Location**: `GameBoard/Grid.gd:1`

---

### 3. PathFinder (`GameBoard/Pathfinder.gd`)

**Purpose**: Implements A* pathfinding algorithm using Godot's `AStarGrid2D`.

**Algorithm**: A* with Manhattan heuristic, no diagonal movement.

**Key Methods**:
- `_init(grid: Grid, walkable_cells: Array)` - Initializes pathfinder with grid and walkable cells
- `calculate_point_path(start: Vector2, end: Vector2) -> PackedVector2Array` - Returns path from start to end

**Implementation Details**:
- Uses `AStarGrid2D` for efficient pathfinding
- Sets solid points for non-walkable cells
- Manhattan distance heuristic (HEURISTIC_MANHATTAN)
- No diagonal movement (DIAGONAL_MODE_NEVER)

**File Location**: `GameBoard/Pathfinder.gd:1`

---

### 4. Unit (`Units/Unit.gd`)

**Purpose**: Represents a game unit with movement, animation, and visual representation.

**Extends**: `Path2D` (for smooth movement along paths)

**Properties**:
- `grid: Resource` - Reference to Grid resource
- `team: Team` - PLAYER or ENEMY enum
- `unit_name: String` - Display name for UI
- `speed: int` - Initiative stat (1-10, higher goes first)
- `max_health: int` - Maximum health points (default: 100)
- `current_health: int` - Current health points
- `portrait: Texture` - Unit portrait for UI
- `move_range: int` - Maximum movement distance in cells
- `move_speed: float` - Movement speed in pixels/second (default: 600.0)
- `skin: Texture` - Unit sprite texture
- `skin_offset: Vector2` - Sprite offset for proper alignment
- `cell: Vector2` - Current grid position
- `is_selected: bool` - Selection state (triggers animation)

**Signals**:
- `walk_finished` - Emitted when unit completes movement

**Key Methods**:
- `walk_along(path: PackedVector2Array)` - Animates unit movement along a path
- `take_damage(amount: int)` - Reduces current_health, triggers death if HP reaches 0
- `heal(amount: int)` - Restores health up to max_health
- `is_alive() -> bool` - Returns whether unit has health remaining
- `die()` - Called when health reaches 0 (future: death animation, removal)
- Uses `PathFollow2D` for smooth curve-based movement
- Automatically converts grid coordinates to map positions

**Animation States**:
- `idle` - Default state
- `selected` - Plays when unit is selected

**Child Nodes**:
- `PathFollow2D/Sprite` - Visual representation
- `AnimationPlayer` - Handles idle/selected animations

**File Location**: `Units/Unit.gd:1`

---

### 5. Cursor (`GameBoard/Cursor/Cursor.gd`)

**Purpose**: Player-controlled cursor for navigating the grid and selecting units.

**Input Methods**:
- Mouse/touch movement
- Keyboard navigation (arrow keys)
- Click/accept (mouse click or ui_accept)

**Properties**:
- `grid: Resource` - Reference to Grid resource
- `ui_cooldown: float` - Delay between keyboard movements (default: 0.1s)
- `cell: Vector2` - Current hovered cell

**Signals**:
- `accept_pressed(cell: Vector2)` - Emitted on click/accept
- `moved(new_cell: Vector2)` - Emitted when cursor moves to new cell

**Key Features**:
- Cooldown timer prevents rapid keyboard movement
- Automatically clamps to grid bounds
- Visual feedback (draws rectangle around current cell)
- Supports both mouse and keyboard input

**File Location**: `GameBoard/Cursor/Cursor.gd:1`

---

### 6. UnitPath (`GameBoard/UnitPath.gd`)

**Purpose**: Visualizes the movement path from a unit's current position to a target cell.

**Extends**: `TileMapLayer` (Godot 4.5)

**Properties**:
- `grid: Resource` - Reference to Grid resource
- `current_path: PackedVector2Array` - Currently displayed path

**Key Methods**:
- `initialize(walkable_cells: Array)` - Creates PathFinder for walkable cells
- `draw(cell_start: Vector2, cell_end: Vector2)` - Draws path between two cells
- `stop()` - Clears path and pathfinder

**Rendering**:
- Uses `set_cells_terrain_connect()` for autotile path rendering
- Provides smooth connected path visualization
- Uses terrain set 0, terrain 0

**File Location**: `GameBoard/UnitPath.gd:3`

---

### 7. UnitOverlay (`UnitOverlay/UnitOverlay.gd`)

**Purpose**: Highlights all cells a selected unit can walk to.

**Extends**: `TileMapLayer` (Godot 4.5)

**Key Methods**:
- `draw(cells: Array)` - Fills tilemap with walkable cells
- `clear()` - Removes overlay

**Visual Styling**:
- Semi-transparent overlay (modulate alpha ~0.29)
- `light_mask = 0` (doesn't interact with lighting)
- Simple fill operation, no pathfinding required

**Usage Pattern**:
1. Unit is selected
2. GameBoard calculates walkable cells
3. UnitOverlay renders all reachable cells
4. UnitPath shows specific route when hovering over a cell

**File Location**: `UnitOverlay/UnitOverlay.gd:3`

---

### 8. TurnOrderUI (`UI/TurnOrderUI.gd`) 🆕

**Purpose**: Visual overlay showing turn order queue at top of screen.

**Extends**: `CanvasLayer`

**Properties**:
- `max_portraits: int` - Maximum number of unit portraits to display (default: 7)

**Key Methods**:
- `update_queue(queue: Array)` - Refreshes display with new initiative queue
- `highlight_current(current_unit: Unit)` - Highlights active unit with yellow border
- `animate_transition()` - Fade effect when turn changes

**Visual Features**:
- Displays unit name and speed stat
- Team color indicator (blue = player, red = enemy)
- Yellow border and bright tint for current unit
- Scrolls through queue showing upcoming turns

**Signals Listened To**:
- `TurnManager.initiative_order_changed` - Full queue refresh
- Called directly from `GameBoard._on_turn_started()` for highlighting

**File Location**: `UI/TurnOrderUI.gd:1`

---

### 9. UnitPortrait (`UI/UnitPortrait.gd`) 🆕

**Purpose**: Individual unit card displayed in turn order UI.

**Extends**: `PanelContainer`

**Properties**:
- `unit: Unit` - Unit to display (triggers update on set)
- `is_current: bool` - Whether this is the active unit (triggers style update)

**Visual Elements**:
- Name label (unit.unit_name)
- Speed label ("SPD: X")
- Health label ("HP: X/Y")
- Team color indicator bar (blue/red)
- Yellow border when current

**Styling**:
- Normal: Default panel style, white modulate
- Current: Yellow border (3px), bright yellow tint (1.2, 1.2, 1.0)

**File Location**: `UI/UnitPortrait.gd:1`

---

## Game Flow

### Initiative-Based Turn System 🆕

```
GAME START
├─> GameBoard._ready()
├─> Collect all units from scene
├─> TurnManager.initialize(units)
│   ├─> Sort by speed (descending)
│   ├─> Player units first on ties
│   └─> Print initiative order to console
└─> TurnManager.advance_turn()
    └─> First unit's turn begins

TURN LOOP
├─> TurnManager emits turn_started(unit)
│
├─> Is Player Unit?
│   ├─> GameBoard auto-selects unit
│   ├─> Show walkable cells overlay
│   ├─> Wait for player input
│   ├─> Player clicks destination
│   ├─> Execute move
│   └─> TurnManager.advance_turn()
│
└─> Is Enemy Unit?
    ├─> Wait 0.5s (visual clarity)
    ├─> Build GameState snapshot
    ├─> AIController.decide_action()
    │   ├─> Find nearest player
    │   └─> Calculate best move toward target
    ├─> Execute move
    └─> TurnManager.advance_turn()

TURN ADVANCE
├─> Current unit index ++
├─> If end of queue:
│   ├─> Wrap to start (index = 0)
│   ├─> Round number ++
│   └─> Print new round
└─> Emit turn_started(next_unit)
    └─> Loop continues...
```

**Current Turn Order** (by speed):
1. Cat (Player, Speed: 8, HP: 80/80)
2. Enemy2 (Enemy, Speed: 6, HP: 150/150)
3. Bear (Player, Speed: 5, HP: 120/120)
4. Enemy1 (Enemy, Speed: 4, HP: 150/150)
5. Squirrel (Player, Speed: 3, HP: 60/60)
→ Then round 2, repeating same order

---

### Player Turn Flow

```
1. Turn starts for player unit
   └─> GameBoard._on_turn_started(unit)
       └─> _select_unit(unit)
           ├─> unit.is_selected = true
           ├─> Calculate walkable cells (flood fill)
           ├─> UnitOverlay.draw(walkable_cells)
           └─> UnitPath.initialize(walkable_cells)

2. Player moves cursor
   └─> Cursor emits "moved" signal
       └─> GameBoard._on_Cursor_moved(new_cell)
           └─> UnitPath.draw(unit.cell, new_cell)
               └─> Shows path preview

3. Player clicks destination
   └─> Cursor emits "accept_pressed" signal
       └─> GameBoard._on_Cursor_accept_pressed(cell)
           ├─> Check: Is current unit's turn?
           ├─> Check: Is cell walkable?
           └─> _execute_move(unit, cell, walkable_cells)
               ├─> Update _units dictionary
               ├─> unit.walk_along(path)
               ├─> await unit.walk_finished
               ├─> _deselect_unit(unit)
               └─> TurnManager.advance_turn()
```

---

### Enemy Turn Flow 🆕

```
1. Turn starts for enemy unit
   └─> GameBoard._on_turn_started(unit)
       └─> Wait 0.5s
           └─> _execute_ai_turn(enemy)

2. Build game snapshot
   └─> GameState.new(all_units, grid, round_number)
       ├─> Cache player_units array
       ├─> Cache enemy_units array
       └─> Build units_by_cell spatial index

3. AI decides action
   └─> AIController.decide_action(enemy, game_state, walkable_cells)
       ├─> Find nearest player unit
       ├─> Calculate walkable cells closest to target
       └─> Return action: {type: MOVE, target_cell: Vector2}

4. Execute action
   └─> match action.type:
       └─> MOVE:
           └─> _execute_move(enemy, target_cell, walkable_cells)
               ├─> Calculate and draw path
               ├─> Update _units dictionary
               ├─> enemy.walk_along(path)
               └─> await enemy.walk_finished

5. Advance turn
   └─> TurnManager.advance_turn()
       └─> Next unit's turn begins
```

### Pathfinding Flow

```
1. UnitPath.draw(start, end) is called
   └─> PathFinder.calculate_point_path(start, end)
       └─> AStarGrid2D.get_id_path(start, end)
           ├─> Uses A* algorithm
           ├─> Manhattan heuristic
           ├─> Avoids solid (non-walkable) cells
           └─> Returns PackedVector2Array of grid cells

2. UnitPath renders path
   └─> set_cells_terrain_connect(path, 0, 0)
       └─> Autotile connects path cells visually
```

### Movement Animation Flow

```
1. Unit.walk_along(path) is called
   └─> Creates Curve2D from grid path
       ├─> Converts grid coords to map positions
       └─> Adds points to curve

2. _process(delta) updates PathFollow2D
   └─> PathFollow2D.progress increases
       └─> Sprite follows curve smoothly

3. When progress_ratio >= 1.0
   └─> Emit "walk_finished" signal
       ├─> Clear curve
       └─> Snap to final grid position
```

---

## Technical Details

### Godot 4.5 TileMapLayer Migration

This project uses **Godot 4.5's new `TileMapLayer`** instead of the deprecated `TileMap` node.

**Key API Changes**:
- `TileMap` → `TileMapLayer`
- `set_cell(layer, coords, source_id, atlas_coords)` → `set_cell(coords, source_id, atlas_coords)`
- `set_cells_terrain_connect(layer, cells, terrain_set, terrain)` → `set_cells_terrain_connect(cells, terrain_set, terrain)`
- Removed `format = 2` from scene files
- Each layer is now a separate node instead of indexed layers

**Files Updated**:
- `UnitPath.gd` - Extends TileMapLayer, updated set_cells_terrain_connect
- `UnitOverlay.gd` - Extends TileMapLayer, updated set_cell
- `Main.tscn` - Changed node types to TileMapLayer
- `UnitPath.tscn` - Changed node type to TileMapLayer
- `UnitOverlay.tscn` - Changed node type to TileMapLayer

---

### Input Mapping

Defined in `project.godot`:

- `move_right` - Arrow right / D
- `move_up` - Arrow up / W
- `move_left` - Arrow left / A
- `move_down` - Arrow down / S
- `click` - Left mouse button
- `ui_accept` - Enter/Space (Godot default)
- `ui_cancel` - Escape (Godot default)

---

### Grid System

**Coordinate Systems**:
1. **Grid Coordinates** - Integer cell positions (e.g., Vector2(5, 3))
2. **Map Coordinates** - Pixel positions in the game world (e.g., Vector2(400, 240))

**Conversion**:
- Grid → Map: `grid_position * cell_size + (cell_size / 2)` (centers in cell)
- Map → Grid: `floor(map_position / cell_size)`

**Grid Size**: 20x20 cells
**Cell Size**: 80x80 pixels
**Total Map Size**: 1600x1600 pixels

---

### Flood Fill Algorithm

Located in `GameBoard._flood_fill()` (GameBoard.gd:60)

**Purpose**: Calculate all reachable cells within a unit's movement range.

**Algorithm**:
```
1. Start with unit's current cell
2. Use stack-based exploration
3. For each cell:
   - Check if within grid bounds
   - Check if already visited
   - Calculate Manhattan distance from start
   - If distance <= max_distance:
     - Add to walkable cells
     - Queue all adjacent non-occupied cells
4. Return array of walkable cells
```

**Constraints**:
- Respects `move_range` (Manhattan distance)
- Skips occupied cells (cells with units)
- No diagonal movement
- Stack-based (avoids recursion)

---

## Design Patterns

### 1. Signal-Based Communication

Components communicate through Godot's signal system rather than direct method calls:

```gdscript
# Cursor emits signals
signal accept_pressed(cell)
signal moved(new_cell)

# GameBoard connects to signals
Cursor.accept_pressed → GameBoard._on_Cursor_accept_pressed()
Cursor.moved → GameBoard._on_Cursor_moved()
Unit.walk_finished → GameBoard (handled with await)
```

**Benefits**: Loose coupling, easier to extend, clear event flow.

---

### 2. Resource-Based Data Sharing

The `Grid` resource is shared across multiple components:

```gdscript
GameBoard.grid = ExtResource("Grid.tres")
UnitPath.grid = ExtResource("Grid.tres")
Cursor.grid = ExtResource("Grid.tres")
Unit.grid = ExtResource("Grid.tres")
```

**Benefits**: Single source of truth, no data synchronization, easy to modify grid properties.

---

### 3. Class Names for Type Safety

All major components use `class_name` for type safety:

```gdscript
class_name GameBoard
class_name Grid
class_name PathFinder
class_name Unit
class_name Cursor
class_name UnitPath
class_name UnitOverlay
```

**Benefits**: Type checking, autocompletion, clearer code.

---

### 4. Export Variables for Editor Configuration

Heavy use of `@export` for designer-friendly tweaking:

```gdscript
@export var grid: Resource
@export var move_range := 6
@export var move_speed := 600.0
@export var skin: Texture
@export var ui_cooldown := 0.1
```

**Benefits**: No code changes needed for balancing, visual editor configuration.

---

### 5. Tool Scripts for Editor Visualization

`@tool` directive allows scripts to run in the editor:

```gdscript
@tool
class_name Unit
extends Path2D
```

**Benefits**: Preview units and cursor in the editor, immediate visual feedback.

---

## Current Game State

### Active Units in Main.tscn

**Player Units**:
1. **Bear** - Speed: 5, HP: 120, Move Range: 3
2. **Cat** - Speed: 8, HP: 80, Move Range: 8
3. **Squirrel** - Speed: 3, HP: 60, Move Range: 5

**Enemy Units**:
1. **Enemy1** - Speed: 4, HP: 150, Move Range: 4
2. **Enemy2** - Speed: 6, HP: 150, Move Range: 4

### Scene Instances

- **Background**: Grasslands tilemap
- **Overlay**: Semi-transparent (alpha ~0.29)
- **Cursor**: Visible, white rectangle outline
- **Path**: Dynamic, shown on hover

---

## Common Operations

### Adding a New Unit

1. Instance `Unit.tscn` as child of GameBoard
2. Set properties in inspector:
   - `position` - Starting pixel position
   - `move_range` - Movement distance
   - `skin` - Unit sprite texture
   - `skin_offset` - Sprite alignment
   - `grid` - Reference to Grid.tres
3. Unit auto-registers with GameBoard on `_ready()`

### Modifying Grid Size

1. Open `GameBoard/Grid.tres`
2. Modify `size` property (e.g., Vector2(30, 30))
3. All components automatically adapt

### Changing Movement Speed

- Modify `move_speed` in Unit inspector (pixels/second)
- Default: 600.0

### Adjusting Cursor Responsiveness

- Modify `ui_cooldown` in Cursor inspector
- Lower value = faster keyboard movement
- Default: 0.1 seconds

---

## Known Issues & Limitations

### Current Implementation

1. **No Combat System** - Only movement is implemented (health system exists but no damage dealing)
2. **No Win/Loss Conditions** - Game loops indefinitely
3. **Single Layer Movement** - All units exist on same plane
4. **No Terrain Costs** - All walkable cells have equal movement cost
5. **Basic AI** - Enemies only move toward nearest player
6. **No Death System** - Units with 0 HP remain in game (death placeholder exists)

### Technical Notes

1. **Grid Resource Requirement**: `UnitPath.grid` must be set in scene files or initialization will fail with null error
2. **PathFollow2D Progress**: Must be set to 0.00001 (not 0.0) to avoid Zero Length Interval error
3. **Curve2D Resource**: Must be created at runtime (not in editor) to prevent movement issues

---

## Extension Points

### Easy to Add

1. **Terrain Types**: Add terrain cost to Grid, modify flood fill to consider costs
2. **Combat System**: Add attack range, damage calculations, health stats to Unit
3. **Turn Manager**: Create TurnManager class, manage unit activation
4. **Enemy AI**: Implement AI behavior in new AIController class
5. **Unit Stats**: Extend Unit with HP, attack, defense, etc.
6. **Abilities**: Add special abilities with different range/effect patterns
7. **Multiple Maps**: Create additional map scenes, implement scene transitions
8. **Save/Load**: Serialize unit positions and states

### Moderate Complexity

1. **Fog of War**: Track visible cells, hide unexplored areas
2. **Multiple Factions**: Add team system, prevent friendly fire
3. **Status Effects**: Implement buff/debuff system
4. **Obstacles**: Dynamic obstacles that block movement
5. **Ranged Attacks**: Add line-of-sight checking
6. **Terrain Effects**: Implement terrain bonuses/penalties

---

## Code Style & Conventions

### Naming Conventions

- **Private variables**: Prefix with underscore (`_units`, `_active_unit`, `_pathfinder`)
- **Export variables**: No prefix (`grid`, `move_range`, `skin`)
- **Signals**: Snake_case (`accept_pressed`, `walk_finished`, `moved`)
- **Constants**: SCREAMING_SNAKE_CASE (`DIRECTIONS`)
- **Class names**: PascalCase (`GameBoard`, `PathFinder`, `UnitPath`)

### Documentation

- Use `##` for GDScript documentation comments
- Document class purpose, methods, and signals
- Inline comments for complex logic

### File Organization

- One class per file
- Matching scene file for visual components
- Resources in same directory as related scripts

---

## Performance Considerations

### Optimizations Present

1. **Flood Fill Stack-Based** - Avoids recursion overhead
2. **AStarGrid2D** - Efficient native pathfinding
3. **Signal-Based Updates** - Only recalculate on events
4. **Resource Sharing** - Single Grid instance
5. **Process Control** - Units only process during movement (`set_process(false)` when idle)

### Potential Bottlenecks

1. **Large Grids** - Flood fill is O(n) where n = grid size
2. **Many Units** - Dictionary lookup is fast but scales with unit count
3. **Path Rendering** - TileMapLayer updates could be batched
4. **Curve Generation** - Recreated on every movement

---

## Dependencies

### Godot Built-in Nodes

- `Node2D` - Base spatial node
- `Path2D` / `PathFollow2D` - Unit movement
- `Sprite2D` - Unit visuals
- `AnimationPlayer` - Unit animations
- `Timer` - Cursor cooldown
- `TileMapLayer` - Path and overlay rendering (Godot 4.5+)

### Godot Built-in Classes

- `AStarGrid2D` - Pathfinding
- `Curve2D` - Movement paths
- `Resource` - Grid data sharing
- `PackedVector2Array` - Path storage

### No External Dependencies

This project uses only Godot's built-in functionality.

---

## Testing Checklist

### Basic Functionality

- [ ] Cursor moves with mouse
- [ ] Cursor moves with keyboard
- [ ] Clicking unit selects it
- [ ] Walkable cells highlight when unit selected
- [ ] Path shows when hovering over valid cell
- [ ] Clicking valid cell moves unit
- [ ] Unit animates along path smoothly
- [ ] ESC key deselects active unit
- [ ] Units cannot move to occupied cells
- [ ] Movement respects move_range limits

### Edge Cases

- [ ] Clicking outside grid bounds
- [ ] Selecting unit at grid edge
- [ ] Moving unit with move_range = 0
- [ ] Clicking same cell unit is on
- [ ] Rapid cursor movement with keyboard
- [ ] Clicking during unit movement
- [ ] Multiple units with different move ranges

---

## Quick Reference

### Important File Locations

| Component | Script | Scene | Line Reference |
|-----------|--------|-------|----------------|
| GameBoard | GameBoard/GameBoard.gd | Main.tscn:65 | GameBoard.gd:1 |
| Grid | GameBoard/Grid.gd | Grid.tres | Grid.gd:1 |
| PathFinder | GameBoard/Pathfinder.gd | N/A | Pathfinder.gd:1 |
| Unit | Units/Unit.gd | Units/Unit.tscn | Unit.gd:1 |
| Cursor | GameBoard/Cursor/Cursor.gd | Cursor.tscn | Cursor.gd:1 |
| UnitPath | GameBoard/UnitPath.gd | UnitPath.tscn | UnitPath.gd:3 |
| UnitOverlay | UnitOverlay/UnitOverlay.gd | UnitOverlay.tscn | UnitOverlay.gd:3 |

### Key Constants

- Grid Size: `Vector2(20, 20)` - Grid.tres:7
- Cell Size: `Vector2(80, 80)` - Grid.tres:8
- Default Move Speed: `600.0` pixels/second - Unit.gd:16
- UI Cooldown: `0.1` seconds - Cursor.gd:15
- Movement Directions: `[LEFT, RIGHT, UP, DOWN]` - GameBoard.gd:7

---

## Version History

- **Current**: Godot 4.5 with TileMapLayer
- **Previous**: Used deprecated TileMap (migrated January 2026)

---

## Additional Notes

This project serves as an excellent foundation for a tactical RPG. The architecture is clean, modular, and well-documented. The separation of concerns between movement visualization (UnitPath), range visualization (UnitOverlay), and game logic (GameBoard) makes it easy to extend.

The signal-based communication pattern ensures components remain loosely coupled, and the resource-based Grid sharing prevents synchronization issues.

Future developers should focus on adding:
1. Turn-based mechanics
2. Combat system
3. AI for enemy units
4. Additional unit types and abilities
5. Level progression and win conditions -->

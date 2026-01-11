# Enemy Unit System Documentation

## Overview

The enemy unit system adds AI-controlled opponents to the tactical RPG. It includes:
- Team-based unit classification (PLAYER vs ENEMY)
- Turn-based gameplay (alternating player/enemy turns)
- Basic AI with multiple behavior patterns
- Automatic enemy movement and pathfinding

---

## Components Added

### 1. Team System (Unit.gd:8-12)

Added `Team` enum to the base `Unit` class:

```gdscript
enum Team {
    PLAYER,  # Player-controlled units
    ENEMY    # AI-controlled enemy units
}

@export var team: Team = Team.PLAYER
```

**Usage**: All units now have a `team` property that determines which side they're on.

---

### 2. EnemyUnit Class (Units/EnemyUnit.gd)

Extends `Unit` with AI decision-making capabilities.

**AI Behaviors**:
- `AGGRESSIVE` - Always moves toward nearest player unit
- `DEFENSIVE` - Only moves if player is within detection range (move_range + 2)
- `IDLE` - Does not move (stationary enemy)

**Key Method**:
```gdscript
func decide_move(player_units: Array, walkable_cells: Array) -> Vector2
```
Returns the target cell the enemy wants to move to based on its AI behavior.

**Algorithm**:
1. Find nearest player unit (Manhattan distance)
2. Check behavior constraints (defensive range check)
3. From walkable cells, find the one closest to target player
4. Return best move

**File Location**: `Units/EnemyUnit.gd:1`

---

### 3. Turn System (GameBoard.gd)

Added turn-based gameplay management:

**New Properties**:
- `_current_turn: Turn` - Tracks whose turn it is (PLAYER or ENEMY)
- `_player_units_moved: int` - Counts how many player units have moved
- `_is_processing_ai: bool` - Prevents overlapping AI execution
- `enable_enemy_ai: bool` - Toggle AI on/off (export var)

**Turn Flow**:
```
1. PLAYER TURN
   ├─ Player selects and moves each unit
   ├─ After all player units moved
   └─ _end_player_turn() → Switch to ENEMY turn

2. ENEMY TURN
   ├─ 0.5s delay
   ├─ For each enemy unit:
   │   ├─ Calculate walkable cells
   │   ├─ AI decides target cell
   │   ├─ Move enemy unit
   │   └─ 0.3s delay between moves
   └─ _end_enemy_turn() → Switch to PLAYER turn
```

**Key Methods**:
- `_end_player_turn()` - Transitions to enemy turn, triggers AI
- `_process_enemy_turn()` - Executes all enemy movements
- `_move_enemy_unit(enemy, target_cell)` - Moves a single enemy
- `_end_enemy_turn()` - Returns to player turn
- `_get_units_by_team(team)` - Helper to filter units by team

**File Location**: `GameBoard/GameBoard.gd:179-245`

---

### 4. Unit Selection Restrictions (GameBoard.gd:123-127)

Updated `_select_unit()` to only allow selecting units from the active team:

```gdscript
# Only allow selecting units that belong to the current turn's team
if _current_turn == Turn.PLAYER and unit.team != Unit.Team.PLAYER:
    return
if _current_turn == Turn.ENEMY and unit.team != Unit.Team.ENEMY:
    return
```

This prevents players from selecting enemy units during player turn (and vice versa).

---

### 5. EnemyUnit Scene (Units/EnemyUnit.tscn)

Pre-configured enemy unit scene with:
- Red-tinted sprite (`modulate = Color(1, 0.7, 0.7, 1)`)
- Red selection animation (pulses red instead of white)
- Default: Bear sprite, team = ENEMY, move_range = 4
- AI behavior configurable in inspector

**File Location**: `Units/EnemyUnit.tscn:1`

---

## How to Use

### Adding Enemy Units to a Scene

1. Instance `EnemyUnit.tscn` as a child of `GameBoard`
2. Set position (pixel coordinates will auto-convert to grid cells)
3. Configure properties in inspector:
   - `ai_behavior` - Choose AGGRESSIVE (0), DEFENSIVE (1), or IDLE (2)
   - `move_range` - How far the enemy can move
   - `move_speed` - Animation speed
   - `skin` - Change sprite texture if desired

**Example (Main.tscn:113-121)**:
```gdscript
[node name="EnemyBear1" parent="GameBoard" instance=ExtResource("2_enemy")]
position = Vector2(1200, 320)
curve = SubResource("Curve2D_enemy1")
ai_behavior = 0  # AGGRESSIVE
```

---

### Current Setup (Main.tscn)

**Player Units** (Team.PLAYER):
- Bear - Position (600, 480), Move Range: 3
- Cat - Position (850, 412), Move Range: 8
- Squirrel - Position (355, 298), Move Range: 5

**Enemy Units** (Team.ENEMY):
- EnemyBear1 - Position (1200, 320), Move Range: 4, Aggressive
- EnemyBear2 - Position (1120, 560), Move Range: 4, Aggressive

---

## Gameplay Instructions

### How to Play

1. **Player Turn**:
   - Click on a player unit (Bear, Cat, or Squirrel)
   - Walkable cells highlight (semi-transparent overlay)
   - Hover over destination to see path
   - Click destination to move
   - Repeat for each player unit
   - After all player units move → Enemy turn starts automatically

2. **Enemy Turn**:
   - Watch as enemy units move toward your units
   - 0.5s delay before enemies start
   - 0.3s delay between each enemy movement
   - After all enemies move → Player turn resumes

3. **Controls**:
   - Mouse: Click to select/move units, hover to preview path
   - Keyboard: Arrow keys to move cursor, Enter/Space to select
   - ESC: Deselect active unit

---

## AI Behavior Details

### AGGRESSIVE (0)
- **Goal**: Always approach nearest player
- **Logic**: Moves as close as possible to nearest player unit each turn
- **Use Case**: Front-line attackers, aggressive enemies

### DEFENSIVE (1)
- **Goal**: Protect an area, only engage nearby players
- **Logic**: Only moves if nearest player is within `move_range + 2` cells
- **Use Case**: Guards, defensive positions, area control

### IDLE (2)
- **Goal**: Stay in place
- **Logic**: Never moves (stays at current cell)
- **Use Case**: Stationary obstacles, immobile enemies, traps

---

## Technical Details

### Turn End Conditions

**Player Turn Ends When**:
- All player units have moved exactly once
- Counter tracked: `_player_units_moved >= player_units.size()`

**Enemy Turn Ends When**:
- All enemy units have processed (moved or stayed)
- Automatic transition back to player turn

### AI Pathfinding

Enemies use the same pathfinding system as players:
1. Calculate walkable cells using flood fill (respects move_range)
2. Initialize PathFinder with walkable cells
3. Find path from current cell to target cell
4. Walk along path using `walk_along()`

### Visual Feedback

- **Player units**: Normal colors, white selection pulse
- **Enemy units**: Red-tinted (modulate 1.0, 0.7, 0.7), red selection pulse
- **Path visualization**: Shown during enemy movement
- **Timing**: Deliberate delays prevent instant movement (clearer to observe)

---

## Configuration Options

### GameBoard Export Variables

```gdscript
@export var enable_enemy_ai := true
```
- Set to `false` to allow manual control of enemy units (for testing)
- Set to `true` for automatic AI behavior (default)

### EnemyUnit Export Variables

```gdscript
@export var ai_behavior: AIBehavior = AIBehavior.AGGRESSIVE
@export var move_range := 4
@export var move_speed := 600.0
```

---

## Extending the System

### Adding New AI Behaviors

1. Add new enum value to `EnemyUnit.AIBehavior`:
   ```gdscript
   enum AIBehavior {
       AGGRESSIVE,
       DEFENSIVE,
       IDLE,
       YOUR_NEW_BEHAVIOR  # Add here
   }
   ```

2. Add logic to `decide_move()`:
   ```gdscript
   if ai_behavior == AIBehavior.YOUR_NEW_BEHAVIOR:
       # Your AI logic here
       return target_cell
   ```

### Adding Combat System

The turn system is ready for combat. To add attacks:

1. Add `attack_range` to Unit
2. In `_process_enemy_turn()`, check if enemy is within attack range
3. Instead of moving, trigger attack
4. Add damage/health system
5. Handle unit death

### Adding More Complex AI

Current AI is simple (nearest target). To improve:

1. **Priority Targeting**: Target weakest/strongest player
2. **Flanking**: Prefer positions that surround player units
3. **Formation**: Maintain distance from other enemies
4. **Retreat**: Move away when low health (requires health system)
5. **Terrain Awareness**: Prefer defensive terrain (requires terrain system)

---

## Debug Tips

### Viewing Turn State

Add to `_end_player_turn()` and `_end_enemy_turn()`:
```gdscript
print("Current turn: ", "PLAYER" if _current_turn == Turn.PLAYER else "ENEMY")
print("Player units: ", _get_units_by_team(Unit.Team.PLAYER).size())
print("Enemy units: ", _get_units_by_team(Unit.Team.ENEMY).size())
```

Already included in the code - check console output.

### Disabling AI

Set `enable_enemy_ai = false` in GameBoard inspector to manually control enemies.

### Adjusting AI Speed

Modify delays in `GameBoard._process_enemy_turn()`:
- Initial delay: `await get_tree().create_timer(0.5).timeout`
- Between moves: `await get_tree().create_timer(0.3).timeout`

Reduce for faster gameplay, increase for better observation.

---

## Known Limitations

1. **No Combat** - Units can't attack each other (movement only)
2. **No Win Condition** - Game loops indefinitely
3. **Simple AI** - Only considers nearest target
4. **No Team Colors** - Only red tint for enemies (could be more distinct)
5. **Fixed Turn Order** - No initiative system
6. **All Units Move** - Can't skip unit's turn
7. **No Undo** - Can't take back moves

---

## File Summary

| File | Purpose | Key Changes |
|------|---------|-------------|
| Unit.gd | Base unit class | Added `Team` enum, `team` export var |
| EnemyUnit.gd | AI enemy unit | New file, AI decision logic |
| EnemyUnit.tscn | Enemy scene | New file, red-tinted sprite |
| GameBoard.gd | Game controller | Turn system, AI processing, team filtering |
| Main.tscn | Main scene | Added 2 enemy unit instances |

---

## Quick Reference

**Starting a new game**:
- Press F5 or Run button in Godot
- Player turn starts first
- Move all 3 player units to end turn

**Testing AI behaviors**:
1. Select enemy unit in scene tree
2. Change `ai_behavior` in inspector
3. Rerun game to test

**Positioning enemies**:
- Grid is 20x20 cells at 80x80 pixels
- Total map: 1600x1600 pixels
- Current enemy positions: Right side of map (x > 1100)
- Player positions: Left/center of map (x < 900)

**Manhattan Distance Calculation**:
```gdscript
distance = abs(to.x - from.x) + abs(to.y - from.y)
```
Used for both AI targeting and move range validation.

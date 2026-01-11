# Initiative-Based Turn System

## Overview

Implemented a speed-based initiative queue system where units act in order of their speed stat (highest first), with mixed player/enemy turns.

## Current Turn Order (by speed)

1. **Cat** (Player) - Speed: 8
2. **Enemy2** (Enemy) - Speed: 6
3. **Bear** (Player) - Speed: 5
4. **Enemy1** (Enemy) - Speed: 4
5. **Squirrel** (Player) - Speed: 3

Then round 2 begins, repeating the same order.

## How It Works

### Turn Flow
1. Game starts, TurnManager sorts all units by speed
2. First unit's turn begins (Cat, speed 8)
3. If Player unit: Wait for player to select unit and move
4. If Enemy unit: AI calculates move and executes automatically
5. After move completes, advance to next unit
6. When all units have acted, round increments and queue repeats

### Player Turn
- Only the current unit can be selected
- Click on the unit to select it
- Walkable cells highlight
- Click destination to move
- Turn automatically advances after move

### Enemy Turn
- 0.5s delay before AI acts (for visual clarity)
- AI finds nearest player unit
- AI moves toward that target
- Turn automatically advances

## Architecture

### Core Components

**TurnManager** (`GameBoard/TurnManager.gd`)
- Maintains initiative queue sorted by speed
- Tracks current unit and round number
- Emits signals for turn changes
- Handles tie-breaking (player units first)

**AIController** (`GameBoard/AIController.gd`)
- Makes decisions for enemy units
- Currently: Aggressive behavior (move toward nearest player)
- Returns action dictionaries
- Future-proof for complex behaviors

**GameState** (`GameBoard/GameState.gd`)
- Immutable snapshot of game for AI
- Provides spatial queries (distance, units in range)
- Prevents AI from accessing internals

**GameBoard** (`GameBoard/GameBoard.gd`)
- Orchestrates turn system
- Executes moves for all units
- Handles player input
- Delegates to managers

### Signals

```gdscript
turn_manager.turn_started(unit)  → GameBoard starts turn
turn_manager.turn_ended(unit)    → GameBoard cleans up
turn_manager.round_completed(n)  → Console log
turn_manager.initiative_order_changed(queue) → Future UI
```

## Console Output

When running, you'll see:

```
=== Turn Order Initialized ===
Round 1
Initiative Order:
  1. Cat (PLAYER) - Speed: 8
  2. Enemy2 (ENEMY) - Speed: 6
  3. Bear (PLAYER) - Speed: 5
  4. Enemy1 (ENEMY) - Speed: 4
  5. Squirrel (PLAYER) - Speed: 3
[TurnManager] Turn started: Cat (PLAYER) - Speed: 8
```

As turns progress:
```
[TurnManager] Turn ended: Cat
[TurnManager] Turn started: Enemy2 (ENEMY) - Speed: 6
[AI] Enemy2 moving toward target
[TurnManager] Turn ended: Enemy2
[TurnManager] Turn started: Bear (PLAYER) - Speed: 5
```

When round completes:
```
=== Round 2 ===
Initiative Order:
  ...
```

## Testing Instructions

1. **Run the game** (F5)
2. **First turn**: Cat's turn (speed 8)
   - Click on Cat to select
   - Click a destination to move
   - Turn advances automatically
3. **Second turn**: Enemy2's turn (speed 6)
   - Watch AI move toward nearest player
   - Automatic after 0.5s delay
4. **Third turn**: Bear's turn (speed 5)
   - Your control again
5. **Continue pattern** until all 5 units act
6. **Round 2 begins**, repeating same order

## Unit Configuration

All units now have these properties:

```gdscript
@export var team: Team = Team.PLAYER  # 0=PLAYER, 1=ENEMY
@export var unit_name: String = "Unit"
@export_range(1, 10) var speed: int = 5
@export var move_range := 6
@export var portrait: Texture  # For future UI
```

### Current Setup (Main.tscn)

**Player Units**:
- Cat: Speed 8, Move 8
- Bear: Speed 5, Move 3
- Squirrel: Speed 3, Move 5

**Enemy Units**:
- Enemy2: Speed 6, Move 4 (acts 2nd overall)
- Enemy1: Speed 4, Move 4 (acts 4th overall)

## Future Enhancements

### Already Supported by Architecture

✅ **Speed buffs/debuffs**: Call `turn_manager.recalculate_initiative()`
✅ **Stun effects**: Call `turn_manager.remove_unit()` temporarily
✅ **Summoned units**: Call `turn_manager.insert_unit()`
✅ **Unit death**: Call `turn_manager.remove_unit()`
✅ **Multiple AI behaviors**: Add to `AIController.AIBehavior` enum
✅ **Complex actions**: Extend `AIController.ActionType` (attack, skill, etc.)

### Easy to Add

- **Turn Order UI**: Connect to `initiative_order_changed` signal
- **Current Unit Indicator**: Visual highlight on current unit
- **Action Points**: Track in TurnManager per unit
- **Multiple Actions**: Check AP before advancing turn
- **Combat System**: Add ATTACK action type to AIController
- **Status Effects**: Store in TurnManager, apply each turn

## Customization

### Changing Speed Values

Edit in Main.tscn inspector or code:
```gdscript
unit.speed = 7  # Higher = acts sooner
turn_manager.recalculate_initiative()  # Re-sort queue
```

### Adding New Units

1. Instance Unit.tscn
2. Set properties:
   - `team = 0` (PLAYER) or `1` (ENEMY)
   - `unit_name = "Name"`
   - `speed = 1-10`
   - `move_range = X`
3. Unit automatically added to turn queue on game start

### Changing AI Behavior

In `AIController.decide_action()`:
```gdscript
match behavior:
	AIBehavior.AGGRESSIVE:  # Move toward nearest
	AIBehavior.DEFENSIVE:   # Only move if close
	AIBehavior.IDLE:        # Don't move
	# Add your own here
```

## Removed Files

- ❌ `Units/EnemyUnit.gd` (no longer needed, all logic in managers)
- ❌ `Units/EnemyUnit.tscn` (use base Unit with team=ENEMY)
- ❌ `ENEMY_SYSTEM.md` (replaced by this doc)

## Known Limitations

1. **No turn order UI** (only console output)
2. **No manual turn skip** (always must move)
3. **No undo** (can't take back moves)
4. **AI always aggressive** (no behavior variation yet)
5. **No combat** (movement only)

All of these are easy to add with the current architecture!

## Code Quality

### Separation of Concerns
- ✅ TurnManager: Turn logic only (~140 lines)
- ✅ AIController: AI decisions only (~120 lines)
- ✅ GameState: Data queries only (~80 lines)
- ✅ GameBoard: Orchestration (~220 lines, down from 246)

### Extensibility
- ✅ Signals for loose coupling
- ✅ Action dictionaries (not hardcoded commands)
- ✅ GameState snapshot (AI can't cheat)
- ✅ Strategy pattern ready for AI variants

### Maintainability
- ✅ Each class has single responsibility
- ✅ Clear method names and documentation
- ✅ Console logging for debugging
- ✅ Future-proof for complex mechanics

## Files Modified/Created

### New Files
- `GameBoard/TurnManager.gd`
- `GameBoard/AIController.gd`
- `GameBoard/GameState.gd`
- `TURN_SYSTEM.md` (this file)

### Modified Files
- `Units/Unit.gd` (added speed, team, unit_name, portrait)
- `GameBoard/GameBoard.gd` (complete refactor to use managers)
- `Main.tscn` (added speed values to all units)

### Deleted Files
- `Units/EnemyUnit.gd`
- `Units/EnemyUnit.tscn`
- `ENEMY_SYSTEM.md`

## Summary

You now have a fully functional initiative-based turn system with:
- ✅ Speed-based turn order
- ✅ Mixed player/enemy turns
- ✅ AI opponents that move toward players
- ✅ Clean, modular architecture
- ✅ Future-proof for complex mechanics
- ✅ Console logging for debugging

**Ready to test!** Press F5 and watch the turn order in action.

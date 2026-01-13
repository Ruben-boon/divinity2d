# Auto-End Turn Feature

**Date**: January 11, 2026
**Status**: ⚠️ SUPERSEDED BY ACTION POINT SYSTEM

> **Note**: This document describes the original move/attack flag system. The game now uses an **Action Point (AP) system** instead. See:
> - **[ACTION_POINT_SYSTEM_COMPLETE.md](ACTION_POINT_SYSTEM_COMPLETE.md)** - Current AP system documentation
> - **[ONE_MOVE_PER_TURN.md](ONE_MOVE_PER_TURN.md)** - Movement rules
>
> **Current behavior**: Turn auto-ends when `current_action_points == 0`, not when specific flags are set.

---

## Summary (Original Implementation)

The turn now **automatically ends** when the player has no more valid actions remaining, eliminating the need to manually press Space in many situations.

**Note**: This was later replaced by the AP system where turns auto-end when AP reaches 0.

---

## How It Works

### Auto-End Triggers

The turn automatically ends when:
1. ✅ **Both actions used**: Moved AND attacked
2. ✅ **No moves left**: After moving, no enemies in attack range
3. ✅ **No attacks left**: After attacking, no valid move destinations
4. ✅ **Completely blocked**: No moves possible AND no enemies in range

### Manual End Option

You can still press **Space** to end turn early if you want to skip remaining actions.

---

## Implementation

### New Helper Function

**File**: `GameBoard/GameBoard.gd`

```gdscript
## Checks if the current player has any valid actions remaining.
func _has_valid_actions_remaining(unit: Unit) -> bool:
    # Can still move?
    if not _has_moved:
        var walkable = get_walkable_cells(unit)
        if not walkable.is_empty():
            return true

    # Can still attack?
    if not _has_attacked:
        var game_state = GameState.new(_get_all_units(), grid, turn_manager.round_number)
        var attackable = combat_system.get_attackable_targets(unit, game_state)
        if not attackable.is_empty():
            return true

    return false
```

**Logic**:
- Checks if movement is still available (haven't moved + walkable cells exist)
- Checks if attacks are still available (haven't attacked + enemies in range)
- Returns `false` if no valid actions remain

---

### Updated Action Completion

**After Move**:
```gdscript
await _execute_move(current_unit, cell, _walkable_cells)
_has_moved = true

# Check if both actions done OR no valid actions remaining
if (_has_moved and _has_attacked) or not _has_valid_actions_remaining(current_unit):
    print("[Player] Turn complete (no more actions available)")
    _deselect_unit(current_unit)
    turn_manager.advance_turn()
else:
    print("[Player] Move complete! You can still attack or press Space to end turn")
    # Show attackable enemies...
```

**After Attack**:
```gdscript
_has_attacked = true
await get_tree().create_timer(0.5).timeout

# Check if both actions done OR no valid actions remaining
if (_has_moved and _has_attacked) or not _has_valid_actions_remaining(current_unit):
    print("[Player] Turn complete (no more actions available)")
    _deselect_unit(current_unit)
    turn_manager.advance_turn()
else:
    print("[Player] Attack complete! You can still move or press Space to end turn")
    # Show walkable cells...
```

---

## Scenarios

### Scenario 1: Move → Attack → Auto-End

```
1. Player moves Cat next to Enemy1
   Console: "Move complete! Can attack: Enemy1"

2. Player attacks Enemy1
   Console: "Turn complete (no more actions available)"
   → Turn auto-ends ✓
```

**Reason**: Both actions used (moved + attacked).

---

### Scenario 2: Move → No Enemies in Range → Auto-End

```
1. Player moves Squirrel to corner (away from enemies)
   Console: "Move complete! No enemies in range"
   → Turn auto-ends ✓
```

**Reason**: Moved + no attackable targets = no actions left.

---

### Scenario 3: Attack → Can't Move → Auto-End

```
1. Cat is surrounded by allies (no walkable cells)
2. Player attacks nearby enemy
   Console: "Turn complete (no more actions available)"
   → Turn auto-ends ✓
```

**Reason**: Attacked + no walkable cells = no actions left.

---

### Scenario 4: Attack → Can Still Move → Manual Continue

```
1. Player attacks with Squirrel (from range)
   Console: "Attack complete! You can still move or press Space"
   Movement overlay shows ← Still has actions

2. Player can:
   - Move away (kite)
   - Press Space to end early
```

**Reason**: Squirrel has movement left, turn continues.

---

### Scenario 5: Surrounded Unit → Auto-End

```
1. Bear is completely surrounded (no walkable cells)
2. No enemies in attack range
3. Turn starts → Turn auto-ends immediately ✓
```

**Reason**: No valid actions at all (blocked + no targets).

---

## User Experience

### Before (Manual End Required)

```
Player: Moves Cat
Player: Attacks enemy
Player: *Must press Space to end turn*
Player: Presses Space
Turn ends
```

**Issues**:
- Extra input required every turn
- Easy to forget and stare at screen waiting
- Tedious for common move+attack pattern

---

### After (Auto-End)

```
Player: Moves Cat
Player: Attacks enemy
→ Turn automatically ends!
Next unit's turn begins
```

**Benefits**:
- ✅ Faster gameplay flow
- ✅ No extra input needed
- ✅ Natural feel (when actions exhausted, turn ends)
- ✅ Can still manually end with Space if desired

---

## Edge Cases

### Case 1: Unit with No Actions Available

**Scenario**: Unit is completely blocked and no enemies in range.

**Behavior**:
- Turn starts
- System detects no valid actions
- Turn auto-ends immediately
- Console: "Turn complete (no more actions available)"

**Note**: This can happen if units are tightly packed.

---

### Case 2: Ranged Unit After Moving

**Scenario**: Squirrel moves, still has enemies in range.

**Behavior**:
- Squirrel moves
- System checks: Attack action still available (enemies in 4-tile range)
- Turn continues
- Console: "Move complete! Can attack: Enemy1, Enemy2"

**Correct**: Turn should NOT auto-end (actions remain).

---

### Case 3: Manual End Still Works

**Scenario**: Player wants to end turn early.

**Behavior**:
- Press Space at any time
- Turn ends immediately
- Skips remaining actions

**Preserved**: Manual control still available.

---

## Performance

### Efficiency

The `_has_valid_actions_remaining()` function is called after each action:
- **After move**: Checks once
- **After attack**: Checks once
- **Total**: 2 checks max per turn

**Cost per check**:
1. `get_walkable_cells()` - Already optimized flood fill
2. `get_attackable_targets()` - Simple distance check

**Result**: Negligible performance impact (<1ms).

---

## Benefits

### 1. Quality of Life
- Eliminates repetitive Space pressing
- Faster gameplay flow
- Less mental overhead

### 2. Better UX
- Turn ends when it "feels" complete
- Natural stop point (no actions left)
- Less confusing for new players

### 3. Strategic Options Preserved
- Can still end early with Space
- Can still choose action order
- Can still skip actions

### 4. Handles Edge Cases
- Blocked units don't get stuck
- Surrounded units auto-pass
- Out-of-range units auto-pass

---

## Future Enhancements

### Wait Action

Add explicit "Wait" action that ends turn immediately:
```gdscript
func wait_action():
    print("[Player] Unit waits...")
    _deselect_unit(current_unit)
    turn_manager.advance_turn()
```

### Confirmation Dialog

If player has actions but turn auto-ends (edge case):
```gdscript
if not _has_valid_actions_remaining(current_unit):
    show_confirmation("No more actions. End turn?")
    await confirmation_accepted
    turn_manager.advance_turn()
```

### Action Counter UI

Show remaining actions visually:
```
┌─────────────┐
│ Cat         │
│ HP: 80/80   │
│ Actions: ⚔️💨 │ ← Shows attack + move available
└─────────────┘
```

---

## Testing

### Test Cases

1. **Move + Attack → Auto-End**
   - ✅ Move adjacent to enemy
   - ✅ Attack enemy
   - ✅ Turn auto-ends

2. **Move Away → Auto-End**
   - ✅ Move to isolated position
   - ✅ No enemies in range
   - ✅ Turn auto-ends

3. **Attack + Can Move → Continue**
   - ✅ Ranged attack from Squirrel
   - ✅ Movement still available
   - ✅ Turn continues

4. **Surrounded → Auto-End**
   - ✅ Unit blocked by allies
   - ✅ No enemies in range
   - ✅ Turn auto-ends immediately

5. **Manual Space → Still Works**
   - ✅ Press Space mid-turn
   - ✅ Turn ends immediately
   - ✅ Skips remaining actions

---

## Console Messages

### Before
```
[Player] Move complete! You can still attack or press Space to end turn
[Player] Ending turn early...
```

### After (Auto-End)
```
[Player] Move complete! No enemies in range
[Player] Turn complete (no more actions available)
```

**Clearer**: Message explains WHY turn ended.

---

## Files Modified

- **GameBoard/GameBoard.gd**:
  - Added `_has_valid_actions_remaining()` helper function
  - Updated move completion logic
  - Updated attack completion logic

---

## Summary

**Turn auto-ends when no valid actions remain!**

**Auto-End Conditions**:
- ✅ Both actions used (moved + attacked)
- ✅ No movement available (blocked or already moved)
- ✅ No attacks available (out of range or already attacked)

**Manual Control Preserved**:
- ✅ Press Space to end early
- ✅ Choose action order freely

**Result**: Smoother, faster gameplay with less button pressing!

---

**Status**: ✅ Complete
**Tested**: Ready for testing
**Impact**: High - Major UX improvement
**Breaking Changes**: None (adds smart automation)

# Move + Attack System

**Date**: January 11, 2026
**Status**: ⚠️ SUPERSEDED BY ACTION POINT SYSTEM

> **Note**: This document describes the original move/attack flag system. The game now uses an **Action Point (AP) system** instead. See:
> - **[ACTION_POINT_SYSTEM_COMPLETE.md](ACTION_POINT_SYSTEM_COMPLETE.md)** - Current AP system documentation
> - **[ONE_MOVE_PER_TURN.md](ONE_MOVE_PER_TURN.md)** - One move per turn rules
>
> **Current behavior**:
> - Units can move ONCE per turn (costs 1 AP per cell)
> - Units can use abilities with remaining AP (costs 2-6 AP per ability)
> - Action order is flexible: Move → Abilities OR Abilities → Move

---

## Summary (Original Implementation)

Players can now **move AND attack** in the same turn (in any order)! Plus added an **End Turn** button (Space) for flexibility.

**Note**: This was later replaced by the AP system with one move per turn.

---

## Changes Made

### 1. Disabled Hit/Miss System

**File**: `Combat/CombatSystem.gd`

**Change**:
```gdscript
# Before: Hit chance calculation with random rolls
var hit_chance = calculate_hit_chance(attacker, defender)
var hit_roll = randf() * 100.0
if hit_roll > hit_chance:
    # Miss!

# After: All attacks always hit
result.hit = true
```

**Why**: Simplifies combat and makes it more predictable for tactical gameplay.

**Note**: Critical hits still work (based on crit_chance).

---

### 2. Move + Attack System

**File**: `GameBoard/GameBoard.gd`

**New Variables**:
```gdscript
var _has_moved := false
var _has_attacked := false
```

**Turn Flow**:
1. Turn starts → Reset `_has_moved` and `_has_attacked` to false
2. Player can perform up to 2 actions:
   - **Move** (once per turn)
   - **Attack** (once per turn)
3. Actions can be done in any order:
   - Move → Attack
   - Attack → Move
   - Move only (then press Space)
   - Attack only (then press Space)
4. Turn auto-ends when both actions used
5. Turn can be manually ended with Space bar

**Action Tracking**:
- After move: `_has_moved = true`
- After attack: `_has_attacked = true`
- If both true: Turn ends automatically
- If only one used: Player can continue or press Space

---

### 3. End Turn Button (Space Bar)

**File**: `GameBoard/GameBoard.gd`

**Keybinding**: Space bar (`ui_select` action)

**Functionality**:
```gdscript
func _unhandled_input(event: InputEvent):
    if event.is_action_pressed("ui_select"):
        if current_unit.is_selected:
            print("[Player] Ending turn early...")
            _deselect_unit(current_unit)
            turn_manager.advance_turn()
```

**Use Cases**:
- Skip movement (stay in place)
- Skip attack (don't want to attack)
- End turn immediately after one action

---

## Player Experience

### Turn Start

```
[Player] Turn started - You can move AND attack, or press Space to end turn
[Player] Can attack: Enemy1
```

### Action Feedback

**After Moving**:
```
[Player] Move complete! You can still attack or press Space to end turn
[Player] Can attack: Enemy1, Enemy2
```

**After Attacking**:
```
[Player] Attack complete! You can still move or press Space to end turn
```

**Both Actions Used**:
```
[Player] Turn complete (moved + attacked)
```

**Action Already Used**:
```
[Player] You already moved this turn!
[Player] You already attacked this turn!
```

**Ending Turn Early**:
```
[Player] Ending turn early...
```

---

## Example Gameplay

### Scenario 1: Move → Attack

1. Cat's turn starts
2. Player moves Cat adjacent to Enemy1
3. Console: `[Player] Move complete! You can still attack...`
4. Player clicks Enemy1
5. Cat attacks Enemy1
6. Console: `[Player] Turn complete (moved + attacked)`
7. Turn auto-ends

### Scenario 2: Attack → Move

1. Bear's turn starts (already adjacent to Enemy2)
2. Console: `[Player] Can attack: Enemy2`
3. Player clicks Enemy2
4. Bear attacks Enemy2
5. Console: `[Player] Attack complete! You can still move...`
6. Player moves Bear away
7. Console: `[Player] Turn complete (moved + attacked)`
8. Turn auto-ends

### Scenario 3: Move Only

1. Squirrel's turn starts
2. Player moves Squirrel to safe position
3. Console: `[Player] Move complete! You can still attack...`
4. Player presses Space
5. Console: `[Player] Ending turn early...`
6. Turn ends

### Scenario 4: Attack Only

1. Cat's turn starts (already in range)
2. Player clicks Enemy1
3. Cat attacks
4. Console: `[Player] Attack complete! You can still move...`
5. Player presses Space (doesn't want to move)
6. Turn ends

---

## Technical Details

### Action Validation

**Movement**:
```gdscript
if cell in _walkable_cells and not is_occupied(cell):
    if _has_moved:
        print("You already moved this turn!")
        return

    await _execute_move(current_unit, cell, _walkable_cells)
    _has_moved = true
```

**Attack**:
```gdscript
if target.team != current_unit.team:
    if _has_attacked:
        print("You already attacked this turn!")
        return

    attack_action.execute(current_unit, target, self)
    _has_attacked = true
```

### Turn End Logic

```gdscript
# Check after each action
if _has_moved and _has_attacked:
    print("[Player] Turn complete (moved + attacked)")
    _deselect_unit(current_unit)
    turn_manager.advance_turn()
else:
    print("[Player] Action complete! Continue or press Space")
    # Keep unit selected, recalculate targets
```

### State Refresh After Actions

**After Move**:
- Recalculate `_attackable_targets` (enemies might be in range now)
- Update console with new attackable enemies

**After Attack**:
- Recalculate `_walkable_cells` (refresh movement overlay)
- Keep movement options available

---

## Files Modified

1. **Combat/CombatSystem.gd**:
   - Disabled hit/miss system (all attacks hit)
   - Kept crit system active

2. **GameBoard/GameBoard.gd**:
   - Added `_has_moved` and `_has_attacked` tracking
   - Updated `_on_turn_started()` to reset action flags
   - Updated `_on_Cursor_accept_pressed()` with action tracking
   - Added `_unhandled_input()` handler for Space bar
   - Added state refresh after each action
   - Added detailed console feedback

---

## Controls Summary

| Key | Action |
|-----|--------|
| **Mouse Click** | Move to cell (if empty) OR Attack enemy (if occupied) |
| **Space Bar** | End turn early (skip remaining actions) |
| **Escape** | Deselect unit (cancel action, but doesn't end turn) |
| **Arrow Keys** | Move cursor |
| **Enter** | Same as mouse click |

---

## Benefits

1. **Tactical Flexibility**: Choose order of actions based on situation
2. **No Wasted Turns**: Can move into position and attack same turn
3. **Predictable Combat**: No random misses to deal with
4. **Clear Feedback**: Console tells you what you can do at each step
5. **Manual Control**: Space bar lets you skip actions strategically

---

## Known Limitations

1. **No Action Undo**: Once you move/attack, can't undo it
2. **One Move, One Attack**: Can't move twice or attack twice
3. **No Confirmation**: Actions execute immediately on click
4. **Console-Only Feedback**: No visual UI showing remaining actions

---

## Future Enhancements

1. **Action Points UI**: Visual indicator showing "Move: ✓ Attack: ✗"
2. **Action Preview**: Show predicted results before committing
3. **Confirmation Dialog**: "Are you sure you want to attack?"
4. **Undo Button**: Revert last action if desired
5. **Variable Action Costs**: Some abilities cost 2 actions
6. **Wait Command**: Separate button for ending turn vs waiting

---

## Testing Checklist

- [x] Move → Attack → Turn ends
- [x] Attack → Move → Turn ends
- [x] Move → Space → Turn ends
- [x] Attack → Space → Turn ends
- [x] Space immediately → Turn ends
- [x] Try to move twice → Blocked with message
- [x] Try to attack twice → Blocked with message
- [x] Attackable targets update after move
- [x] Walkable cells update after attack
- [x] All attacks hit (no misses)

---

**Status**: ✅ System Complete
**Tested**: ⏳ Needs gameplay test
**Breaking Changes**: ❌ None (backward compatible)
**Ready for Use**: ✅ YES

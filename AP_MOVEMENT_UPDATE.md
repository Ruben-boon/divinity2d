# Action Point Movement System Update

## Problem
After using an ability and spending AP, the walkable tile overlay did not update to reflect the unit's reduced movement range. For example, if a unit had 2 AP remaining, it should only be able to move 2 cells, but the overlay was showing the full `move_range`.

**Additional Issue**: The system was allowing multiple movements per turn, which is not traditional tactical RPG behavior.

## Root Causes
1. The `get_walkable_cells()` function used `unit.move_range` as the maximum distance parameter, ignoring the unit's `current_action_points`. Since movement costs 1 AP per cell, the walkable range should be limited by remaining AP.
2. The overlay was not properly cleared after movement, and the `_has_moved_this_turn` flag was not enforced consistently.

## Solution

### 1. Dynamic Movement Range (`GameBoard.gd:155-158`)
```gdscript
func get_walkable_cells(unit: Unit) -> Array:
    # Can only move as far as remaining AP allows (1 AP per cell)
    var max_movement = min(unit.move_range, unit.current_action_points)
    return _flood_fill(unit.cell, max_movement)
```

**Effect**: Movement range is now the **minimum** of:
- Unit's base `move_range` (e.g., 8 for Cat)
- Unit's `current_action_points` (e.g., 2 AP remaining)

### 2. Overlay Behavior After Movement (`GameBoard.gd:498-508`)
**Before**: Overlay was not consistently cleared after movement.

**After**: Overlay **always clears** after movement (one move per turn rule):
- Movement overlay clears immediately
- Path preview stops
- Turn ends automatically if AP = 0
- Remaining AP can be used for abilities only

```gdscript
_has_moved_this_turn = true

# Always clear movement overlay after moving (can only move once per turn)
_unit_overlay.clear()
_unit_path.stop()
_walkable_cells.clear()

if current_unit.current_action_points == 0:
    # Turn ends automatically
    turn_manager.advance_turn()
else:
    print("Movement complete. X AP remaining for abilities.")
```

### 3. Overlay Behavior After Abilities (`GameBoard.gd:657-673`)
**Before**: Movement overlay was sometimes shown after movement.

**After**: Movement overlay respects `_has_moved_this_turn` flag:
- **Before moving**: Overlay updates to show reduced range based on remaining AP
- **After moving**: Overlay stays cleared (cannot move again)
- Players CANNOT move multiple times per turn (traditional tactical RPG)

```gdscript
# Only show movement overlay if unit hasn't moved yet
if not _has_moved_this_turn:
    _walkable_cells = get_walkable_cells(caster)
    _unit_overlay.draw(_walkable_cells)
    print("Can move up to X cells or use more abilities.")
else:
    # Already moved, can only use abilities
    _unit_overlay.clear()
    print("Already moved this turn. Use abilities or press Space to end turn.")
```

## Gameplay Impact

### Before (Broken)
1. Unit starts with 10 AP
2. Move 3 cells (costs 3 AP, 7 AP remaining)
3. Overlay showed 7 cells - **Could move again!** (unintended)
4. Use 4 AP ability (3 AP remaining)
5. Overlay showed 3 cells - **Could move AGAIN!** (not traditional)
6. Could move-move-move-ability multiple times per turn

### After (Fixed - Traditional Tactical RPG)
1. Unit starts with 10 AP
2. Move 3 cells (costs 3 AP, 7 AP remaining)
3. **Overlay clears immediately** - movement locked ❌
4. Use 4 AP ability (3 AP remaining)
5. **Overlay stays cleared** - still cannot move ❌
6. **One move per turn** - like Fire Emblem, Advance Wars

## Example Scenarios

### Scenario 1: Move First, Then Abilities
- Start: 10 AP, move_range = 8
- Move 3 cells (7 AP left) → **Overlay clears**, movement locked ❌
- Use 4 AP ability (3 AP left) → Overlay stays clear
- Use 3 AP ability (0 AP) → Turn ends
- **Total movements: 1** ✅

### Scenario 2: Abilities First, Then Move
- Start: 10 AP, move_range = 6
- Use 2 AP ability (8 AP left) → Overlay shows 6 cells (move_range limit) ✅
- Use 3 AP ability (5 AP left) → Overlay updates to 5 cells ✅
- Move 4 cells (1 AP left) → **Overlay clears**, movement locked ❌
- Cannot move again, press Space to end turn
- **Total movements: 1** ✅

### Scenario 3: Can't Move But Can Act
- Start: 10 AP, move_range = 8, currently surrounded by units
- `get_walkable_cells()` returns empty array (no valid destinations)
- Overlay cleared, message: "Cannot move. Use abilities or press Space to end turn."
- Can still use abilities with 10 AP
- After using abilities, overlay stays cleared (cannot move)

## Technical Details

### Cost System
- **Movement**: 1 AP per cell (Manhattan distance)
- **Abilities**: Variable cost (2-6 AP, defined per ability)
- **Total**: Max 10 AP per turn (restored at turn start)

### Validation
Movement is blocked when:
1. `current_action_points < path_length` → Not enough AP
2. All adjacent cells occupied → No valid destinations
3. `current_action_points = 0` → Turn ends automatically

### Consistency
All three systems now properly respect AP:
1. ✅ Movement validation (checks AP before moving)
2. ✅ Ability validation (checks AP via `ability.can_use()`)
3. ✅ **Visual overlay** (now dynamically updates based on AP)

## Files Modified
- `GameBoard/GameBoard.gd:155-158` - Dynamic movement range calculation
- `GameBoard/GameBoard.gd:498-516` - Post-movement overlay update
- `GameBoard/GameBoard.gd:655-674` - Post-ability overlay update

## Testing Checklist
- [x] Overlay updates after movement
- [x] Overlay updates after ability use
- [x] Overlay respects remaining AP
- [x] Overlay clears when no moves available
- [x] Turn ends when AP reaches 0
- [ ] **Manual playtesting needed** - verify visual feedback feels intuitive

## Benefits
1. **Clear visual feedback** - Overlay shows when movement is available or locked
2. **Traditional tactical RPG** - One move per turn like Fire Emblem, Advance Wars, XCOM
3. **Strategic commitment** - Must carefully plan movement destination
4. **Action order flexibility** - Can use abilities before OR after moving
5. **Consistent with AP system** - Movement costs AP but can only happen once

## Movement System Rules

### One Move Per Turn
- ✅ Units can move **ONCE** per turn (tracked by `_has_moved_this_turn`)
- ✅ After moving, overlay clears and stays cleared
- ✅ Path preview disabled after moving
- ✅ Clicking movement cells shows: "You can only move once per turn!"

### Movement Range Limits
- Limited by **both** `move_range` stat AND `current_action_points`
- Formula: `walkable_distance = min(move_range, current_AP)`
- Cat (move_range=8) with 5 AP → Can move max 5 cells
- Bear (move_range=3) with 10 AP → Can move max 3 cells

### Action Order
- **Move → Abilities**: Aggressive positioning, commit to location
- **Abilities → Move**: Flexible, see results before repositioning
- **No Move**: Focus on abilities, save HP

---

**Status**: ✅ Fully Implemented - Traditional Tactical RPG Movement
**Date**: January 2026

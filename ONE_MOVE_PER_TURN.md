# One Move Per Turn System

## Overview
Implemented **traditional tactical RPG movement rules** where units can only move **ONCE per turn**, similar to Fire Emblem, Advance Wars, and XCOM.

## Rules

### Movement Restriction
- ✅ Unit can move **once per turn** (tracked by `_has_moved_this_turn` flag)
- ✅ After moving, overlay clears and movement is locked
- ✅ Remaining AP can still be used for abilities
- ❌ Cannot move again until next turn

### Action Order Options

**Option 1: Move → Abilities**
1. Move 3 cells (costs 3 AP, 7 AP remaining)
2. Use 4 AP ability (3 AP remaining)
3. Use 3 AP ability (0 AP, turn ends)

**Option 2: Abilities → Move**
1. Use 2 AP ability (8 AP remaining)
2. Use 3 AP ability (5 AP remaining)
3. Move 5 cells (0 AP, turn ends)

**Option 3: Abilities only (no movement)**
1. Use 4 AP ability (6 AP remaining)
2. Use 3 AP ability (3 AP remaining)
3. Use 2 AP ability (1 AP remaining)
4. Press Space to end turn

## Implementation

### 1. Movement Overlay Logic (`GameBoard.gd:498-508`)
```gdscript
_has_moved_this_turn = true

# Always clear movement overlay after moving
_unit_overlay.clear()
_unit_path.stop()
_walkable_cells.clear()

if current_unit.current_action_points == 0:
    # Turn ends automatically
    turn_manager.advance_turn()
else:
    # Can still use abilities with remaining AP
    print("Movement complete. X AP remaining for abilities.")
```

### 2. Post-Ability Overlay Logic (`GameBoard.gd:657-673`)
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

### 3. Movement Input Validation (`GameBoard.gd:458-461`)
```gdscript
if _has_moved_this_turn:
    print("[Player] You can only move once per turn!")
    return
```

### 4. Path Preview Prevention (`GameBoard.gd:521-523`)
```gdscript
if current_unit and current_unit.is_selected:
    # Only show path preview if unit hasn't moved yet
    if not _has_moved_this_turn:
        _unit_path.draw(current_unit.cell, new_cell)
```

## Visual Feedback

### Before Movement
- ✅ Green overlay shows walkable cells (limited by `min(move_range, current_AP)`)
- ✅ Path preview shows route when hovering
- ✅ Can click any walkable cell to move

### After Movement
- ✅ Overlay **clears immediately**
- ✅ Path preview **disabled**
- ✅ Clicking walkable cells shows message: "You can only move once per turn!"
- ✅ Abilities still usable with remaining AP

### After Using Ability (Before Movement)
- ✅ Overlay **updates** to show reduced movement range
- ✅ Path preview still works
- ✅ Can still move with remaining AP

### After Using Ability (After Movement)
- ✅ Overlay **stays cleared**
- ✅ No path preview
- ✅ Can use more abilities but cannot move

## Turn Flow Examples

### Example 1: Move First, Then Abilities
```
Start Turn: 10 AP
├─ Move 3 cells → 7 AP left, overlay CLEARS
├─ Use 4 AP ability → 3 AP left, overlay STAYS CLEAR
└─ Use 3 AP ability → 0 AP, turn ends
```

### Example 2: Ability First, Then Move
```
Start Turn: 10 AP
├─ Use 2 AP ability → 8 AP left, overlay shows 8 cells (or move_range if lower)
├─ Use 3 AP ability → 5 AP left, overlay updates to 5 cells
├─ Move 4 cells → 1 AP left, overlay CLEARS
└─ Press Space to end turn
```

### Example 3: No Movement
```
Start Turn: 10 AP
├─ Use 5 AP ability → 5 AP left, overlay shows 5 cells (or move_range if lower)
├─ Decide not to move
├─ Use 3 AP ability → 2 AP left, overlay updates to 2 cells
└─ Press Space to end turn
```

### Example 4: Move to 0 AP (Auto-End)
```
Start Turn: 10 AP
├─ Move 10 cells → 0 AP left, overlay CLEARS
└─ Turn ends automatically (no AP for abilities)
```

## Design Benefits

### 1. Strategic Positioning
- Must commit to movement decisions
- Cannot "test" a position and move back
- Rewards good positioning and planning

### 2. Tactical Depth
- **Move → Attack**: Aggressive positioning, risk enemy counterattacks
- **Attack → Move**: Use abilities from safety, then reposition
- **No Move**: Save HP, focus on abilities

### 3. Traditional Feel
- Familiar to tactical RPG players
- Clear rules: one move, then abilities
- No confusion about "how many times can I move?"

### 4. AP Economy
- Movement and abilities share same resource pool
- Deep movement = fewer abilities
- Short movement = more ability usage
- Strategic choice every turn

## Comparison: One Move vs Multiple Moves

### One Move Per Turn (Current) ✅
- **Pros**: Strategic commitment, clear rules, traditional feel
- **Cons**: Less flexible, cannot adjust positioning mid-turn
- **Games**: Fire Emblem, Advance Wars, Into the Breach

### Multiple Moves Per Turn (Alternative)
- **Pros**: More flexible, can reposition dynamically
- **Cons**: More complex UI, less strategic commitment
- **Games**: Divinity: Original Sin, some modern tactics games

## Technical Notes

### Flag Management
- `_has_moved_this_turn` is set to `true` after movement completes
- Reset to `false` at start of each turn (`_on_turn_started()`)
- Used to gate movement input, overlay display, and path preview

### AP vs Movement Lock
- AP limits **how far** you can move (1 AP per cell)
- `_has_moved_this_turn` limits **how many times** you can move (once)
- Both systems work together for complete movement control

### Edge Cases
- **0 AP**: Turn ends automatically after moving
- **Movement failed**: Flag not set, AP refunded, can try again
- **Died during move**: Turn ends immediately
- **Surrounded**: Can't move, overlay clear, abilities still work

---

**Status**: ✅ Implemented - Traditional Tactical RPG Movement
**Date**: January 2026

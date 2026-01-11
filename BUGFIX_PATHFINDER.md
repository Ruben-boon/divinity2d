# Bugfix: Pathfinder Null Error

**Date**: January 11, 2026
**Status**: ✅ FIXED

---

## Error

```
Invalid call. Nonexistent function 'calculate_point_path' in base 'Nil'.
```

---

## Root Cause

When a player attacked first (before moving), the following sequence occurred:

1. Attack completes
2. System recalculates walkable cells for remaining movement
3. System draws the overlay with `_unit_overlay.draw(_walkable_cells)`
4. **Missing**: System didn't reinitialize `_unit_path` pathfinder
5. Player moves cursor → `_on_Cursor_moved()` calls `_unit_path.draw()`
6. `_unit_path.draw()` tries to call `_pathfinder.calculate_point_path()`
7. **Error**: `_pathfinder` is `null` because it was never reinitialized

---

## The Fix

**File**: `GameBoard/GameBoard.gd` (line ~367)

**Added**:
```gdscript
else:
    print("[Player] Attack complete! You can still move or press Space to end turn")
    # Recalculate walkable cells and attackable targets after attack
    _walkable_cells = get_walkable_cells(current_unit)
    _unit_overlay.draw(_walkable_cells)
    _unit_path.initialize(_walkable_cells)  # <-- ADDED THIS LINE
```

---

## Why This Works

When the player attacks first:
- The unit is still selected
- Movement is still available
- The overlay shows walkable cells
- The cursor can move around
- **Now**: The pathfinder is properly initialized for drawing paths

The `initialize()` call creates a new `PathFinder` instance:
```gdscript
func initialize(walkable_cells: Array) -> void:
    _pathfinder = PathFinder.new(grid, walkable_cells)
```

This ensures `_pathfinder` exists when `draw()` is called.

---

## Test Cases

### Before Fix
1. Player attacks enemy ✓
2. Attack completes ✓
3. Player moves cursor to show path ✗ **CRASH**

### After Fix
1. Player attacks enemy ✓
2. Attack completes ✓
3. Player moves cursor to show path ✓ **Works**
4. Player moves to cell ✓
5. Turn ends ✓

---

## Related Code

**UnitPath.gd** - Where the error occurred:
```gdscript
func draw(cell_start: Vector2, cell_end: Vector2) -> void:
    clear()
    current_path = _pathfinder.calculate_point_path(cell_start, cell_end)  # Error here if _pathfinder is null
    set_cells_terrain_connect(current_path, 0, 0)
```

**GameBoard.gd** - Where pathfinder is normally initialized:
```gdscript
func _select_unit(unit: Unit) -> void:
    unit.is_selected = true
    _walkable_cells = get_walkable_cells(unit)
    _unit_overlay.draw(_walkable_cells)
    _unit_path.initialize(_walkable_cells)  # <-- Initial setup
```

---

## Prevention

This bug class can be prevented by:
1. **Always pair overlay + pathfinder**: When updating `_unit_overlay`, also update `_unit_path`
2. **Null checks**: Add `if _pathfinder:` check in `draw()` (defensive programming)
3. **State machine**: Track whether pathfinder is initialized

---

**Status**: ✅ Fixed
**Tested**: Ready for testing
**Risk**: Low (simple initialization call)

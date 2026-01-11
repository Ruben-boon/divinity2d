# Bugfix: Space Key Conflict

**Date**: January 11, 2026
**Status**: ✅ FIXED

---

## Error Symptoms

When pressing Space to end turn:
1. Multiple "You already moved this turn!" messages appeared
2. The cursor accept handler was also triggered
3. The action was processed multiple times

---

## Root Cause

**Input Action Conflict**:
- Space bar is mapped to BOTH `ui_select` AND `ui_accept` by default in Godot
- GameBoard was listening for `ui_select`
- Cursor was listening for `ui_accept`
- Both handlers fired when Space was pressed
- The event wasn't marked as handled, so it propagated through multiple systems

**Echo Events**:
- Key repeat events (`echo = true`) were also triggering the handler
- Caused multiple firings if Space was held for even a moment

---

## The Fix

**File**: `GameBoard/GameBoard.gd`

**Before**:
```gdscript
if event.is_action_pressed("ui_select"):
    if current_unit.is_selected:
        print("[Player] Ending turn early...")
        _deselect_unit(current_unit)
        turn_manager.advance_turn()
```

**After**:
```gdscript
# End turn (Space bar) - Check for Space key directly to avoid conflicts
if current_unit and current_unit.team == Unit.Team.PLAYER:
    if event is InputEventKey and event.pressed and event.keycode == KEY_SPACE and not event.echo:
        if current_unit.is_selected:
            print("[Player] Ending turn early...")
            _deselect_unit(current_unit)
            turn_manager.advance_turn()
            get_viewport().set_input_as_handled()
            return
```

---

## Key Changes

1. **Direct Key Check**: `event.keycode == KEY_SPACE`
   - Avoids Godot's action mapping conflicts
   - Only fires for Space, not other keys mapped to same action

2. **Echo Prevention**: `not event.echo`
   - Prevents multiple firings when key is held
   - Only fires once per press

3. **Input Handled**: `get_viewport().set_input_as_handled()`
   - Marks event as processed
   - Prevents propagation to other handlers (Cursor)

4. **Type Check**: `event is InputEventKey`
   - Ensures we're only processing keyboard events
   - Prevents conflicts with gamepad/mouse inputs

---

## Why This Works

### Input Propagation Flow

**Before (Broken)**:
1. Player presses Space
2. Godot sends `InputEventKey` with Space
3. GameBoard's `_unhandled_input` fires: "ui_select" detected
4. **Event NOT marked as handled**
5. Event propagates to Cursor
6. Cursor's `_unhandled_input` fires: "ui_accept" detected (Space is also ui_accept)
7. Cursor emits `accept_pressed` signal
8. GameBoard's `_on_Cursor_accept_pressed` fires
9. Tries to move/attack at current cursor position
10. "You already moved this turn!" (if moved already)

**After (Fixed)**:
1. Player presses Space
2. Godot sends `InputEventKey` with Space
3. GameBoard checks: `keycode == KEY_SPACE` ✓
4. GameBoard checks: `not event.echo` ✓
5. End turn logic executes
6. **Event marked as handled** via `set_input_as_handled()`
7. Event propagation stops
8. Cursor never sees the event
9. Clean turn end, no spam

---

## Alternative Solutions Considered

### Option 1: Custom Input Action
Create a new input action `end_turn` mapped only to Space.

**Pros**: Clean action-based approach
**Cons**: Requires modifying project.godot, more setup

### Option 2: Process Mode Override
Use `_input()` instead of `_unhandled_input()` with higher priority.

**Pros**: Guaranteed first processing
**Cons**: Overrides all input, conflicts with UI

### Option 3: Event Filtering in Cursor
Check if Space was pressed and ignore it in Cursor.

**Pros**: Fixes at source
**Cons**: Requires Cursor to know about GameBoard logic (tight coupling)

### **Option 4: Direct Key Check** ✅ CHOSEN
Check `KEY_SPACE` directly and mark as handled.

**Pros**:
- Simple, no project config changes
- Self-contained fix
- Explicit control over Space key behavior
- No coupling between systems

**Cons**:
- Less flexible (hardcoded key)
- Not rebindable by player (yet)

---

## Testing

### Test Case 1: Space to End Turn
1. Start player turn
2. Press Space once
3. ✅ Expected: "Ending turn early..." printed once
4. ✅ Expected: Turn advances to next unit
5. ✅ Expected: No "already moved" errors

### Test Case 2: Space After Move
1. Start player turn
2. Move unit
3. Press Space
4. ✅ Expected: Turn ends cleanly

### Test Case 3: Space After Attack
1. Start player turn
2. Attack enemy
3. Press Space
4. ✅ Expected: Turn ends cleanly

### Test Case 4: Hold Space
1. Start player turn
2. Hold Space key for 2 seconds
3. ✅ Expected: Turn ends once, no repeat
4. ✅ Expected: Echo events ignored

---

## Future Improvements

1. **Custom Input Action**: Add `end_turn` action to project.godot
2. **Rebindable Controls**: Let player configure end turn key
3. **UI Button**: Add visual "End Turn" button for mouse users
4. **Confirmation**: Ask "End turn?" if no actions taken
5. **Hotkey Display**: Show "Press Space to end turn" in UI

---

**Status**: ✅ Fixed
**Tested**: Ready for testing
**Impact**: Critical fix for playability

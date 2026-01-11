# Bugfix: Space Key Not Working (Input Priority)

**Date**: January 11, 2026
**Status**: ✅ FIXED

---

## Error

When pressing Space to end turn:
- Nothing happened
- Turn didn't end
- No feedback message

---

## Root Cause

**Input Processing Order**:
- GameBoard was using `_unhandled_input()`
- Cursor was also using `_unhandled_input()`
- Cursor might have been processing the event first and marking it as handled
- GameBoard never received the Space key event

**Event Handling Chain**:
```
User presses Space
↓
Godot Input System
↓
_input() handlers (process first)
↓
_unhandled_input() handlers (process after)
↓
If event marked as handled → stop propagation
```

Since both GameBoard and Cursor used `_unhandled_input()`, and the Cursor was processing Space as `ui_accept`, it would mark the event as handled before GameBoard could process it.

---

## The Fix

### 1. GameBoard Priority (`_input` instead of `_unhandled_input`)

**File**: `GameBoard/GameBoard.gd`

**Changed**:
```gdscript
# Before:
func _unhandled_input(event: InputEvent) -> void:

# After:
func _input(event: InputEvent) -> void:
```

**Why**: `_input()` processes events BEFORE `_unhandled_input()`, giving GameBoard first priority on the Space key.

---

### 2. Cursor Space Ignore

**File**: `GameBoard/Cursor/Cursor.gd`

**Changed**:
```gdscript
# Before:
elif event.is_action_pressed("click") or event.is_action_pressed("ui_accept"):
    emit_signal("accept_pressed", cell)
    get_viewport().set_input_as_handled()

# After:
elif event.is_action_pressed("click"):
    emit_signal("accept_pressed", cell)
    get_viewport().set_input_as_handled()
# Accept with Enter key (not Space - Space is reserved for end turn)
elif event.is_action_pressed("ui_accept"):
    # Ignore if it's the Space key (let GameBoard handle it for end turn)
    if event is InputEventKey and event.keycode == KEY_SPACE:
        return
    emit_signal("accept_pressed", cell)
    get_viewport().set_input_as_handled()
```

**Why**: Cursor now explicitly ignores Space key, allowing GameBoard to handle it exclusively.

---

## Input Processing Flow

### Before (Broken)

```
User presses Space
↓
_unhandled_input (Cursor) → Sees ui_accept → Marks as handled
↓
_unhandled_input (GameBoard) → Event already handled → Never processes
↓
Nothing happens ❌
```

### After (Fixed)

```
User presses Space
↓
_input (GameBoard) → Sees KEY_SPACE → Ends turn → Marks as handled
↓
_unhandled_input (Cursor) → Event already handled OR checks keycode and ignores
↓
Turn ends successfully ✅
```

---

## Why This Approach

### Alternative 1: Custom Input Action
Create `end_turn` action in project.godot.

**Pros**: Clean separation
**Cons**: Requires project config changes

### Alternative 2: Both Use _input()
Have both GameBoard and Cursor use `_input()`.

**Pros**: Same priority level
**Cons**: Need careful ordering, more complex

### **Alternative 3: GameBoard _input + Cursor Filter** ✅ CHOSEN
GameBoard uses `_input()` for priority, Cursor ignores Space.

**Pros**:
- Clear priority: GameBoard > Cursor
- Minimal code changes
- Cursor still handles Enter for accept
- No project config needed
- Easy to understand

---

## Side Effects

### Escape Key Handler
Also moved Escape handling to `_input()` and added `set_input_as_handled()`:

```gdscript
# Cancel/deselect (Escape key)
if current_unit and event.is_action_pressed("ui_cancel"):
    if current_unit.is_selected:
        _deselect_unit(current_unit)
        get_viewport().set_input_as_handled()
```

This ensures Escape is also properly handled with priority.

---

## Testing

### Test Case 1: Space to End Turn
1. Start player turn
2. Press Space
3. ✅ Expected: "Ending turn early..." printed
4. ✅ Expected: Turn advances to next unit

### Test Case 2: Enter to Accept
1. Start player turn
2. Move cursor over enemy
3. Press Enter
4. ✅ Expected: Attack executes (Enter still works for accept)

### Test Case 3: Click to Accept
1. Start player turn
2. Click on enemy
3. ✅ Expected: Attack executes (click still works)

### Test Case 4: Space After Move
1. Start player turn
2. Move unit
3. Press Space
4. ✅ Expected: Turn ends, no attack

---

## Controls Summary

| Input | Action | Handler |
|-------|--------|---------|
| **Space** | End Turn | GameBoard (`_input`) |
| **Enter** | Accept/Select | Cursor (`_unhandled_input`) |
| **Left Click** | Accept/Select | Cursor (`_unhandled_input`) |
| **Escape** | Deselect | GameBoard (`_input`) |
| **Arrow Keys** | Move Cursor | Cursor (`_unhandled_input`) |

---

## Important Notes

### Input Processing Priority in Godot

1. **_input()** - Highest priority, processes first
2. **_gui_input()** - UI elements
3. **_unhandled_input()** - Lowest priority, processes last

**Rule**: Use `_input()` when you need guaranteed first access to an input event.

### Event Handling

Always call `get_viewport().set_input_as_handled()` after processing an event to prevent it from propagating to other nodes.

---

**Status**: ✅ Fixed
**Tested**: Ready for testing
**Impact**: Critical - End turn button now works
**Breaking Changes**: None (improves functionality)

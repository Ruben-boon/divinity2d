# Character Death System

**Date**: January 2026
**Status**: ✅ COMPLETE

---

## Overview

Units now properly die when their health reaches 0. Dead units are removed from the turn order, no longer take turns, but their sprites remain visible on screen (grayed out) for visual feedback. Death animations will be added later.

---

## How It Works

### Death Trigger
When a unit's `current_health` reaches 0:
1. `Unit.take_damage()` calls `Unit.die(killer)`
2. `Unit.die()` emits `EventBus.unit_died` signal
3. Game systems respond to the death signal

### Death Flow

```
Unit.current_health = 0
└─> Unit.die(killer)
    └─> EventBus.unit_died.emit(unit, killer)
        ├─> GameBoard._on_unit_died()
        │   ├─> TurnManager.remove_unit() → Removes from turn queue
        │   ├─> _apply_death_visual() → Gray out sprite
        │   └─> _units.erase(cell) → Remove from spatial index
        │
        ├─> TurnOrderUI updates automatically (via initiative_order_changed signal)
        │
        ├─> UnitPortrait._on_unit_died()
        │   ├─> Gray out portrait
        │   └─> Add "(DEAD)" to name
        │
        └─> IntentManager._on_unit_died() → Clear any targeting intents

Result: Dead unit removed from gameplay, but sprite remains visible
```

---

## Implementation Details

### 1. Unit Class (`Units/Unit.gd:251-262`)

**Existing Methods**:
```gdscript
## Returns whether unit is alive.
func is_alive() -> bool:
    return current_health > 0

## Called when unit reaches 0 health.
func die(killer: Unit = null) -> void:
    print("[Unit] ", unit_name, " has died!")
    EventBus.emit_signal("unit_died", self, killer)
    # Future: Play death animation, remove from game, etc.
```

**Death Trigger** (`Units/Unit.gd:230-231`):
```gdscript
if current_health == 0:
    die(attacker)
```

---

### 2. GameBoard Handler (`GameBoard/GameBoard.gd:304-318`)

**Signal Connection** (line 78):
```gdscript
EventBus.unit_died.connect(_on_unit_died)
```

**Death Handler**:
```gdscript
func _on_unit_died(dead_unit: Unit, _killer: Unit) -> void:
    print("[GameBoard] Unit died: ", dead_unit.unit_name)

    # Remove from turn order
    turn_manager.remove_unit(dead_unit)

    # Visual feedback - make sprite semi-transparent and gray
    _apply_death_visual(dead_unit)

    # Remove from spatial index
    _units.erase(dead_unit.cell)

    # If it was the current unit's turn, their turn is already ending
    # TurnManager.remove_unit() handles advancing to next unit
```

---

### 3. Visual Feedback (`GameBoard/GameBoard.gd:455-464`)

**Death Visual**:
```gdscript
func _apply_death_visual(unit: Unit) -> void:
    # Make sprite semi-transparent and grayscale
    unit.modulate = Color(0.5, 0.5, 0.5, 0.6)  # Gray and semi-transparent

    # Disable the unit's selection outline if any
    if unit.is_selected:
        unit.is_selected = false

    print("[GameBoard] Applied death visual to ", unit.unit_name)
```

**Visual Result**:
- Sprite becomes gray (50% color saturation)
- Sprite becomes semi-transparent (60% opacity)
- Selection disabled
- Sprite remains on screen at death location

---

### 4. Turn Manager (`GameBoard/TurnManager.gd`)

**Remove Unit** (lines 111-125):
```gdscript
func remove_unit(unit: Unit) -> void:
    var index = initiative_queue.find(unit)
    if index != -1:
        initiative_queue.remove_at(index)

        # Adjust current index if needed
        if index < current_unit_index:
            current_unit_index -= 1
        elif index == current_unit_index:
            # Current unit was removed, advance to next
            current_unit_index = max(0, current_unit_index - 1)
            advance_turn()

        emit_signal("initiative_order_changed", initiative_queue)
        print("[TurnManager] Unit removed from queue: ", unit.unit_name)
```

**Skip Dead Units** (lines 82-86):
```gdscript
# Check if unit is alive (safety check)
if not next_unit.is_alive():
    print("[TurnManager] ", next_unit.unit_name, " is dead! Skipping turn...")
    advance_turn()  # Skip to next unit
    return
```

**Notes**:
- Dead units are immediately removed from `initiative_queue`
- If current unit dies, TurnManager automatically advances to next unit
- Safety check ensures any remaining dead units are skipped

---

### 5. UI Updates

#### UnitPortrait (`UI/UnitPortrait.gd:90-96`)

**Death Handler**:
```gdscript
func _on_unit_died(dead_unit: Unit, _killer) -> void:
    if dead_unit == unit:
        _update_health_display()
        # Visual indication of death - gray out and add "DEAD" text
        modulate = Color(0.5, 0.5, 0.5, 0.7)  # Grey out and semi-transparent
        if _name_label:
            _name_label.text = unit.unit_name + " (DEAD)"
```

**Visual Result**:
- Portrait grays out
- Name changes to "UnitName (DEAD)"
- HP still shows "0/100"

#### TurnOrderUI (`UI/TurnOrderUI.gd`)

**Automatic Update**:
- Listens to `TurnManager.initiative_order_changed` signal
- When unit removed, queue automatically refreshes
- Dead units no longer appear in turn order display
- No additional code needed (already handled)

---

## Death Scenarios

### Scenario 1: Enemy Kills Player Unit
```
1. Enemy attacks player unit
2. Player unit HP: 30 → 0
3. Unit.die() called
4. EventBus.unit_died emitted
5. GameBoard removes from turn order
6. Sprite grays out on battlefield
7. Turn order UI updates (player unit disappears)
8. Game continues with remaining units
```

### Scenario 2: Player Kills Enemy Unit
```
1. Player uses ability on enemy
2. Enemy HP: 15 → 0
3. Unit.die() called
4. EventBus.unit_died emitted
5. GameBoard removes from turn order
6. Enemy sprite grays out on battlefield
7. Turn order UI updates (enemy disappears)
8. Player turn continues (can use more abilities/end turn)
```

### Scenario 3: Unit Dies on Their Own Turn
```
1. Unit's turn starts
2. Enemy intent executes (damage over time, poison, etc.)
3. Unit HP → 0
4. Unit.die() called
5. TurnManager.remove_unit() automatically calls advance_turn()
6. Next unit's turn starts immediately
7. Dead unit skipped
```

### Scenario 4: Last Enemy Dies
```
1. Last enemy unit HP → 0
2. Unit.die() called
3. GameBoard removes from turn order
4. Turn order now contains only player units
5. Game continues (no auto-win implemented yet)
6. Future: Could trigger victory condition
```

### Scenario 5: Last Player Dies
```
1. Last player unit HP → 0
2. Unit.die() called
3. GameBoard removes from turn order
4. Turn order now contains only enemy units
5. Game continues (no auto-lose implemented yet)
6. Future: Could trigger game over screen
```

---

## Visual States

### Alive Unit
- **Color**: Full RGB (1.0, 1.0, 1.0)
- **Opacity**: 100%
- **Behavior**: Takes turns, can be selected
- **Portrait**: Normal colors, shows stats

### Dead Unit
- **Color**: Gray (0.5, 0.5, 0.5)
- **Opacity**: 60% (semi-transparent)
- **Behavior**: No turns, cannot be selected, sprite remains
- **Portrait**: Gray (50% opacity), name shows "(DEAD)"
- **Turn Order**: Not shown (removed from queue)

---

## Future Enhancements

### Death Animation (To Be Implemented)
```gdscript
func die(killer: Unit = null) -> void:
    print("[Unit] ", unit_name, " has died!")
    EventBus.emit_signal("unit_died", self, killer)

    # TODO: Play death animation
    # - Fade out sprite
    # - Play death sound effect
    # - Show death particle effects
    # - Wait for animation to complete
    # - Then apply gray visual or remove sprite entirely
```

**Planned Sequence**:
1. Death triggered
2. Play death animation (fade, particles, sound)
3. Wait for animation to complete (await)
4. Apply final death visual or remove sprite
5. Continue game

### Other Potential Features
- **Revival/Resurrection**: Remove from death, restore HP, re-add to turn queue
- **Death Counter**: Track number of units lost per team
- **Victory/Defeat Conditions**: Check if all enemies or all players dead
- **Death Messages**: Show combat log messages ("Bear was slain by Enemy1!")
- **Permadeath Mode**: Dead units cannot be used in future battles
- **Death Drops**: Units drop items/rewards on death

---

## Testing Checklist

### Basic Death
- [x] Unit dies when HP reaches 0
- [x] Dead unit removed from turn order
- [x] Dead unit skipped during turn progression
- [x] Sprite grays out and becomes semi-transparent
- [x] Sprite remains on screen at death location

### Turn Order
- [x] TurnOrderUI updates when unit dies
- [x] Dead unit no longer shown in turn queue
- [x] Turn advances correctly when current unit dies
- [x] No crashes when removing current unit

### UI Feedback
- [x] UnitPortrait grays out for dead units
- [x] Portrait shows "(DEAD)" in name
- [x] HP shows "0/MaxHP"
- [x] No errors when dead unit portrait updates

### Edge Cases
- [ ] Last enemy unit dies (no victory condition yet)
- [ ] Last player unit dies (no game over yet)
- [ ] Unit dies from ability
- [ ] Unit dies from intent attack
- [ ] Unit dies from status effect (poison/burn)
- [ ] Multiple units die in same turn
- [ ] Unit dies during their own turn

---

## Files Modified

### Core System
- ✅ `GameBoard/GameBoard.gd` - Death handler, visual feedback
  - Added signal connection (line 78)
  - Added `_on_unit_died()` handler (lines 304-318)
  - Added `_apply_death_visual()` method (lines 455-464)

- ✅ `GameBoard/TurnManager.gd` - Skip dead units
  - Added `is_alive()` check in `advance_turn()` (lines 82-86)
  - Existing `remove_unit()` already handled removal (lines 111-125)

### UI
- ✅ `UI/UnitPortrait.gd` - Death visual feedback
  - Enhanced `_on_unit_died()` handler (lines 90-96)
  - Adds "(DEAD)" text to name
  - Grays out portrait

- ✅ `UI/TurnOrderUI.gd` - No changes needed
  - Already listens to `initiative_order_changed` signal
  - Automatically updates when unit removed

### Existing Code (No Changes)
- ✅ `Units/Unit.gd` - Already has `die()` and `is_alive()`
- ✅ `autoload/EventBus.gd` - Already has `unit_died` signal
- ✅ `GameBoard/IntentManager.gd` - Already listens to unit_died

---

## Summary

✅ **Death Detection**: Units die at 0 HP
✅ **Turn Removal**: Dead units removed from initiative queue
✅ **Turn Skipping**: Dead units automatically skipped
✅ **Visual Feedback**: Gray + semi-transparent sprites
✅ **UI Updates**: Portraits gray out, turn order updates
✅ **Spatial Cleanup**: Dead units removed from grid index
✅ **Sprite Remains**: Dead units visible on battlefield (for now)

**Next Steps**:
- Add death animations (fade, particles, sound)
- Implement victory/defeat conditions
- Add death counter/statistics
- Consider corpse removal after X turns

---

**Status**: ✅ Character Death System Fully Implemented
**Date**: January 2026

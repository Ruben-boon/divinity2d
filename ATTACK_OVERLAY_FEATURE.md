# Attack Range Overlay Feature

**Date**: January 11, 2026
**Status**: ✅ COMPLETE

---

## Summary

Added visual attack range overlay that shows attackable enemy positions with **red tiles** on top of enemies within range.

---

## Features

### Visual Indicators

- **Blue overlay**: Walkable cells (movement range)
- **Red overlay**: Attackable enemy positions (attack range)
- **Red cursor**: When hovering over attackable enemy

### Dynamic Updates

- **Turn start**: Shows both movement (blue) and attack (red) overlays
- **After moving**: Hides movement overlay, updates attack overlay for new position
- **After attacking**: Shows movement overlay again, updates attack overlay (in case units died)

---

## Implementation

### 1. New UnitOverlay Method

**File**: `UnitOverlay/UnitOverlay.gd`

**Added**:
```gdscript
## Draws cells where attackable enemies are located (for attack range overlay)
func draw_attack_targets(attackable_units: Array) -> void:
    for unit in attackable_units:
        set_cell(unit.cell, 0, Vector2i(0, 0))
```

This method draws tiles at enemy unit positions for visual feedback.

---

### 2. New Attack Overlay Layer

**File**: `Main.tscn`

**Added**:
```gdscript
[node name="AttackOverlay" type="TileMapLayer" parent="GameBoard"]
modulate = Color(1, 0.3, 0.3, 0.4)  # Red with transparency
light_mask = 0
use_parent_material = true
tile_set = ExtResource("5_j4qnp")
script = ExtResource("6_fpfj3")
```

**Color**: Red (1.0, 0.3, 0.3) with 40% opacity
**Purpose**: Separate layer for attack range visualization

---

### 3. GameBoard Integration

**File**: `GameBoard/GameBoard.gd`

**Added Reference**:
```gdscript
@onready var _attack_overlay: UnitOverlay = $AttackOverlay
```

**Updated `_select_unit()`**:
```gdscript
# Draw attack range overlay (red tiles on attackable enemies)
_attack_overlay.draw_attack_targets(_attackable_targets)
```

**Updated `_deselect_unit()`**:
```gdscript
_attack_overlay.clear()
```

**Updated after move**:
```gdscript
# Recalculate and show attackable targets after move
var game_state = GameState.new(_get_all_units(), grid, turn_manager.round_number)
_attackable_targets = combat_system.get_attackable_targets(current_unit, game_state)
_attack_overlay.draw_attack_targets(_attackable_targets)
```

**Updated after attack**:
```gdscript
# Update attack overlay (recalculate in case units died)
var updated_state = GameState.new(_get_all_units(), grid, turn_manager.round_number)
_attackable_targets = combat_system.get_attackable_targets(current_unit, updated_state)
_attack_overlay.draw_attack_targets(_attackable_targets)
```

---

## Visual Flow

### Turn Start
```
Player turn begins
↓
Unit auto-selected
↓
Blue overlay shows walkable cells
Red overlay shows attackable enemies ← NEW!
↓
Console: "Can attack: Enemy1, Enemy2"
```

### After Moving
```
Player moves unit
↓
Blue overlay clears (movement used)
Red overlay updates for new position ← NEW!
↓
Console: "Can attack: Enemy1"
```

### After Attacking
```
Player attacks enemy
↓
Blue overlay reappears (can still move) ← Already worked
Red overlay updates (target might be dead) ← NEW!
↓
Console: "Attack complete! You can still move..."
```

---

## Color Design

| Overlay | Color | Opacity | Purpose |
|---------|-------|---------|---------|
| **Movement** | White/Blue | 29% | Shows walkable cells |
| **Attack** | Red | 40% | Shows attackable enemies |
| **Cursor (Normal)** | Blue | 100% | Navigation |
| **Cursor (Target)** | Red | 100% | Ready to attack |

---

## Benefits

1. **Clear Tactical Feedback**: Players instantly see who they can attack
2. **No Console Dependency**: Visual feedback is faster than reading console
3. **Dynamic Updates**: Overlay updates after moves/attacks automatically
4. **Color Coding**: Red = danger/combat, Blue = movement (standard game convention)
5. **Layered System**: Separate overlays can show both ranges simultaneously

---

## Technical Notes

### Why Separate Layers?

- **Independent Control**: Can show/hide movement and attack ranges separately
- **Color Flexibility**: Each layer has its own modulate color
- **Performance**: TileMapLayer is efficient for tile-based overlays
- **Clarity**: Overlapping blue + red creates visual distinction

### Why Draw on Enemy Cells?

- Alternative considered: Show all cells within attack range (like movement)
- Chosen approach: Only highlight actual attackable targets
- **Reason**: Less visual clutter, more focused feedback
- Future: Could add "all cells in range" mode if desired

### Recalculation Timing

Attack overlay recalculates:
1. **On selection** - Initial calculation
2. **After moving** - Position changed, range changed
3. **After attacking** - Target might have died, update overlay

This ensures overlay is always accurate to current game state.

---

## Example Gameplay

### Scenario: Cat's Turn

```
Turn starts:
🟦🟦🟦 ← Blue (can walk here)
🟦😺🟦
🟦🟦🟦
   🔴 ← Red (Enemy1 in range!)

Player moves Cat closer:
   😺
🔴🔴   ← Red (Enemy1 & Enemy2 both in range now!)

Player clicks Enemy1:
[Combat] Cat attacks Enemy1 for 9 damage (CRITICAL!)

Overlay updates (Enemy1 still alive):
   😺
🔴🔴   ← Red (both still attackable)
🟦🟦🟦 ← Blue (movement available again)
```

---

## Future Enhancements

1. **AoE Indicators**: Show area-of-effect ability ranges
2. **Danger Zones**: Show where enemies can attack YOU
3. **Range Circles**: Draw range indicators around units
4. **Color Customization**: Let players choose overlay colors
5. **Opacity Control**: Slider for overlay transparency
6. **Toggle Overlays**: Hotkey to show/hide overlays

---

## Files Modified

1. **UnitOverlay/UnitOverlay.gd**: Added `draw_attack_targets()` method
2. **Main.tscn**: Added AttackOverlay TileMapLayer
3. **GameBoard/GameBoard.gd**: Integrated attack overlay rendering

---

**Status**: ✅ Feature Complete
**Tested**: Ready for testing
**Visual Impact**: High - Clear tactical feedback
**Performance**: Minimal (TileMapLayer is efficient)

# Player Combat Feature

**Date**: January 11, 2026
**Status**: ✅ COMPLETE

---

## Summary

Added full combat capability for player-controlled units. Players can now attack enemy units during their turn by clicking on them.

---

## Features Implemented

### 1. Player Attack Input Handling

**File**: `GameBoard/GameBoard.gd`

**Changes**:
- Updated `_on_Cursor_accept_pressed()` to detect clicks on enemy units
- Added attack range validation using CombatSystem
- Execute attack through AttackAction when valid
- Show feedback message when target is out of range

**Flow**:
1. Player clicks on a cell during their turn
2. Check if cell contains an enemy unit
3. Check if enemy is in attack range (using `combat_system.can_attack()`)
4. If valid: Execute attack → Wait 0.5s → End turn
5. If invalid: Show "out of range" message

---

### 2. Attackable Targets Calculation

**File**: `GameBoard/GameBoard.gd`

**Changes**:
- Added `_attackable_targets` array to store valid attack targets
- Calculate attackable targets when player unit is selected (in `_select_unit()`)
- Clear attackable targets when unit is deselected
- Print attackable target names to console for player feedback

**Example Output**:
```
[Player] Can attack: Enemy1, Enemy2
```

---

### 3. Visual Feedback - Red Cursor

**Files**:
- `GameBoard/Cursor/Cursor.gd`
- `GameBoard/GameBoard.gd`

**Changes**:
- Added `is_targeting_enemy` boolean to Cursor
- Cursor draws in RED when hovering over an attackable enemy
- Cursor draws in BLUE (normal) otherwise
- Updated `_on_Cursor_moved()` to check if hovering over attackable target

**Visual States**:
- 🔵 Blue cursor: Normal (hovering over empty cell or ally)
- 🔴 Red cursor: Targeting mode (hovering over attackable enemy)

---

## How to Use (Player Instructions)

### During Your Turn:

1. **See Attackable Enemies**:
   - Console prints: `[Player] Can attack: Enemy1, Enemy2`
   - Move cursor over enemies to see red cursor indicator

2. **Attack an Enemy**:
   - Move cursor over an enemy unit
   - Cursor turns RED if enemy is in range
   - Click on the enemy to attack
   - Combat resolves automatically (hit/miss/crit)
   - Your turn ends after attacking

3. **Move Instead**:
   - Click on an empty walkable cell (blue overlay)
   - Unit moves to that cell
   - Your turn ends after moving

4. **Attack Range**:
   - Most units have `attack_range = 1` (melee)
   - Must be adjacent to enemy to attack
   - Future: Ranged units will have higher attack_range

---

## Combat Example

```
=== Round 3 ===
[TurnManager] Turn started: Cat (PLAYER) - Speed: 8
[Player] Can attack: Enemy1

Player moves cursor over Enemy1 → Cursor turns RED
Player clicks →
[Player] Cat attacks Enemy1
[Combat] Cat attacks Enemy1 for 12 damage

[TurnManager] Turn ended: Cat
```

---

## Technical Details

### Attack Validation Flow

```gdscript
func _on_Cursor_accept_pressed(cell: Vector2):
    var current_unit = turn_manager.get_current_unit()

    if is_occupied(cell):
        var target = _units[cell]

        if target.team != current_unit.team:  # Enemy check
            var game_state = GameState.new(...)

            if combat_system.can_attack(current_unit, target, game_state):
                # Execute attack
                var attack_action = AttackAction.new()
                attack_action.combat_system = combat_system
                attack_action.execute(current_unit, target, self)

                # End turn
                _deselect_unit(current_unit)
                turn_manager.advance_turn()
```

### Cursor Color Logic

```gdscript
func _on_Cursor_moved(new_cell: Vector2):
    if is_occupied(new_cell):
        var target = _units[new_cell]
        if target in _attackable_targets:
            _cursor.is_targeting_enemy = true  # RED
            _cursor.queue_redraw()
            return

    _cursor.is_targeting_enemy = false  # BLUE
    _cursor.queue_redraw()
```

---

## Files Modified

1. **GameBoard/GameBoard.gd**:
   - Added `_attackable_targets` array
   - Enhanced `_on_Cursor_accept_pressed()` with attack handling
   - Enhanced `_select_unit()` to calculate attackable targets
   - Enhanced `_deselect_unit()` to clear attackable targets
   - Enhanced `_on_Cursor_moved()` with cursor color logic
   - Added `@onready var _cursor: Cursor = $Cursor`

2. **GameBoard/Cursor/Cursor.gd**:
   - Added `is_targeting_enemy` boolean
   - Updated `_draw()` to use red color when targeting

3. **Main.tscn**:
   - Added missing `attack_range = 1` to Bear unit

---

## Testing

### Test Case 1: Attack Adjacent Enemy
1. Start game
2. Wait for player turn (Cat, Bear, or Squirrel)
3. Move player unit adjacent to enemy
4. Next turn, click on adjacent enemy
5. ✅ Expected: Attack executes, damage dealt, turn ends

### Test Case 2: Out of Range Warning
1. Start game
2. On player turn, click on distant enemy
3. ✅ Expected: Console prints "[Player] Enemy1 is out of attack range!"

### Test Case 3: Cursor Color Change
1. Start game
2. On player turn, hover cursor over enemy
3. ✅ Expected: Cursor turns RED if in range, stays BLUE if out of range

---

## Known Limitations

1. **No Range Preview**: Attackable cells not visually highlighted (only cursor changes color)
2. **No Damage Preview**: Player doesn't see predicted damage before attacking
3. **No Attack Animation**: Combat is instant (0.5s delay only)
4. **No Attack+Move**: Player must choose attack OR move, not both

---

## Future Enhancements

1. **Range Overlay**: Highlight attackable cells in red when unit selected
2. **Damage Preview UI**: Show predicted damage range when hovering enemy
3. **Attack Animations**: Unit sprite animations during attacks
4. **VFX**: Damage numbers, hit sparks, screen shake
5. **Attack+Move**: Allow move → attack or attack → move in same turn
6. **Ranged Attacks**: Support units with `attack_range > 1`

---

## Integration with Phase 2

This feature completes Phase 2 by enabling **player combat**:

- ✅ Phase 2a: Combat System (formulas, AI attacks)
- ✅ Phase 2b: **Player Attacks** (this feature)

Both players and AI can now attack using the same CombatSystem!

---

**Status**: ✅ Feature Complete
**Tested**: ✅ Manual gameplay test
**Breaking Changes**: ❌ None
**Ready for Gameplay**: ✅ YES

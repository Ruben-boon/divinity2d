# Enemy Turn Flow - Now with Movement + Abilities!

## What Was Wrong

Previously, enemies had to **choose** between:
- Move toward player, OR
- Use special ability

This meant when Bear used Enraged Stance, it **skipped movement entirely**.

## What's Fixed Now

Enemies now do **BOTH** in sequence:

### New Enemy Turn Flow:

```
1. Execute previous turn's intent (attack)
   ↓
2. MOVEMENT PHASE
   - Decide where to move
   - Move to better position
   ↓
3. ABILITY PHASE  ← NEW!
   - Check if any abilities are ready
   - Use best ability from new position
   ↓
4. Create intent for next turn
```

## Example: Bear's Turn

### Before (Wrong):
```
Turn Start
├─> Check abilities
├─> Enraged Stance ready? YES
├─> Use Enraged Stance
└─> Turn End (NO MOVEMENT!)
```

### After (Correct):
```
Turn Start
├─> MOVEMENT PHASE
│   ├─> Find nearest player
│   ├─> Move toward player
│   └─> New position: closer to player
├─> ABILITY PHASE
│   ├─> Check abilities from new position
│   ├─> Enraged Stance ready? YES
│   └─> Use Enraged Stance
└─> Create intent from new position
```

## Code Changes

### GameBoard.gd - _execute_ai_turn()

**OLD:**
```gdscript
var action = ai_controller.decide_action(...)
match action.type:
    "ABILITY": use_ability()
    MOVE: move()
    WAIT: wait()
```

**NEW:**
```gdscript
# MOVEMENT PHASE
var action = ai_controller.decide_action(...)  # Only returns movement
if action.type == MOVE:
    move()

# ABILITY PHASE (separate!)
if enemy.abilities.size() > 0:
    var ability_action = ai_controller._try_use_ability(...)
    if ability ready:
        use_ability()
```

### AIController.gd - decide_action()

**OLD:**
```gdscript
func decide_action():
    # Check abilities first
    if has_ability_ready():
        return ability_action  # ← Skips movement!
    # Then check movement
    return movement_action
```

**NEW:**
```gdscript
func decide_action():
    # Only decide movement
    # Abilities handled separately by GameBoard
    return movement_action
```

## Benefits

1. **Enemies are more dangerous**
   - Can reposition AND use abilities
   - More tactical (move into range, then attack)

2. **More like player units**
   - Players can move + use abilities
   - Now enemies can too

3. **Better ability usage**
   - Self-buffs (Enraged Stance) don't waste movement
   - Charge abilities move THEN damage
   - AoE abilities can be used from optimal position

## Expected Behavior Now

### Bear with Enraged Stance:
```
Round 1: Move toward player + Use Enraged Stance
Round 2: Move closer (Enraged, +2 attack)
Round 3: Move closer (Enraged, +2 attack)
Round 4: Attack with intent (Enraged, +2 attack, then buff expires)
```

### Bear with Bear Swipe:
```
Round 1: Move to get 2+ players in arc range
Round 2: Move closer
Round 3: Move closer
Round 4: Move adjacent + Use Bear Swipe (hits 3 tiles!)
```

### Bear with Intimidating Charge:
```
Round 1: Move toward player
Round 2: Move closer
Round 3: Move closer
Round 4: Move into range + Use Intimidating Charge (teleports and damages!)
```

## Console Output Example

**Before:**
```
[AI_Ability] Bear uses Enraged Stance on (7.0, 25.0) (score: 75.0)
[AI_Action] Bear decided action: ABILITY
[AI] Bear uses ability: Enraged Stance
[Ability] Bear used Enraged Stance on 1 cells, hit 1 units
```

**After:**
```
[AI_Action] Bear decided action: MOVE
  Move from (7.0, 25.0) to (7.0, 23.0)
[Movement] Bear moved to (7.0, 23.0)
[AI_Ability] Bear uses Enraged Stance after movement
[Ability] Bear used Enraged Stance on 1 cells, hit 1 units
```

## Summary

✅ Enemies now **move AND use abilities** in the same turn
✅ Movement happens first, abilities second
✅ More challenging and tactical gameplay
✅ Matches player behavior (move + act)

Try the game again and watch the Bear move closer while buffing itself!

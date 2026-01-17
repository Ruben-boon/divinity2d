# Intent Always Executes - Complete Fix!

## ✅ All Issues Fixed

### Issue 1: Intent Doesn't Update After Push/Pull
**Fixed by:** Emitting `unit_moved` signal for all movement types

### Issue 2: Intent Doesn't Execute When Target Moved Away
**Fixed by:** Removing range check from validation, intents always execute (even if they miss)

---

## 🎯 What Happens Now

### Scenario: Push Enemy With Melee Intent

```
Setup:
  Enemy at (8,5) → Melee intent targeting (7,5) [red indicator]
  Player at (7,5)

Player Action: Push Back enemy

Step-by-Step:
1. Enemy pushed from (8,5) → (9,5)
2. EventBus emits unit_moved signal
3. MeleeIntent.on_unit_moved() detects caster moved
4. Calculates offset: (7,5) - (8,5) = (-1,0) [one cell left]
5. Updates target: (9,5) + (-1,0) = (8,5)
6. Red indicator moves from (7,5) → (8,5)
7. Intent now targets cell to enemy's left (maintained direction!)

Result: ✅ Intent follows enemy, still attacks same relative direction
```

### Scenario: Push Enemy Out of Range

```
Setup:
  Enemy at (5,5) → Intent targeting (4,5) [attacking player]
  Player at (4,5)

Player Action: Move away, then enemy's turn comes

Step-by-Step:
1. Player moves from (4,5) → (2,5)
2. Enemy's turn: Intent executes
3. is_valid() returns true (caster alive, doesn't check range)
4. execute() is called
5. get_affected_units() returns [] (no one at (4,5))
6. Enemy plays attack animation toward (4,5)
7. Log shows: "Enemy swings at empty cell (4,5) (miss!)"
8. Intent marked as executed
9. Turn continues

Result: ✅ Enemy wastes turn attacking empty air!
```

---

## 📊 What You'll See in Logs

### Intent Updates After Push
```
[PlayerUnit] Knight spent 2 AP. Remaining: 5/7
[DamageEffect] Knight deals 30 physical damage to Enemy1
[MoveEffect] ✅ Used centralized movement - collision-safe!
[MeleeIntent] Enemy1 moved from (8.0, 12.0) to (9.0, 12.0)
[MeleeIntent] Intent target updated: (7.0, 12.0) → (8.0, 12.0)
```

### Intent Executes But Misses
```
[TurnManager] Turn started: Enemy1 (ENEMY)
[AI] Enemy1 executes intent!
[Intent] Enemy1 swings at empty cell (7.0, 12.0) (miss!)
[IntentManager] Cancelled intent for Enemy1
```

### Intent Executes And Hits
```
[TurnManager] Turn started: Enemy1 (ENEMY)
[AI] Enemy1 executes intent!
[Intent] Enemy1 intent hits 1 target(s) at (5.0, 12.0)
[DamageNumber] Spawned at world pos: (425.7106, 1080.0)
```

---

## 🎮 Gameplay Strategy

### 1. Dodge by Pushing
- Enemy shows intent targeting your position
- Push the enemy away
- Enemy swings at empty air on their turn
- You take no damage!

### 2. Redirect Enemy Attacks
- Two enemies lined up
- Front enemy has intent
- Push front enemy, their intent moves
- Now targets back enemy!
- Friendly fire potential!

### 3. Pull Enemies Into Range
- Enemy far away with intent on empty cell
- Pull enemy closer with Grappling Hook
- Intent moves with enemy
- Might now target one of your units!
- Risk vs reward decision

---

## 🔧 Technical Changes

### 1. Signal Emission (`GameBoard.move_unit_to_cell()`)
```gdscript
"push":
    EventBus.emit_signal("unit_pushed", ...)      # Specific
    EventBus.emit_signal("unit_moved", ...)       # Generic ← NEW!

"pull":
    EventBus.emit_signal("unit_pulled", ...)      # Specific
    EventBus.emit_signal("unit_moved", ...)       # Generic ← NEW!
```

### 2. Intent Validation (`MeleeIntent.is_valid()`)
```gdscript
# OLD:
func is_valid() -> bool:
    if not super.is_valid():  # Caster alive?
        return false
    var distance = abs(target_cell.x - caster.cell.x) + ...
    return distance == 1  # ← Prevented out-of-range execution

# NEW:
func is_valid() -> bool:
    return super.is_valid()  # Only check if caster alive
    # ← Let it execute even if out of range (will miss)
```

### 3. Intent Execution (`Intent.execute()`)
```gdscript
# Now includes miss feedback:
if hit_units.is_empty():
    print("[Intent] ", caster.unit_name, " swings at empty cell (miss!)")
else:
    # Deal damage to hit units
```

### 4. Visual Feedback (`MeleeIntent.visualize()`)
```gdscript
# Dims indicator if out of range:
if not is_in_range:
    visual_indicator.modulate = Color(1.0, 1.0, 1.0, 0.3)  # 30% opacity
```

---

## 🧪 Complete Test Checklist

- [ ] Push enemy with melee intent → intent indicator moves
- [ ] Pull enemy with melee intent → intent indicator moves
- [ ] Push player away from intent → enemy swings at empty cell
- [ ] Pull enemy out of range → intent indicator dims
- [ ] Intent executes on empty cell → attack animation plays
- [ ] Intent executes and hits → damage dealt
- [ ] Push enemy into another enemy → both take collision damage, intent updates
- [ ] Multiple enemies pushed → all intents update

---

## 🎨 Visual Feedback

### Full Brightness (In Range)
```
Red indicator at 100% opacity = enemy WILL hit if you're there
```

### Dimmed (Out of Range)
```
Red indicator at 30% opacity = enemy will MISS (swings at empty air)
```

### No Indicator
```
Intent was cancelled (caster died or invalid)
```

---

## ✨ Into the Breach Parity

Your game now matches Into the Breach's excellent intent system:

| Feature | Into the Breach | Your Game |
|---------|----------------|-----------|
| Intents show next turn | ✅ | ✅ |
| Intents move with enemies | ✅ | ✅ |
| Intents execute even if miss | ✅ | ✅ |
| Push redirects attacks | ✅ | ✅ |
| Visual feedback for misses | ✅ | ✅ (dimmed indicator) |

---

## 🎉 Result

**Intents are now fully predictable and tactical!**

Players can:
- See exactly where enemies will attack next turn
- See intent updates in real-time when enemies move
- Push/pull enemies to redirect their attacks
- Make informed decisions about positioning

**Status:** ✅ Complete and ready to test!

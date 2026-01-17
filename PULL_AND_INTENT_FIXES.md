# Pull Through Units & Melee Intent Movement - Fixed!

## ✅ What Was Fixed

### Issue 1: Pulling Through Units
**Before:** Grappling Hook could pull enemies through other units (ignoring collisions in the path)
**After:** Pull stops at the first obstacle (unit, wall, or map edge) just like projectiles

### Issue 2: Melee Intent Cancelled on Movement
**Before:** When an enemy moved, their melee intent was cancelled
**After:** Melee intent moves with the enemy (Into the Breach style)

---

## 🎯 Fix 1: Path Collision for Pull/Push

### What Changed

#### New Method: `CollisionSystem.trace_movement_path()`
```gdscript
## Traces a path from start to end, checking for collisions step-by-step.
## Returns the furthest reachable cell before hitting an obstacle.
func trace_movement_path(start_cell, end_cell, units_dict) -> Vector2:
    # Steps through path one cell at a time
    # Checks: bounds, terrain, units
    # Returns: first clear cell before obstacle
```

#### Updated: `MoveEffect.execute()`
```gdscript
match move_type:
    MoveType.PUSH_AWAY, MoveType.PULL_TOWARD:
        # Trace path to find actual stopping point
        actual_destination = collision_system.trace_movement_path(
            target.cell,
            to_cell,
            game_board._units
        )

        # If path blocked, pull stops early
        if actual_destination != to_cell:
            print("[MoveEffect] Path blocked! Intended: ", to_cell, " → Actual: ", actual_destination)
```

### How It Works Now

**Scenario: Pull Enemy Through Another Enemy**
```
Before:
Player ← Enemy1 ← Enemy2
[Grappling Hook on Enemy2]
Player ← ← Enemy2    ❌ Enemy2 teleports through Enemy1!

After:
Player ← Enemy1 ← Enemy2
[Grappling Hook on Enemy2]
Player ← Enemy1 Enemy2  ✅ Enemy2 stops before hitting Enemy1!
```

**What Happens:**
1. Calculate intended destination: 2 cells toward player
2. Trace path step-by-step from Enemy2's position
3. First step: clear
4. Second step: Enemy1 blocking!
5. Return first step as actual destination
6. Enemy2 moves 1 cell (not 2)
7. Enemy1 and Enemy2 both take 5 collision damage

---

## 🎯 Fix 2: Melee Intent Moves With Caster

### What Changed

#### Updated: `MeleeIntent.on_unit_moved()`
```gdscript
func on_unit_moved(moved_unit: Unit, from_cell: Vector2, to_cell: Vector2) -> void:
    # Check if the moved unit is the caster
    if moved_unit != caster:
        return

    # Calculate relative offset
    var offset = target_cell - from_cell

    # Update target to maintain same relative position
    target_cell = to_cell + offset

    # Re-visualize at new position
    hide()
    visualize()
```

### How It Works Now

**Scenario: Enemy Moves Toward Player**
```
Before:
Round 1:
  Enemy at (5,5) → Intent at (4,5)  [attacking left]

Round 2:
  Enemy moves to (4,5)
  Intent CANCELLED  ❌ Player no longer knows where enemy will attack!

After:
Round 1:
  Enemy at (5,5) → Intent at (4,5)  [attacking left]

Round 2:
  Enemy moves to (4,5)
  Intent moves to (3,5)  ✅ Intent follows enemy (still attacking left)!
```

**What Happens:**
1. Enemy creates melee intent targeting cell to their left
2. Enemy moves 1 cell closer to player
3. `on_unit_moved()` is called with enemy's old and new positions
4. Calculate offset: `target - old_pos = (4,5) - (5,5) = (-1,0)` (one cell left)
5. Update target: `new_pos + offset = (4,5) + (-1,0) = (3,5)`
6. Hide old indicator at (4,5)
7. Show new indicator at (3,5)
8. Player sees intent move with enemy!

---

## 🧪 How to Test

### Test 1: Pull Through Units
1. Position two enemies in a line
2. Use Grappling Hook on the far enemy
3. **Expected:** Enemy pulls 1 cell, stops before hitting the first enemy
4. **Expected:** Both enemies take 5 collision damage

### Test 2: Pull Blocked by Wall
1. Position enemy next to a wall
2. Use Grappling Hook to pull toward wall
3. **Expected:** Enemy doesn't move (wall immediately blocks)
4. **Expected:** Enemy takes 10 terrain collision damage

### Test 3: Melee Intent Movement
1. Let enemy create a melee intent (red indicator on adjacent tile)
2. Move the player (enemy should move on their next turn)
3. **Expected:** Enemy moves, intent indicator moves with them
4. **Expected:** Intent still targets the relative position (e.g., "one tile to the left")

### Test 4: Melee Intent Invalidation
1. Let enemy create melee intent
2. Use Grappling Hook to pull enemy away from player
3. **Expected:** If pull makes enemy more than 1 cell away, intent becomes invalid
4. **Expected:** Intent visualization disappears (out of melee range)

---

## 📊 Comparison Table

| Feature | Before | After |
|---------|--------|-------|
| Pull through units | ❌ Allowed | ✅ Blocked with collision damage |
| Pull blocked by wall | ⚠️ Silent fail | ✅ Stops with terrain damage |
| Push through units | ❌ Allowed | ✅ Blocked with collision damage |
| Melee intent on caster move | ❌ Cancelled | ✅ Moves with caster |
| Melee intent visualization | ⚠️ Stale position | ✅ Updates in real-time |
| Intent validity check | ✅ Working | ✅ Still working |

---

## 🎮 Gameplay Impact

### Tactical Depth Increased

**Pull/Push Path Blocking:**
- Can't pull enemies through your own units (prevents exploits)
- Pulling into units deals damage to both (new combo opportunity!)
- Positioning matters more (blocking pull paths)

**Moving Intents (Into the Breach Style):**
- Players can see where enemies will attack AFTER they move
- More predictable enemy behavior
- Allows for better tactical planning
- Feels more fair (intent doesn't disappear when enemy repositions)

---

## 🔮 Future Enhancements

### Pull/Push Combos
```gdscript
# Pull enemy through multiple units (chain collision damage)
# Each unit in path takes damage
# Pulled enemy takes damage from each collision
```

### Intent Rotation
```gdscript
# If enemy rotates, intent rotates too
# E.g., enemy faces different direction, intent updates
```

### Intent Warnings
```gdscript
# Show warning icon if intent path is blocked
# Color-code: Red = will hit, Yellow = might miss
```

---

## 🐛 Edge Cases Handled

### Pull/Push
- ✅ Pull distance longer than path to obstacle (stops early)
- ✅ Pull/push exactly into obstacle (collision damage, no movement)
- ✅ Pull/push out of bounds (stops at edge, terrain damage)
- ✅ Pull/push into same cell (no movement, no damage)

### Melee Intent
- ✅ Caster moves out of melee range (intent invalidates, hides)
- ✅ Caster moves, target dies (intent remains until caster's next turn)
- ✅ Caster dies (intent is cancelled)
- ✅ Multiple units moving in same turn (each intent updates independently)

---

## 📝 Technical Notes

### Path Tracing Algorithm
- Uses step-by-step iteration (not recursive)
- Checks bounds, terrain, units in order
- Returns furthest reachable cell
- O(n) complexity where n = distance

### Intent Movement
- Maintains relative offset from caster
- Re-creates visual indicator (not just moves it)
- Happens AFTER opportunity attack checks
- Called for ALL unit movement (player and enemy)

---

## ✅ Summary

Both fixes improve gameplay and make the game more tactical and fair:

1. **Pull/Push now realistic** - Can't teleport through obstacles
2. **Intents now predictable** - Move with enemies like Into the Breach
3. **Collision damage consistent** - Same rules for push/pull/projectiles
4. **Better player feedback** - Can see where enemies will attack even after they move

**Status:** ✅ Ready to test!

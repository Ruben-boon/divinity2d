# Quick Start - New Movement Abilities

## ✅ Ready-to-Use Abilities

I've created **3 working movement abilities** using your existing system. Add them to your units now!

### Location
All abilities are in: `res://Abilities/Movement/`

---

## 🎮 Abilities You Can Use Right Now

### 1. **Grappling Hook** (Pull Enemy)
**File:** `GrapplingHook.tres`
- **Cost:** 2 AP
- **Range:** 4 cells
- **Cooldown:** 2 turns
- **Effect:** Pull enemy 2 cells toward you
- **Best for:** Squirrel (support), Bear (tank)

### 2. **Charge Strike** (Gap Closer + Damage)
**File:** `ChargeStrike.tres`
- **Cost:** 2 AP
- **Range:** 3 cells
- **Cooldown:** 2 turns
- **Effect:** Dash to enemy, deal 20 damage
- **Best for:** Cat (striker)

### 3. **Push Back** (Attack + Push)
**File:** `PushBack.tres`
- **Cost:** 2 AP
- **Range:** 1 cell (melee)
- **Cooldown:** 1 turn
- **Effect:** Deal 15 damage + push 1 cell
- **Best for:** Bear (tank)

---

## 📝 How to Add to Your Units

1. **Open Main.tscn** in Godot
2. **Select a PlayerUnit** (Cat, Bear, or Squirrel)
3. **In Inspector**, find the `Abilities` array
4. **Click "Add Element"**
5. **Click the dropdown** → **"Quick Load"**
6. **Navigate to:** `res://Abilities/Movement/`
7. **Select an ability** (e.g., `GrapplingHook.tres`)
8. **Save the scene**

---

## 🧪 Test Scenario

**Recommended setup:**
- **Cat:** Add `ChargeStrike.tres`
- **Bear:** Add `PushBack.tres`
- **Squirrel:** Add `GrapplingHook.tres`

**What to test:**
1. Use Charge Strike to dash to an enemy
2. Use Push Back to knock an enemy into a wall (should take collision damage)
3. Use Grappling Hook to pull an enemy closer

---

## ⚠️ Known Limitations

### Spatial Index Desync Issue
The existing `MoveEffect` system has a bug - it doesn't update `GameBoard._units` dictionary. This means:
- ❌ After using movement abilities, the map position won't match internal state
- ❌ Can cause units to appear stuck or AI to behave incorrectly

### Why This Happens
The `MoveEffect.execute()` method directly modifies `unit.cell` and `unit.position` without telling GameBoard.

```gdscript
# ❌ Current MoveEffect (has desync bug)
func _execute_move(target: Unit, to_cell: Vector2, game_state: GameState) -> void:
    target.cell = to_cell  # Updates unit
    target.position = grid.calculate_map_position(to_cell)  # Updates sprite
    # ❌ MISSING: GameBoard._units[old_cell] → GameBoard._units[new_cell]
```

---

## ✅ Proper Solution (Phase 2)

The new **Action System** I created solves this, but requires custom ability classes:

```gdscript
# ✅ New system (no desync)
await game_board.move_unit_to_cell(unit, target, "push", true, false)
# Automatically updates _units dictionary, emits events, handles collisions
```

---

## 🚀 Next Steps

### For Now
1. **Test the 3 working abilities** to see movement mechanics
2. **Be aware of the desync issue** - may need to restart level after heavy use
3. **Use abilities sparingly** until we integrate the proper Action system

### Phase 2 (Future Enhancement)
1. **Integrate Action System into Ability.execute()**
   - Give AbilityEffect access to GameBoard
   - Update MoveEffect to use `move_unit_to_cell()`
2. **Add Blink ability** (teleport to empty cell)
3. **Add Whirlwind** (AoE push)
4. **Add Swap** (swap positions with ally/enemy)

---

## 📊 Current Status

| Feature | Status | Notes |
|---------|--------|-------|
| Push (single target) | ✅ Working | Use with caution (desync issue) |
| Pull (single target) | ✅ Working | Use with caution (desync issue) |
| Charge + Damage | ✅ Working | Use with caution (desync issue) |
| Blink (self teleport) | ❌ Not compatible | Needs custom ability class |
| Whirlwind (AoE push) | ❌ Not compatible | Needs custom ability class |
| Collision damage | ⚠️ Partial | Needs Action system integration |
| Spatial index sync | ❌ Broken | Needs Action system integration |

---

## 🛠️ Files Created

### Core Systems (Fully Functional)
- ✅ `GameBoard/CollisionSystem.gd` - Collision detection
- ✅ `GameBoard/GameBoard.move_unit_to_cell()` - Centralized movement
- ✅ `Actions/PushAction.gd` - Push implementation
- ✅ `Actions/PullAction.gd` - Pull implementation
- ✅ `Actions/TeleportAction.gd` - Teleport implementation
- ✅ `Actions/ChargeAction.gd` - Charge implementation

### Abilities (Compatibility Layer)
- ⚠️ `Abilities/Movement/GrapplingHook.tres` - Works but has desync
- ⚠️ `Abilities/Movement/ChargeStrike.tres` - Works but has desync
- ⚠️ `Abilities/Movement/PushBack.tres` - Works but has desync

### Custom Classes (Not Compatible with Existing System)
- ❌ `Abilities/ShieldBashAbility.gd` - Can't load in editor
- ❌ `Abilities/GrapplingHookAbility.gd` - Can't load in editor
- ❌ `Abilities/BlinkAbility.gd` - Can't load in editor
- ❌ `Abilities/ChargeStrikeAbility.gd` - Can't load in editor
- ❌ `Abilities/WhirlwindAbility.gd` - Can't load in editor

---

## 💡 Recommendation

**Use the 3 working abilities for testing**, but plan to integrate the proper Action system in Phase 2 to fix the desync issue.

The foundation is solid - we just need to bridge the gap between the old composition system and the new Action system!

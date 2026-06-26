# Enemy Ability System Guide

## Overview

The enemy AI now supports priority-based abilities that are checked **before** normal attack/move behavior. Each ability has:
- **Priority** (ai_priority): Higher values are checked first
- **Cooldown**: Turns before ability can be used again
- **Conditions**: Custom requirements for using the ability

## How It Works

### Turn Flow
```
Enemy Turn Start
  ↓
1. Check abilities (sorted by ai_priority, highest first)
   ├─ Is off cooldown? ✓
   ├─ Are conditions met? ✓
   ├─ Are there valid targets? ✓
   └─ Execute ability → End turn
  ↓
2. No abilities available → Fall back to normal behavior
   └─ Melee/Ranged attack or move toward player
```

### AI Priority Values
- **40+**: High priority (buffs, self-healing)
- **30-39**: Medium priority (multi-target attacks)
- **20-29**: Low priority (single-target abilities)
- **<20**: Fallback abilities

## Example Abilities

### Swipe (Multi-Target Melee)
**File**: `Abilities/SwipeAbility.tres`

**Priority**: 30 (medium - checked after Enrage)

**Logic**:
1. Find all pairs of player units (2 targets)
2. Check if they're adjacent or have 1 space between them
3. Calculate positions where enemy can stand to hit both
4. Filter by movement range (can enemy reach those positions?)
5. If yes: Move to position → Execute swipe → Deal damage to both

**Properties**:
- Damage: 3 + attack stat
- Cooldown: 3 turns
- Can crit: Yes
- Movement: Uses unit's move_range

**Usage**: Attach `SwipeAbility.tres` to EnemyUnit's `abilities` array

---

### Enrage (Self-Buff)
**File**: `Abilities/EnrageAbility.tres`

**Priority**: 40 (high - checked first)

**Logic**:
1. Is ability off cooldown? ✓
2. Can enemy be buffed? (not already enraged)
3. If yes: Apply Enraged status → +2 attack for 3 turns

**Properties**:
- Effect: +2 attack for 3 turns
- Cooldown: 4 turns
- Self-target only
- No movement required

**Usage**: Attach `EnrageAbility.tres` to EnemyUnit's `abilities` array

---

## Adding Abilities to Enemies

### In Godot Editor

1. Select an EnemyUnit node
2. In Inspector → **Special Abilities** section
3. Set `Max Ability Slots` (for organization, doesn't limit array)
4. Add to `Abilities` array:
   - Click "+" to add slot
   - Drag ability .tres file (e.g., `SwipeAbility.tres`)
   - Or click and select from file browser

### Example Configuration

**Enemy Bear (Melee Brawler)**:
```
Abilities:
  [0] EnrageAbility.tres   (Priority: 40)
  [1] SwipeAbility.tres    (Priority: 30)

Behavior:
- Turn 1: Enrage (if not buffed) → Move toward players
- Turn 2-4: Try Swipe if 2 players are near each other
- Turn 5: Enrage off cooldown → Use again
- Otherwise: Normal melee attack
```

**Enemy Archer (Ranged)**:
```
Abilities:
  [0] EnrageAbility.tres   (Priority: 40)

Attack Type: RANGED_DIRECT or RANGED_PROJECTILE
Attack Range: 5

Behavior:
- Enrage when available
- Otherwise: Ranged attack from distance
```

---

## Creating New Abilities

### 1. Create Targeting Pattern (if needed)

Most abilities can use existing patterns:
- `SelfTargetPattern` - Self-buffs, healing
- `SingleTargetPattern` - Single enemy/ally
- `CircleAoEPattern` - Area around target
- `LinePattern` - Straight line

For custom logic (like Swipe), create a new pattern extending `TargetingPattern`:

```gdscript
class_name MyPattern
extends TargetingPattern

func get_valid_targets(caster_cell, caster, game_state, max_range) -> Array[Vector2]:
    # Return cells that can be targeted
    return []

func get_affected_cells(target_cell, caster_cell, game_state) -> Array[Vector2]:
    # Return cells that will be affected by the ability
    return []
```

### 2. Create Ability Resource

Create a new `.tres` file:

```tres
[gd_resource type="Resource" script_class="Ability" load_steps=4 format=3]

[ext_resource type="Script" path="res://Abilities/Ability.gd" id="1"]
[ext_resource type="Script" path="res://Abilities/TargetingPatterns/YourPattern.gd" id="2"]
[ext_resource type="Script" path="res://Abilities/AbilityEffects/DamageEffect.gd" id="3"]

[sub_resource type="Resource" id="Pattern_1"]
script = ExtResource("2")

[sub_resource type="Resource" id="Effect_1"]
script = ExtResource("3")
amount = 10
damage_type = "physical"
can_crit = true

[resource]
script = ExtResource("1")
ability_name = "My Ability"
description = "Does something cool"
action_point_cost = 0  # Always 0 for enemies
cooldown_turns = 3
range = 5
ai_priority = 35  # Adjust based on importance
targeting_pattern = SubResource("Pattern_1")
effects = Array[Resource]([SubResource("Effect_1")])
```

### 3. Test Priority Order

Abilities are checked in order of `ai_priority` (highest first). If you want an ability to be preferred:
- Set higher `ai_priority`
- Ensure conditions are met
- Make sure it has valid targets

---

## Ability Conditions

You can add conditions to abilities using `AbilityCondition` classes:

```gdscript
@export var conditions: Array[AbilityCondition] = []
```

Create custom conditions by extending `AbilityCondition`:

```gdscript
class_name LowHealthCondition
extends AbilityCondition

@export var health_threshold: float = 0.5  # 50% HP

func is_met(actor: Unit, target: Unit, game_state: GameState) -> bool:
    return actor.current_health <= actor.max_health * health_threshold
```

---

## Debugging

Enable debug prints in console:

```
[AI_Priority] BearEnemy using ability (priority: 40)
[AI_Ability] BearEnemy uses Enrage on (4, 5) (score: 40.0, needs_movement: false)
[AI_Ability] BearEnemy using Enrage!
[Ability] BearEnemy used Enrage on 1 cells, hit 1 units
```

Look for:
- `[AI_Priority]` - Which ability was chosen
- `[AI_Ability]` - Ability execution and movement
- `needs_movement: true` - Ability requires positioning (like Swipe)

---

## Advanced: Movement + Ability (Like Swipe)

For abilities that require the enemy to move into position first:

1. **Targeting Pattern** returns positions to MOVE TO (not attack targets)
2. **AI System** detects `target_cell != enemy.cell` → Adds `move_to_cell` to action
3. **GameBoard** executes movement → Then executes ability
4. **Ability** applies effects from new position

This allows abilities like:
- **Swipe**: Move to hit 2 adjacent enemies
- **Backstab**: Move behind target for bonus damage
- **Flank**: Position to the side for advantage

---

## Status Effects

Abilities can apply status effects via `ApplyStatusEffect`:

```tres
[sub_resource type="Resource" id="ApplyStatus_1"]
script = ExtResource("ApplyStatusEffect")
status_effect = ExtResource("EnrageEffect.tres")
duration_override = 3
```

Create status effects in `StatusEffects/`:
- Extend `StatusEffect.gd`
- Set modifiers (attack, speed, movement)
- Set flags (prevents_action, prevents_movement)
- Add per-turn effects (damage/heal)

---

## Summary

**Key Points**:
✅ Abilities checked BEFORE normal behavior
✅ Priority system (40 > 30 > 20 > ...)
✅ Automatic cooldown management
✅ Movement + ability support (Swipe)
✅ Modular and extensible

**To Add Abilities**:
1. Create/reuse targeting pattern
2. Create ability .tres resource
3. Attach to EnemyUnit's abilities array
4. Test and adjust ai_priority

**Next Steps**:
- Create more abilities (Charge, Leap, Heal, etc.)
- Add more targeting patterns (Cone, Cross, etc.)
- Add ability conditions (health thresholds, ally count, etc.)
- Create ability combinations (combos)

---

# Self-Contained Ability Architecture (Jan 19, 2026)

## Overview

The ability system has been refactored to use **explicit interfaces** instead of **heuristic detection**. All ability logic now lives in a single component (the TargetingPattern), eliminating scattered checks throughout the codebase.

### Key Principle: **Abilities Self-Describe Their Behavior**

Instead of external code guessing what an ability needs, abilities explicitly declare their behavior through interfaces.

---

## New TargetingPattern Interface

### `returns_positions() -> bool`

Declares whether this pattern is **position-based** or **target-based**.

**Position-Based (Movement-Based)**:
- `get_valid_targets()` returns cells where the caster should **move to**
- Example: SwipePattern returns positions where the bear can stand to swipe
- Override to return `true` for movement-based abilities

**Target-Based (Normal)**:
- `get_valid_targets()` returns cells with **targets to affect**
- Example: SingleTargetPattern returns enemy positions to attack
- Default behavior (`false`)

### `requires_movement_to(target_cell, caster_cell) -> bool`

Determines if the caster needs to move before executing the ability.

**Logic**:
- Position-based: Returns `true` if `target_cell != caster_cell`
- Target-based: Always returns `false`
- Inherited automatically based on `returns_positions()`

---

## Example: SwipePattern (Self-Contained)

All Swipe logic in one file: `Abilities/TargetingPatterns/SwipePattern.gd`

```gdscript
class_name SwipePattern
extends TargetingPattern

## ✅ EXPLICIT INTERFACE: Declare this is a position-based pattern
func returns_positions() -> bool:
    return true  # get_valid_targets() returns movement positions

## Returns positions where caster can move to hit 2 players
func get_valid_targets(caster_cell, caster, game_state, max_range) -> Array[Vector2]:
    # 1. Find all pairs of adjacent players
    # 2. Calculate positions to stand and hit each pair
    # 3. Filter by movement range
    return valid_positions

## Returns the 2 player cells that will be hit
func get_affected_cells(target_cell, caster_cell, game_state) -> Array[Vector2]:
    # 1. Find which player pair is hittable from target_cell
    # 2. Return their positions
    return affected_cells
```

**Everything about Swipe lives here**: targeting geometry, position calculation, movement detection, and affected cell calculation.

---

## How Systems Use The Interface

### Before (Heuristic Detection) ❌

```gdscript
# Scattered across 5+ files:
var valid_targets = targeting_pattern.get_valid_targets(...)
var is_movement_based = (target_cell in valid_targets and target_cell != actor.cell)
```

**Problems**:
- Same heuristic duplicated everywhere
- Some checks don't verify if pattern is position-based (WRONG!)
- Hard to maintain, easy to break

### After (Explicit Interface) ✅

```gdscript
# In all files:
var needs_movement = targeting_pattern.requires_movement_to(target_cell, actor.cell)
```

**Benefits**:
- One line, consistent everywhere
- Always correct (delegates to pattern)
- Clear intent

---

## Creating New Movement-Based Abilities

To create abilities like Charge, Backstab, or Flank:

### Step 1: Create TargetingPattern

```gdscript
class_name ChargePattern
extends TargetingPattern

## ✅ EXPLICIT: Declare this is position-based
func returns_positions() -> bool:
    return true

func get_valid_targets(caster_cell, caster, game_state, max_range) -> Array[Vector2]:
    # Return positions where unit can charge to
    var positions: Array[Vector2] = []
    # Your logic: Find valid charge destinations
    return positions

func get_affected_cells(target_cell, caster_cell, game_state) -> Array[Vector2]:
    # Return cells affected by the charge
    var affected: Array[Vector2] = []
    # Your logic: What gets hit?
    return affected
```

### Step 2: Create Ability Resource

In Godot editor:
- Create new Ability resource
- Set `targeting_pattern` = ChargePattern
- Add effects (DamageEffect, etc.)
- Set `ai_priority`

### Step 3: Add to Enemy

Add ability to enemy's `abilities` array - **that's it!**

**No code changes needed in**:
- Ability.gd (movement handling is generic)
- DecisionMaker.gd (uses explicit interface)
- AbilityIntent.gd (uses explicit interface)
- GameBoard.gd (delegates to Ability.execute)

---

## Benefits

### ✅ Single Source of Truth

All Swipe logic in one file (`SwipePattern.gd`):
- To understand Swipe: Read one file
- To modify Swipe: Edit one file
- To debug Swipe: Debug one file

### ✅ No Heuristics

**Before**: `(target_cell in valid_targets and target_cell != actor.cell)`
**After**: `targeting_pattern.requires_movement_to(target_cell, actor.cell)`

Clear intent, no guessing.

### ✅ Extensible

Add new abilities without modifying existing systems. Examples:
- Charge (move in line + damage)
- Backstab (move behind enemy)
- Flank (move to side)
- Teleport (move anywhere)

### ✅ Type-Safe

Explicit methods with clear contracts:
- `returns_positions() -> bool`
- `requires_movement_to(target_cell, caster_cell) -> bool`

GDScript knows the interface, IDE provides autocomplete.

---

## Testing

Run the game to verify:

### ✅ Swipe Ability (Movement-Based)
- Turn 1: Bear moves into position
- Turn 1 End: Bear creates Swipe intent (3 tiles: movement + 2 targets)
- Turn 2: Bear executes Swipe from correct position
- Both players get hit

### ✅ Enraged Stance (Self-Buff)
- Turn 1: Bear creates Enraged Stance intent (buff icon on unit)
- Turn 2: Bear executes Enraged Stance, applies buff
- **NOTE**: All abilities use intent system (Into the Breach style), no immediate execution

---

## Quick Reference

### For Designers

**Creating movement-based abilities**:
1. Create TargetingPattern with `returns_positions() = true`
2. Implement `get_valid_targets()` (positions to move to)
3. Implement `get_affected_cells()` (what gets hit)
4. Create Ability resource
5. Add to enemy

**No programmer involvement needed!**

### For Programmers

**Movement detection**:
```gdscript
# OLD (heuristic) ❌
var needs_movement = (target_cell != caster.cell)

# NEW (explicit) ✅
var needs_movement = pattern.requires_movement_to(target_cell, caster.cell)
```

**Why better**: Pattern knows its own semantics, no external guessing.

---

## Files Modified (Jan 19, 2026)

1. `TargetingPattern.gd` - Added interface methods
2. `SwipePattern.gd` - Implemented `returns_positions()`
3. `Ability.gd` - Replaced heuristic with explicit check
4. `AI/DecisionMaker.gd` - Replaced heuristics (2 locations)
5. `AbilityIntent.gd` - Replaced heuristic in visualization

**Lines changed**: ~35 total (net positive due to better clarity)

---

# Custom-Scripted Abilities (override `execute()`)

Most abilities are pure data: an `Ability.tres` composed of a TargetingPattern +
AbilityEffects. When an ability's logic doesn't fit that composition (it moves the
caster, hits a hand-rolled set of cells, ricochets, etc.) write a small `Ability`
subclass that overrides `execute(actor, target_cell, game_board)` and wire the
`.tres` to it via `script_class`.

Existing examples (all under `Abilities/`):

| Script | Ability | Why it's custom |
|---|---|---|
| `ShieldThrowAbility.gd` | Shield Throw (Warrior) | Projectile travels caster→target, then ricochets to the nearest other enemy |
| `DashStrikeAbility.gd` | Dash Strike | Caster charges to the first enemy in a line, then strikes. Exposes an `_on_dash_hit()` hook |
| `BullRushAbility.gd` | Bull Rush (Warrior) | `extends DashStrikeAbility`, capped to a 3-cell rush; uses `_on_dash_hit()` to shove the target back 1 |
| `AngelicForceAbility.gd` | Angelic Force (Monk) | Plus-shaped AoE: holy damage to every enemy in the plus; arm-cell enemies are shoved 1 cell outward, the center enemy isn't |

**Contract when overriding `execute()`:** you take over the whole flow, so you must
do what the base does — `can_use()` check, pay AP / set cooldown (PlayerUnit only),
play the attack animation, spawn projectile/impact VFX, apply effects, and emit
`EventBus.ability_used` (or `ability_failed`). All forced movement must go through
`game_board.move_unit_to_cell(...)` so the spatial index and collision damage stay
correct — never mutate `unit.cell` directly.

**Subclass over duplicate:** Bull Rush reuses Dash Strike by extending it and only
overriding the post-hit hook. Prefer that to copy-pasting an `execute()`.

**Hover preview is not automatic.** AoE/displacement previews live in
`GameBoard.gd`. Angelic Force's plus-with-outward-arrows is drawn by a dedicated
`if _selected_ability is AngelicForceAbility` branch in
`_update_push_pull_preview()` (the generic `_get_push_pull_info()` path only
handles radial push/pull from the caster). A new custom displacement ability needs
its own preview branch there if it wants arrows.

---

**Architecture Version**: 2.0
**Last Updated**: January 19, 2026

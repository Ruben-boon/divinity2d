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

# Ability System - Phase 1 Implementation Complete

## Overview

Phase 1 (Foundation) of the ability system has been successfully implemented. The system provides a **component-based, data-driven architecture** for creating infinite scalable abilities without code changes.

---

## What Was Implemented

### Core Classes

#### 1. **Ability** (`Abilities/Ability.gd`)
- Base class extending `Resource` for data-driven design
- Properties: name, description, icon, energy cost, cooldown, range, effects, conditions, modifiers
- Methods: `can_use()`, `get_valid_targets()`, `get_affected_cells()`, `execute()`, `get_preview()`
- AI priority system for enemy ability selection

#### 2. **TargetingPattern** (`Abilities/TargetingPatterns/TargetingPattern.gd`)
- Abstract base class for targeting behaviors (Strategy Pattern)
- Helper methods for range checking, radius calculation, line tracing
- **Concrete Patterns**:
  - `SingleTargetPattern` - Target one cell/unit
  - `CircleAoEPattern` - Area of effect with configurable radius
  - `LinePattern` - Linear attacks with pierce mechanics

#### 3. **AbilityEffect** (`Abilities/AbilityEffects/AbilityEffect.gd`)
- Abstract base class for ability effects (Component Pattern)
- **Concrete Effects**:
  - `DamageEffect` - Deal damage with critical hit support, stat scaling
  - `HealEffect` - Restore health with overheal option
  - `MoveEffect` - Teleport, push, pull, swap positions
  - `ApplyStatusEffect` - Apply existing StatusEffects to targets

#### 4. **AbilityCondition** (`Abilities/AbilityConditions/AbilityCondition.gd`)
- Abstract base for conditions that gate ability usage
- Future: HealthThresholdCondition, StatusCondition, ResourceCondition, etc.

#### 5. **AbilityModifier** (`Abilities/AbilityModifiers/AbilityModifier.gd`)
- Abstract base for modifying abilities (Decorator Pattern)
- Future: DamageModifier, CooldownModifier, RangeModifier, etc.

#### 6. **AbilityAction** (`Actions/AbilityAction.gd`)
- Wrapper that integrates abilities with existing Action system
- Enables abilities to work alongside MoveAction, AttackAction, etc.

---

## Unit Integration

### New Properties Added to Unit
```gdscript
## Energy System
@export var max_energy: int = 100
var current_energy: int = 100
@export var energy_regen_per_turn: int = 10

## Ability System
@export var abilities: Array[Ability] = []
@export var max_ability_slots: int = 4
```

### New Methods Added to Unit
- `regenerate_energy()` - Restore energy each turn
- `tick_ability_cooldowns()` - Reduce cooldowns by 1
- `can_use_ability(ability, game_state)` - Check if ability is usable
- `get_usable_abilities(game_state)` - Get all currently usable abilities
- `learn_ability(ability)` - Add ability to unit
- `forget_ability(ability)` - Remove ability from unit

---

## TurnManager Integration

Energy regeneration and cooldown ticking now happen automatically at turn start:

```gdscript
func advance_turn() -> void:
    # ... turn ending logic ...

    var next_unit = get_current_unit()
    if next_unit:
        next_unit.process_status_effects_start_turn()
        next_unit.regenerate_energy()  # ✅ Added
        next_unit.tick_ability_cooldowns()  # ✅ Added

        # ... turn starting logic ...
```

---

## EventBus Integration

### New Ability Signals
```gdscript
signal ability_used(user: Unit, ability: Ability, hit_units: Array)
signal ability_failed(user: Unit, ability: Ability, reason: String)
signal ability_learned(unit: Unit, ability: Ability)
signal ability_forgotten(unit: Unit, ability: Ability)
signal ability_modified(unit: Unit, ability: Ability, modifier: AbilityModifier)
```

---

## Example Abilities Created

### 1. **Magic Missile** (`Abilities/Examples/MagicMissile.tres`)
- Single target, 25 arcane damage
- Range: 6, Energy: 15, Cooldown: 0
- Demonstrates: Basic single-target attack

### 2. **Fireball** (`Abilities/Examples/Fireball.tres`)
- AoE radius 2, 35 fire damage + Burn (5 dmg/turn for 3 turns)
- Range: 8, Energy: 30, Cooldown: 3
- Demonstrates: Area of effect, status application

### 3. **Teleport Strike** (`Abilities/Examples/TeleportStrike.tres`)
- Teleports to enemy, deals 40 physical damage
- Range: 8, Energy: 35, Cooldown: 4
- Demonstrates: Movement effect, combo abilities

---

## How to Create a New Ability

### Method 1: Create .tres Resource File (Data-Driven)

```gdscript
# Create res://Abilities/Examples/IceLance.tres
[gd_resource type="Resource" script_class="Ability" load_steps=3 format=3]

[ext_resource type="Script" path="res://Abilities/Ability.gd" id="1"]
[ext_resource type="Script" path="res://Abilities/TargetingPatterns/LinePattern.gd" id="2"]
[ext_resource type="Script" path="res://Abilities/AbilityEffects/DamageEffect.gd" id="3"]

[sub_resource type="Resource" id="targeting"]
script = ExtResource("2")
max_line_length = 6
stops_at_first_unit = true
pierce_count = 0

[sub_resource type="Resource" id="damage"]
script = ExtResource("3")
amount = 30
damage_type = "ice"

[resource]
script = ExtResource("1")
ability_name = "Ice Lance"
description = "Fire a lance of ice in a line for 30 damage."
energy_cost = 20
cooldown_turns = 2
range = 6
targeting_pattern = SubResource("targeting")
effects = Array[Resource]([SubResource("damage")])
ai_priority = 65
```

### Method 2: Assign Ability to Unit in Editor

1. Open unit scene (e.g., `Units/Unit.tscn`)
2. Select unit node
3. In Inspector → Abilities group → Abilities array
4. Click "Add Element"
5. Drag ability resource file into array slot
6. Save scene

### Method 3: Add Ability at Runtime

```gdscript
# In GameBoard._ready() or similar
var fireball = preload("res://Abilities/Examples/Fireball.tres")
player_unit.learn_ability(fireball)
```

---

## Architecture Benefits

### ✅ Component-Based Composition
- Abilities built from reusable effects
- No inheritance hell
- Mix and match effects freely

### ✅ Data-Driven Design
- Create abilities without code
- Hot-reload during development
- Easy to balance (change numbers in resources)
- Designers can create abilities

### ✅ Clean Integration
- Works with existing Action system
- StatusEffect integration
- EventBus signals
- TurnManager hooks

### ✅ Future-Proof
- Easy to add new TargetingPatterns
- Easy to add new AbilityEffects
- Easy to add Conditions and Modifiers
- Supports runtime modification

---

## Testing the System

### Quick Test (Manual)

1. Open `Main.tscn`
2. Select player unit (Bear, Cat, or Squirrel)
3. In Inspector → Abilities → Abilities array
4. Add "Magic Missile" ability
5. Play scene
6. On player turn, energy should regenerate
7. Unit can use ability if energy is available

### Integration Test

To test abilities in gameplay, you'll need to:
1. Add UI for ability selection (future Phase 5)
2. Modify GameBoard to handle ability actions (future Phase 5)
3. Add targeting visualization (future Phase 2)

---

## What's Next: Phase 2

Phase 2 will focus on **Targeting & AoE Visualization**:

1. **Targeting Overlay** - Visual indicator showing valid targets
2. **AoE Preview** - Show affected cells when hovering over target
3. **Ability Cursor Mode** - Special cursor state for targeting abilities
4. **Range Indicators** - Show ability range on board
5. **More Targeting Patterns** - Cone, Cross, Chain, etc.

---

## File Structure

```
Abilities/
├── Ability.gd                          # Base ability class
├── AbilityConditions/
│   └── AbilityCondition.gd             # Condition base class
├── AbilityEffects/
│   ├── AbilityEffect.gd                # Effect base class
│   ├── ApplyStatusEffect.gd            # Apply status effect
│   ├── DamageEffect.gd                 # Damage effect
│   ├── HealEffect.gd                   # Heal effect
│   └── MoveEffect.gd                   # Movement effect
├── AbilityModifiers/
│   └── AbilityModifier.gd              # Modifier base class
├── TargetingPatterns/
│   ├── TargetingPattern.gd             # Pattern base class
│   ├── CircleAoEPattern.gd             # AoE pattern
│   ├── LinePattern.gd                  # Line pattern
│   └── SingleTargetPattern.gd          # Single target
└── Examples/
    ├── Fireball.tres                   # Example: AoE + status
    ├── MagicMissile.tres               # Example: Single target
    └── TeleportStrike.tres             # Example: Move + damage

Actions/
└── AbilityAction.gd                    # Action integration

StatusEffects/
└── BurnEffect.gd                       # 🆕 Fire DoT effect

Units/
└── Unit.gd                             # ✅ Updated with abilities

GameBoard/
└── TurnManager.gd                      # ✅ Updated with energy/cooldowns

autoload/
└── EventBus.gd                         # ✅ Updated with ability signals
```

---

## Summary

**Phase 1: Foundation** is **complete**! ✅

The ability system now has:
- ✅ Core architecture (Ability, TargetingPattern, AbilityEffect)
- ✅ Unit integration (energy, abilities array, management methods)
- ✅ TurnManager integration (regen, cooldowns)
- ✅ EventBus signals (ability lifecycle events)
- ✅ Example abilities (Magic Missile, Fireball, Teleport Strike)
- ✅ Data-driven resource creation

The system is ready for Phase 2 (Targeting & Visualization) when you're ready to proceed!

---

*Phase 1 completed: 2026-01-13*
*Total classes created: 15*
*Total example abilities: 3*

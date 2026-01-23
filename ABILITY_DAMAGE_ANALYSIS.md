# Godot Tactical RPG - Ability System & Damage Mechanics Analysis

**Date**: January 2026  
**Project**: div22d - Tactical RPG Movement System  
**Godot Version**: 4.5

---

## Table of Contents

1. [System Overview](#system-overview)
2. [Unit Stats & Combat System](#unit-stats--combat-system)
3. [Ability System Architecture](#ability-system-architecture)
4. [Damage System & Execution Flow](#damage-system--execution-flow)
5. [Status Effect System](#status-effect-system)
6. [Turn-Based Integration](#turn-based-integration)
7. [Complete Damage Flow Diagram](#complete-damage-flow-diagram)
8. [How to Implement a Defend Ability](#how-to-implement-a-defend-ability)

---

## System Overview

This system is built on **composition and loose coupling**:

- **Abilities** (data-driven resources) composed of **TargetingPatterns** and **AbilityEffects**
- **StatusEffects** (buffs/debuffs) applied to units that modify stats and behaviors
- **DamageEffect** executes damage through a query system supporting modifiers (relics, etc.)
- **DefensiveStanceEffect** already implements damage reduction (your reference implementation!)
- **TurnManager** orchestrates turn order using speed-based initiative

**Key Philosophy**: Effects compose with units, not inherit. Status effects are applied/removed dynamically.

---

## Unit Stats & Combat System

### File: `/Users/ruben/div22d/Units/Unit.gd`

#### Base Combat Stats

```gdscript
# Line 24-35: Combat stats defined on Unit
@export_range(1, 10) var speed: int = 5              # Initiative (higher = acts first)
@export var max_health: int = 10
var current_health: int = 10

@export var attack: int = 1                           # Physical attack power
@export_range(0, 100) var crit_chance: int = 10       # Critical hit percentage

@export var move_range := 6                           # Movement distance in cells
@export var move_speed := 600.0                       # Pixels/second animation speed
```

#### Unit Stat Modifiers (Status Effects)

**Method: `get_effective_speed()` (Line 240-245)**
- Iterates through `status_effects` array
- Applies `speed_modifier` from each effect
- Returns `max(1, total_speed)` to ensure minimum speed

**Method: `get_effective_attack()` (Line 258-275)**
- Base attack + sum of `attack_modifier` from all status effects
- Returns `max(0, total_attack)` to prevent negative damage
- Includes debug printing in debug builds

**Method: `get_effective_move_range()` (Line 248-255)**
- Base move_range + sum of `movement_modifier` from status effects
- Checks `prevents_movement` flag from any effect - if true, returns 0 (rooted)
- Returns `max(0, total_range)`

#### Key Insight: Stat Modification Pattern

All effective stat calculations follow this pattern:
```gdscript
var effective_stat = base_stat
for effect in status_effects:
    effective_stat += effect.stat_modifier
    if effect.prevents_X:
        return 0  # Override if behavior flag set
return max(minimum, effective_stat)
```

---

## Ability System Architecture

### File: `/Users/ruben/div22d/Abilities/Ability.gd`

#### Core Ability Structure

```gdscript
# Basic info
@export var ability_name: String = "Unnamed Ability"
@export var description: String = ""
@export var icon: Texture = null
@export var tags: Array[String] = []  # "fire", "ranged", "melee", "aoe", "buff", etc.

# Resource costs
@export var action_point_cost: int = 2
@export var cooldown_turns: int = 0
var current_cooldown: int = 0

# Range & targeting
@export var range: int = 1
@export var requires_line_of_sight: bool = false
@export var targeting_pattern: TargetingPattern = null  # Defines valid targets

# Visuals
@export var projectile_sprite: SpriteFrames = null
@export var impact_sprite: SpriteFrames = null

# Effects - THE CORE OF THE ABILITY
@export var effects: Array[AbilityEffect] = []  # Each effect applies its impact
@export var conditions: Array[AbilityCondition] = []
@export var modifiers: Array[AbilityModifier] = []

# AI behavior
@export var ai_priority: int = 50
```

**Key Concept**: An ability is just a container of **effects** with targeting info. The effects do the actual work.

#### Ability Execution Flow

**Method: `execute(actor: Unit, target_cell: Vector2, game_board)` (Line 105-241)**

```
1. Build GameState snapshot (for spatial queries)
   └─> GameState.new(all_units, grid, round_number)

2. Validate ability can be used
   └─> can_use(actor, game_state)
       ├─> Check cooldown
       ├─> Check action points (PlayerUnit only)
       └─> Check custom conditions

3. [OPTIONAL] MOVEMENT PHASE (for movement-based abilities like Swipe)
   └─> targeting_pattern.requires_movement_to(target_cell, actor.cell)
       └─> If true: move actor to target_cell first

4. PAY COSTS
   ├─> Spend action points (PlayerUnit only)
   └─> Set cooldown

5. PLAY ANIMATIONS
   ├─> Check if self-buff (range == 0 and no damage effects)
   ├─> If self-buff and defensive: play "defend" animation (if available)
   └─> Otherwise: play "attack" animation toward target

6. SPAWN VISUAL EFFECTS
   ├─> Projectile: travels from caster to target
   └─> Impact: plays at target location(s)

7. GET AFFECTED CELLS
   └─> targeting_pattern.get_affected_cells(target_cell, actor.cell, game_state)
       ├─> Single target
       ├─> AoE (circle, line, arc, etc.)
       └─> Custom patterns

8. EXECUTE ALL EFFECTS
   ├─> For each affected cell:
   │   ├─> Get unit at cell
   │   └─> For each effect:
   │       └─> effect.execute(actor, target_unit, game_state, game_board)
   │           (This is where DAMAGE and STATUS EFFECTS happen!)
   └─> Collect hit_units array

9. EMIT EVENTS
   ├─> EventBus.ability_used.emit(actor, ability, hit_units)
   └─> Break stealth if applicable

10. RETURN
```

#### Getting Valid Targets

**Method: `get_valid_targets(actor: Unit, game_state: GameState)` (Line 78-86)**

```gdscript
if not targeting_pattern:
    return []

var effective_range = _get_effective_range(actor)  # Includes relic modifiers!
return targeting_pattern.get_valid_targets(actor.cell, actor, game_state, effective_range)
```

#### Getting Affected Cells (for AoE abilities)

**Method: `get_affected_cells(target_cell, caster_cell, game_state, caster)` (Line 95-99)**

Delegates to targeting pattern:
```gdscript
return targeting_pattern.get_affected_cells(
    target_cell,
    caster_cell,
    game_state,
    caster,  # For querying modifiers like AoE size
    self
)
```

---

## Damage System & Execution Flow

### File: `/Users/ruben/div22d/Abilities/AbilityEffects/DamageEffect.gd`

#### Damage Calculation with Full Modifier Support

**Method: `execute(caster: Unit, target: Unit, game_state, game_board)` (Line 12-110)**

```
STEP 1: Calculate Base Damage
├─> damage = amount (exported)
├─> If scales_with_stat == "attack":
│   └─> damage += caster.get_effective_attack()  ← Includes buffs!
└─> base_damage = float(damage)

STEP 2: Apply Offensive Modifiers (via ModifierSystem/Relics)
└─> modified_damage = ModifierSystem.query_value(
        ModifierQuery.Type.DAMAGE,
        base_damage,
        context  ← includes caster, target, ability_tags, damage_type
    )

STEP 3: Calculate Critical Hit
├─> Query crit_chance (with modifiers)
├─> Roll dice: crit_roll = randi() % 100
├─> If crit_roll < crit_chance:
│   ├─> is_crit = true
│   └─> modified_damage *= ModifierSystem.query_value(
│           ModifierQuery.Type.CRIT_MULTIPLIER,
│           1.5,  ← Default 1.5x
│           context
│       )
└─> final_damage = int(modified_damage)

STEP 4: Create and Emit Event (Before Damage)
├─> damage_event = DamageEvent.new(caster, target, final_damage, 0)
├─> damage_event.is_crit = is_crit
├─> damage_event.context = context
└─> EventBus.before_damage_applied.emit(damage_event)

STEP 5: Check if Cancelled
└─> if damage_event.is_cancelled():
        return  ← Damage blocked!

STEP 6: Apply Defensive Modifiers (Target's Perspective)
└─> damage_after_defense = ModifierSystem.query_value(
        ModifierQuery.Type.DAMAGE_TAKEN,  ← This is where DefensiveStanceEffect works!
        float(damage_event.final_damage),
        target_context  ← includes target, is_crit
    )

STEP 7: Actually Deal Damage (IMPORTANT!)
└─> target.take_damage(damage_event.final_damage)

STEP 8: Emit Events (After Damage)
├─> EventBus.after_damage_applied.emit(damage_event)
└─> EventBus.unit_damaged.emit(target, final_damage, caster, damage_type)
```

### File: `/Users/ruben/div22d/Units/Unit.gd` - `take_damage()`

**Method: `take_damage(amount: int, attacker: Unit, is_critical: bool)` (Line 278-305)**

```gdscript
func take_damage(amount: int, attacker: Unit = null, is_critical: bool = false) -> void:
    # STEP 1: Apply damage reduction from DefensiveStanceEffect
    var final_damage = amount
    for effect in status_effects:
        if effect is DefensiveStanceEffect:
            var reduction = effect.calculate_damage_reduction(final_damage)
            final_damage -= reduction
            if OS.is_debug_build():
                print("[Unit] ", unit_name, "'s Defensive Stance blocked ", reduction, " damage")

    # STEP 2: Clamp to 0 minimum
    final_damage = max(0, final_damage)

    # STEP 3: Reduce health
    current_health = max(0, current_health - final_damage)

    # STEP 4: Spawn damage number (UI feedback)
    _spawn_damage_number(final_damage, is_critical, false)

    # STEP 5: Play shake and flash effects
    _shake_sprite()
    _flash_white()

    # STEP 6: Emit event
    EventBus.emit_signal("unit_damaged", self, final_damage, attacker, "physical")

    # STEP 7: Check if dead
    if current_health == 0:
        die(attacker)
```

#### Key Insight: Two Defensive Layers

1. **DamageEffect Query Layer** (Line 95-99)
   - Runs `ModifierQuery.Type.DAMAGE_TAKEN` before `take_damage()` is called
   - Relics can intercept here
   - Most flexible for different damage types

2. **StatusEffect Layer** (Unit.take_damage(), Line 280-287)
   - Specifically checks for `DefensiveStanceEffect`
   - Calls `calculate_damage_reduction()` method
   - Direct, immediate damage reduction

---

## Status Effect System

### File: `/Users/ruben/div22d/StatusEffects/StatusEffect.gd`

#### Base StatusEffect Structure

```gdscript
@export var effect_name: String = "Effect"
@export var description: String = ""
@export var icon: Texture
@export var duration: int = 3  # Turns (-1 = permanent)
@export var is_buff: bool = true

# ==== STAT MODIFIERS ====
@export var speed_modifier: int = 0           # Added to unit's speed
@export var attack_modifier: int = 0          # Added to unit's attack
@export var movement_modifier: int = 0        # Added to unit's move_range

# ==== BEHAVIOR FLAGS ====
@export var prevents_action: bool = false     # Stun/frozen check
@export var prevents_movement: bool = false   # Rooted check

# ==== PER-TURN EFFECTS ====
@export var damage_per_turn: int = 0          # Applied at turn start
@export var heal_per_turn: int = 0            # Applied at turn start
```

#### Status Effect Lifecycle

**1. Applied to Unit**
```gdscript
func on_applied(unit: Unit) -> void:
    print("[StatusEffect] ", effect_name, " applied to ", unit.unit_name)
    EventBus.emit_signal("status_effect_applied", unit, effect_name, duration)
```
Called when `unit.add_status_effect(effect)` is invoked.

**2. Turn Start Processing** (TurnManager.advance_turn(), Line 88-89)
```gdscript
# Each unit's status effects are processed at TURN START
next_unit.process_status_effects_start_turn()
```

Calls `on_turn_start()` on each effect:
```gdscript
func on_turn_start(unit: Unit) -> void:
    # Apply damage over time
    if damage_per_turn > 0:
        unit.take_damage(damage_per_turn)
        EventBus.emit_signal("status_effect_triggered", unit, effect_name, -damage_per_turn)
    
    # Apply heal over time
    if heal_per_turn > 0:
        unit.heal(heal_per_turn)
        EventBus.emit_signal("status_effect_triggered", unit, effect_name, heal_per_turn)
```

**3. Turn End Processing** (TurnManager.advance_turn(), Line 60-61)
```gdscript
# Previous unit's status effects are processed at TURN END
previous_unit.process_status_effects_end_turn()
```

Calls `on_turn_end()` on each effect:
```gdscript
func on_turn_end(unit: Unit) -> void:
    # Decrease duration
    if duration > 0:
        duration -= 1
    
    # Check if expired
    if is_expired():
        EventBus.emit_signal("status_effect_expired", unit, effect_name)
```

**4. Expiration Check**
```gdscript
func is_expired() -> bool:
    return duration == 0
```

After `on_turn_end()`, unit filters out expired effects:
```gdscript
# In Unit.process_status_effects_end_turn() (Line 419)
status_effects = status_effects.filter(func(e): return not e.is_expired())
```

---

### Existing Status Effects

#### DefensiveStanceEffect (Your Reference!)

**File**: `/Users/ruben/div22d/StatusEffects/DefensiveStanceEffect.gd`

```gdscript
class_name DefensiveStanceEffect
extends StatusEffect

@export_range(0, 100) var damage_reduction_percent: int = 50  # Blocks 50% damage

func _init(reduction: int = 50, turns: int = 3) -> void:
    effect_name = "Defensive Stance"
    description = "Taking " + str(reduction) + "% less damage"
    duration = turns
    is_buff = true
    damage_reduction_percent = reduction
    icon = load("res://UI Elements/Icons/Icon_04.png")

func calculate_damage_reduction(incoming_damage: int) -> int:
    var reduction = int(incoming_damage * damage_reduction_percent / 100.0)
    return reduction
```

**Applied via Ability**: `/Users/ruben/div22d/Abilities/Player/Support/DefensiveStance.tres`

The ability resource uses `ApplyStatusEffect` effect to apply the buff.

#### HasteEffect

```gdscript
func _init(speed_bonus: int = 3, turns: int = 3) -> void:
    effect_name = "Haste"
    description = "Increased speed"
    duration = turns
    is_buff = true
    speed_modifier = speed_bonus  # ← Gets added to get_effective_speed()
```

#### PoisonEffect

```gdscript
func _init(damage: int = 1, turns: int = 3) -> void:
    effect_name = "Poison"
    description = "Takes damage each turn"
    duration = turns
    is_buff = false
    damage_per_turn = damage  # ← Applied in on_turn_start()
```

#### StunEffect

```gdscript
func _init(turns: int = 1) -> void:
    effect_name = "Stun"
    description = "Cannot act"
    duration = turns
    is_buff = false
    prevents_action = true  # ← Checked in can_act()
```

#### VulnerableEffect

```gdscript
class_name VulnerableEffect
extends StatusEffect

@export_range(0, 100) var damage_increase_percent: int = 50

func _init(increase: int = 50, turns: int = 2) -> void:
    effect_name = "Vulnerable"
    description = "Taking " + str(increase) + "% more damage"
    duration = turns
    is_buff = false
    damage_increase_percent = increase
```

**Note**: VulnerableEffect uses the ModifierSystem to register damage modifiers:
```gdscript
func _on_activate() -> void:
    var mod = Modifier.new()
    mod.query_type = ModifierQuery.Type.DAMAGE_TAKEN
    mod.modifier_type = Modifier.ModifierType.PERCENT_ADD
    mod.value = float(damage_increase_percent)
    ModifierSystem.add_modifier(owner, mod)
```

---

## Turn-Based Integration

### File: `/Users/ruben/div22d/GameBoard/TurnManager.gd`

#### Initiative Queue System

**Initialization** (Line 25-44)
```gdscript
func initialize(units: Array) -> void:
    initiative_queue.clear()
    current_unit_index = 0
    round_number = 1
    
    # Add all units
    for unit in units:
        if unit is Unit:
            initiative_queue.append(unit)
    
    # Sort by speed (descending), player units first on ties
    _sort_initiative_queue()
    
    emit_signal("initiative_order_changed", initiative_queue)
```

**Turn Advancement** (Line 56-111)
```gdscript
func advance_turn() -> void:
    var previous_unit = get_current_unit()
    
    if previous_unit:
        # 1. Process previous unit's status effects END
        previous_unit.process_status_effects_end_turn()
        
        emit_signal("turn_ended", previous_unit)
        print("[TurnManager] Turn ended: ", previous_unit.unit_name)
    
    # 2. Move to next unit
    current_unit_index += 1
    
    # 3. Check round completion
    if current_unit_index >= initiative_queue.size():
        current_unit_index = 0
        round_number += 1
        emit_signal("round_completed", round_number)
    
    # 4. Start new turn
    var next_unit = get_current_unit()
    if next_unit:
        # 5. Check if alive
        if not next_unit.is_alive():
            print("[TurnManager] ", next_unit.unit_name, " is dead! Skipping...")
            advance_turn()  # Recursive skip
            return
        
        # 6. Process next unit's status effects START
        next_unit.process_status_effects_start_turn()
        
        # 7. For PlayerUnit: restore action points and tick cooldowns
        if next_unit is PlayerUnit:
            next_unit.restore_action_points()
            next_unit.tick_ability_cooldowns()
        
        # 8. Check if can act (not stunned)
        if not next_unit.can_act():
            print("[TurnManager] ", next_unit.unit_name, " is stunned! Skipping...")
            advance_turn()  # Recursive skip
            return
        
        # 9. Emit turn_started signal
        emit_signal("turn_started", next_unit)
```

#### Turn Flow Diagram

```
┌─────────────────────┐
│   TURN STARTS       │
└──────────┬──────────┘
           │
           ▼
┌─────────────────────────────────────────┐
│ Previous Unit: process_status_effects   │
│   - Call on_turn_end() on each effect   │
│   - Decrease duration counters          │
│   - Remove expired effects              │
└──────────┬──────────────────────────────┘
           │
           ▼
┌──────────────────────────────┐
│ Move to next unit in queue   │
│ Check if reached end of turn │
│ (increment round if so)      │
└──────────┬───────────────────┘
           │
           ▼
┌──────────────────────────────┐
│ Check if unit is alive       │
│ (skip if dead)               │
└──────────┬───────────────────┘
           │
           ▼
┌──────────────────────────────┐
│ New Unit: process_status     │
│ effects_start_turn()         │
│   - Call on_turn_start()     │
│   - Apply damage_per_turn    │
│   - Apply heal_per_turn      │
└──────────┬───────────────────┘
           │
           ▼
┌──────────────────────────────┐
│ Check can_act()              │
│ (skip if stunned)            │
└──────────┬───────────────────┘
           │
           ▼
┌──────────────────────────────┐
│ UNIT'S TURN EXECUTES         │
│ - Player: wait for input     │
│ - Enemy: execute AI action   │
└──────────┬───────────────────┘
           │
           ▼
┌──────────────────────────────┐
│ turn_manager.advance_turn()  │
│ (cycle continues...)         │
└──────────────────────────────┘
```

---

## Complete Damage Flow Diagram

```
┌────────────────────────────────────────────────────────────────┐
│                     ABILITY EXECUTION START                    │
│                   (Ability.execute() called)                   │
└─────────────────────────────┬──────────────────────────────────┘
                              │
                              ▼
                  ┌─────────────────────────┐
                  │  Build GameState       │
                  │ (spatial snapshot)      │
                  └────────────┬────────────┘
                               │
                               ▼
                  ┌─────────────────────────┐
                  │ can_use() check         │
                  │ - cooldown             │
                  │ - action points        │
                  │ - conditions           │
                  └────────────┬────────────┘
                               │
                         ┌─────┴─────┐
                         │ (failed?)  │
                         └──NO   YES──┘
                            │      │
                            │      └──→ ability_failed signal
                            │           (STOP)
                            │
                            ▼
         ┌──────────────────────────────────────┐
         │ [OPTIONAL] Movement Phase            │
         │ (if movement_based ability)          │
         │ - Move actor to target_cell first    │
         └─────────────┬──────────────────────┘
                       │
                       ▼
         ┌──────────────────────────────────────┐
         │ Pay Costs                            │
         │ - Spend action points (PlayerUnit)   │
         │ - Set cooldown                       │
         └─────────────┬──────────────────────┘
                       │
                       ▼
         ┌──────────────────────────────────────┐
         │ Play Animations                      │
         │ - "defend" for self-buffs (optional) │
         │ - "attack" for damage abilities      │
         └─────────────┬──────────────────────┘
                       │
                       ▼
         ┌──────────────────────────────────────┐
         │ Spawn Visual Effects                 │
         │ - Projectile (travels to target)     │
         │ - Impact (at target location)        │
         └─────────────┬──────────────────────┘
                       │
                       ▼
         ┌──────────────────────────────────────┐
         │ Get Affected Cells via Targeting     │
         │ Pattern                              │
         │ - Single target                      │
         │ - AoE circle/line/arc                │
         │ - Custom patterns                    │
         └─────────────┬──────────────────────┘
                       │
                       ▼
         ┌──────────────────────────────────────┐
         │ For Each Affected Cell:              │
         │ - Find unit at cell                  │
         │ - Execute ALL ability effects       │
         └─────────────┬──────────────────────┘
                       │
    ┌──────────────────┴──────────────────┐
    │ FOR EACH ABILITY EFFECT              │
    └──────────────────┬──────────────────┘
                       │
        ┌──────────────┴──────────────┐
        │                             │
        ▼                             ▼
    ┌─────────────────────┐   ┌───────────────────┐
    │ DamageEffect        │   │ ApplyStatusEffect │
    │ execute()           │   │ execute()         │
    └────────┬────────────┘   └────────┬──────────┘
             │                         │
             ▼                         ▼
    ┌─────────────────────────────────────────┐
    │ DamageEffect: Calculate Damage          │
    ├─────────────────────────────────────────┤
    │ 1. base_damage = amount                 │
    │    + (scale_with_stat == "attack" ?    │
    │       caster.get_effective_attack() : 0)│
    │                                         │
    │ 2. Offensive Modifiers (Relics!)        │
    │    modified_damage =                    │
    │      ModifierSystem.query_value(        │
    │        DAMAGE, base_damage, context)    │
    │                                         │
    │ 3. Critical Hit Roll                    │
    │    if rand() < crit_chance:            │
    │      modified_damage *= 1.5x            │
    │      is_crit = true                     │
    │                                         │
    │ 4. final_damage = int(modified_damage)  │
    └────────┬──────────────────────────────┘
             │
             ▼
    ┌─────────────────────────────────────────┐
    │ Emit before_damage_applied Event        │
    │ (relics can intercept/modify!)          │
    └────────┬──────────────────────────────┘
             │
             ▼
    ┌─────────────────────────────────────────┐
    │ Check if Damage Cancelled               │
    │ (via event listener)                    │
    └──────┬──────────────────┬──────────────┘
           │                  │
        YES│                  │NO
           │                  │
           ▼                  ▼
      (STOP)              ┌───────────────────┐
                          │ Apply Defensive   │
                          │ Modifiers         │
                          │ (Target's Side)   │
                          └────────┬──────────┘
                                   │
                                   ▼
                        ┌──────────────────────────┐
                        │ damage_after_defense =   │
                        │ ModifierSystem.query(    │
                        │   DAMAGE_TAKEN,          │
                        │   damage,                │
                        │   target_context)        │
                        │                          │
                        │ final_damage =           │
                        │   max(0, result)         │
                        └────────┬─────────────────┘
                                 │
                                 ▼
                    ┌──────────────────────────┐
                    │ target.take_damage()     │
                    │ (NOW ACTUAL DAMAGE!)     │
                    └────────┬─────────────────┘
                             │
                             ▼
    ┌────────────────────────────────────────────┐
    │ Unit.take_damage() Implementation          │
    ├────────────────────────────────────────────┤
    │ 1. Check DefensiveStanceEffect             │
    │    final_damage -= reduction               │
    │                                            │
    │ 2. Clamp to 0 minimum                      │
    │    final_damage = max(0, final_damage)    │
    │                                            │
    │ 3. Reduce health                           │
    │    current_health -= final_damage          │
    │                                            │
    │ 4. Spawn damage number UI                  │
    │ 5. Play shake/flash effects                │
    │                                            │
    │ 6. Emit unit_damaged event                 │
    │                                            │
    │ 7. Check if dead (current_health == 0)    │
    │    └─> call die() if so                   │
    └────────┬─────────────────────────────────┘
             │
             ▼
    ┌─────────────────────────────────┐
    │ Emit after_damage_applied Event │
    │ (relics can react!)             │
    └─────────────────────────────────┘
    
    ┌─────────────────────────────────┐
    │ ApplyStatusEffect: Apply Buff    │
    │ execute()                        │
    ├─────────────────────────────────┤
    │ 1. Create copy of status_effect │
    │ 2. Query effective duration     │
    │    (relics can modify!)         │
    │ 3. target.add_status_effect()   │
    │    └─> effect.on_applied()      │
    │        (called immediately!)    │
    │ 4. Emit status_effect_applied   │
    │    event                        │
    └─────────────────────────────────┘
                │
                └──────────┬─────────────────┐
                           │                 │
                   [Effects chain]      [Remaining Effects]
                           │                 │
                           └────────┬────────┘
                                    │
                                    ▼
        ┌───────────────────────────────────────────┐
        │ Collect hit_units array                   │
        │ Emit ability_used signal                  │
        │ Break stealth if applicable               │
        └───────────────────────────────────────────┘
                            │
                            ▼
        ┌───────────────────────────────────────────┐
        │ ABILITY EXECUTION COMPLETE                │
        └───────────────────────────────────────────┘
```

---

## How to Implement a Defend Ability

Based on the existing system, here's how to create a new "Defend" ability that introduces defense mechanics:

### Option 1: Simple Defense Buff (Recommended First)

Create a new StatusEffect similar to DefensiveStanceEffect but simpler:

```gdscript
# StatusEffects/DefenseBuff.gd
class_name DefenseBuffEffect
extends StatusEffect

@export_range(0, 100) var damage_reduction_percent: int = 40

func _init(reduction: int = 40, turns: int = 2) -> void:
    effect_name = "Protected"
    description = "Taking " + str(reduction) + "% less damage"
    duration = turns
    is_buff = true
    damage_reduction_percent = reduction
    icon = load("res://UI Elements/Icons/Icon_04.png")

func calculate_damage_reduction(incoming_damage: int) -> int:
    var reduction = int(incoming_damage * damage_reduction_percent / 100.0)
    return reduction
```

### Option 2: Defense Stat System (Recommended for Future)

Add a `defense` stat to Unit and modify damage calculations:

```gdscript
# In Unit.gd
@export var defense: int = 0  # Base armor/defense

@export_group("Defense")
@export var defense: int = 0  # Physical armor
@export_range(0, 100) var physical_resistance: int = 0  # % resistance

func get_effective_defense() -> int:
    var total_defense = defense
    for effect in status_effects:
        total_defense += effect.defense_modifier
    return max(0, total_defense)
```

Then in DamageEffect:

```gdscript
# Apply defensive stat when calculating damage_after_defense
var defense_reduction = target.get_effective_defense()
damage_after_defense -= defense_reduction
damage_after_defense = max(0, damage_after_defense)
```

### Option 3: Absorb Shield (Separate HP Pool)

Create a new status effect that absorbs damage first:

```gdscript
# StatusEffects/ShieldEffect.gd
class_name ShieldEffect
extends StatusEffect

var shield_value: int = 30  # HP of shield

func _init(shield_hp: int = 30, turns: int = 2) -> void:
    effect_name = "Shield"
    description = "Absorbs up to " + str(shield_hp) + " damage"
    duration = turns
    is_buff = true
    shield_value = shield_hp

func calculate_absorbed_damage(incoming_damage: int) -> int:
    var absorbed = min(shield_value, incoming_damage)
    shield_value -= absorbed
    
    # Remove effect if shield depleted
    if shield_value <= 0:
        duration = 0  # Mark as expired
    
    return absorbed
```

Then modify Unit.take_damage():

```gdscript
func take_damage(amount: int, attacker: Unit = null, is_critical: bool = false) -> void:
    var final_damage = amount
    
    # Check for shields first (absorb before reduction)
    for effect in status_effects:
        if effect is ShieldEffect:
            var absorbed = effect.calculate_absorbed_damage(final_damage)
            final_damage -= absorbed
    
    # Then apply DefensiveStanceEffect reduction
    for effect in status_effects:
        if effect is DefensiveStanceEffect:
            var reduction = effect.calculate_damage_reduction(final_damage)
            final_damage -= reduction
    
    # ... rest of take_damage()
```

### Step-by-Step Implementation

**1. Create the Ability File** (optional, if custom logic needed):
```gdscript
# Abilities/DefendAbility.gd
class_name DefendAbility
extends Ability

func _init() -> void:
    ability_name = "Defend"
    description = "Enter a defensive stance for 2 turns, reducing damage by 40%"
    action_point_cost = 2  # Costs 2 AP to use
    cooldown_turns = 2     # Can use again after 2 turns
    range = 0              # Self-targeted only
    ai_priority = 60
    tags = ["buff", "defense", "self"]
```

**2. Create the Ability Resource** (`Abilities/Player/Support/Defend.tres`):
```
[resource type="Resource" script_class="Ability"]

ability_name = "Defend"
description = "Enter a defensive stance for 2 turns, reducing damage by 40%"
icon = res://Abilities/ActionBarIcons/shield_icon.png
tags = ["buff", "defense", "self"]
action_point_cost = 2
cooldown_turns = 2
range = 0

# Targeting pattern - self only
targeting_pattern = SubResource("self_pattern")

# Effect - apply the status effect
effects = [SubResource("apply_defense_effect")]
```

**3. Assign to Unit in Scene**:
- Add to PlayerUnit's abilities array in Main.tscn
- Or load via code: `player_unit.abilities.append(load("res://Abilities/Player/Support/Defend.tres"))`

**4. Test the Flow**:
```
Player uses Defend ability
  ↓
ApplyStatusEffect executes
  ↓
DefenseBuffEffect applied to player unit
  ↓
Player takes damage next turn
  ↓
Unit.take_damage() checks for DefenseBuffEffect
  ↓
Damage reduced by 40%
  ↓
At end of player's turn, status effect duration decreases
  ↓
After 2 turns, effect expires
```

---

## Key Integration Points for Custom Abilities

### 1. To Add a New Damage Type

Modify DamageEffect's damage_type and use in damage calculation:

```gdscript
@export var damage_type: String = "physical"  # "fire", "ice", "lightning", etc.

# In execute():
var context = {
    "damage_type": damage_type,
    "element": damage_type
}

var modified_damage = ModifierSystem.query_value(
    ModifierQuery.Type.DAMAGE,
    base_damage,
    context
)
```

### 2. To Add Duration-Based Modifiers

Create a custom StatusEffect with `on_turn_start()` callback:

```gdscript
class_name CustomEffect
extends StatusEffect

func on_turn_start(unit: Unit) -> void:
    # Custom logic here (e.g., spawn particle effects)
    super.on_turn_start(unit)
```

### 3. To Add Ability Modifiers (Relics)

Use the ModifierSystem context:

```gdscript
var context = {
    "owner": caster,
    "ability": ability,
    "ability_tags": ability.tags  # Relics query these!
}

var effective_cost = ModifierSystem.query_value(
    ModifierQuery.Type.ABILITY_COST,
    float(ability.action_point_cost),
    context
)
```

---

## Event Signals Reference

All events emitted through **EventBus** (autoload):

### Damage Events
```gdscript
signal before_damage_applied(event: DamageEvent)      # Can intercept/modify
signal after_damage_applied(event: DamageEvent)       # Can react to
signal unit_damaged(unit: Unit, damage: int, attacker, damage_type: String)
```

### Ability Events
```gdscript
signal ability_used(actor: Unit, ability: Ability, hit_units: Array)
signal ability_failed(actor: Unit, ability: Ability, reason: String)
```

### Status Effect Events
```gdscript
signal status_effect_applied(unit: Unit, effect: StatusEffect, source: Unit)
signal status_effect_triggered(unit: Unit, effect_name: String, value: int)
signal status_effect_expired(unit: Unit, effect_name: String)
```

### Turn Events
```gdscript
signal turn_started(unit: Unit)
signal turn_ended(unit: Unit)
signal round_completed(round_num: int)
signal initiative_order_changed(queue: Array)
```

---

## Summary

### Critical Files

| Purpose | File Path |
|---------|-----------|
| Base Unit Class | `/Units/Unit.gd` |
| Base Ability | `/Abilities/Ability.gd` |
| Base StatusEffect | `/StatusEffects/StatusEffect.gd` |
| Damage Implementation | `/Abilities/AbilityEffects/DamageEffect.gd` |
| Apply Status Effect | `/Abilities/AbilityEffects/ApplyStatusEffect.gd` |
| Defensive Stance (Reference) | `/StatusEffects/DefensiveStanceEffect.gd` |
| TurnManager (Lifecycle) | `/GameBoard/TurnManager.gd` |
| EventBus (Global Events) | `/autoload/EventBus.gd` |

### Key Mechanics

1. **Damage Calculation**: DamageEffect → ModifierSystem → DAMAGE_TAKEN query → Unit.take_damage()
2. **Status Effects**: Applied via ApplyStatusEffect → on_applied() → duration tracked in on_turn_end()
3. **Stat Modifiers**: Calculated via `get_effective_X()` methods that iterate through status_effects
4. **Turn Processing**: TurnManager.advance_turn() → on_turn_end() → on_turn_start() → duration --
5. **Defensive Mechanics**: DefensiveStanceEffect.calculate_damage_reduction() called in Unit.take_damage()

### To Implement Defend Ability

1. ✅ Create DefenseBuffEffect extending StatusEffect
2. ✅ Set damage_reduction_percent export variable
3. ✅ Implement calculate_damage_reduction() method
4. ✅ Create ApplyStatusEffect pointing to the effect
5. ✅ Create Ability resource with ApplyStatusEffect
6. ✅ Add to unit's abilities
7. ✅ Test: damage taken should be reduced by percentage for N turns

---

**End of Analysis Document**

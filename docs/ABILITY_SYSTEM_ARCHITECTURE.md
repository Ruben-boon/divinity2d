# Ability System Architecture - Scalability Plan

## Executive Summary

This document proposes a **compositional, data-driven ability system** that enables infinite scalability for tactical RPG abilities without code changes. The system uses component-based design where complex abilities are built from simple, reusable effect components.

**Key Principle**: *Abilities are not coded, they are composed from building blocks.*

---

## Current Architecture Strengths

### ✅ What We Have (Good Foundation)
1. **Action System** (Command Pattern) - `Actions/Action.gd`
   - Base class with `can_execute()`, `execute()`, `get_valid_targets()`
   - Already used for MoveAction, AttackAction, WaitAction

2. **StatusEffect System** - `StatusEffects/StatusEffect.gd`
   - Stat modifiers (speed, attack, defense, movement)
   - Behavior flags (prevents_action, prevents_movement)
   - Turn-based processing (damage_per_turn, heal_per_turn)

3. **Intent System** - `Actions/Intents/Intent.gd`
   - Enemy attack previews
   - Dynamic visualization updates
   - Opportunity attack integration

4. **EventBus** - `autoload/EventBus.gd`
   - 40+ game-wide signals
   - Loose coupling between systems

5. **Movement Type System** - `GameBoard/MovementType.gd`
   - VOLUNTARY, FORCED, TELEPORT, ABILITY
   - Supports push/pull mechanics

### 🔴 Current Limitations
1. Abilities hardcoded in DecisionMaker
2. No player ability/skill system
3. No multi-target or AoE support
4. No cooldown/resource management
5. StatusEffects can't grant new abilities
6. No combo/reactive ability system
7. No visual effect system

---

## Proposed Architecture: Component-Based Ability System

### Core Principle: Composition Over Inheritance

Instead of:
```gdscript
class FireballAbility extends Ability:
    func execute():
        # Hardcoded fireball logic
```

We use:
```gdscript
# Fireball.tres (Resource file)
Ability:
  name = "Fireball"
  cost = 20
  cooldown = 3
  targeting = CircleAoEPattern(radius=2, range=8)
  effects = [
    DamageEffect(amount=50, type="fire"),
    ApplyStatusEffect(effect=BurnEffect(duration=3))
  ]
```

---

## System Architecture

### Layer 1: Ability Foundation

```
Ability (extends Action, extends Resource)
├── ability_name: String
├── description: String
├── icon: Texture
├── cost: int (mana/energy)
├── cooldown_turns: int
├── current_cooldown: int
├── range: int
├── requires_line_of_sight: bool
├── targeting_pattern: TargetingPattern
├── effects: Array[AbilityEffect]
├── conditions: Array[AbilityCondition]
├── modifiers: Array[AbilityModifier]
│
├── can_use(actor, game_state) -> bool
├── get_valid_targets(actor, game_state) -> Array
├── get_affected_cells(target, game_state) -> Array
├── execute(actor, target, game_board) -> void
└── get_preview(actor, target, game_state) -> Dictionary
```

### Layer 2: Targeting Patterns (Strategy Pattern)

```
TargetingPattern (abstract)
├── SingleTarget - One unit
├── LinePattern - All units in line
├── ConePattern - Triangular area from caster
├── CircleAoEPattern - Radius around target point
├── CrossPattern - + shaped (4 directions)
├── DiagonalCrossPattern - X shaped (4 diagonals)
├── SelfTarget - Caster only
├── AlliesInRange - All allies in radius
├── EnemiesInRange - All enemies in radius
├── ChainPattern - Bounces between nearby units
└── CustomPattern - Define arbitrary shape

Each pattern implements:
  - get_valid_targets(caster, game_state) -> Array[Vector2]
  - get_affected_cells(target_cell, caster_cell) -> Array[Vector2]
  - visualize_pattern(caster_cell, game_board) -> void
```

### Layer 3: Ability Effects (Component Pattern)

```
AbilityEffect (abstract)
├── execute(caster, target, game_state) -> void
└── get_preview(caster, target, game_state) -> String

Concrete Effects:
├── DamageEffect
│   ├── amount: int
│   ├── damage_type: String (physical, fire, ice, etc.)
│   ├── can_crit: bool
│   └── scales_with: String (attack, level, etc.)
│
├── HealEffect
│   ├── amount: int
│   └── can_overheal: bool
│
├── MoveEffect (teleport, push, pull, swap)
│   ├── movement_type: MovementType
│   ├── direction: Vector2
│   ├── distance: int
│   ├── target_location: Vector2
│   └── ignores_obstacles: bool
│
├── ApplyStatusEffect
│   ├── status_effect: StatusEffect
│   └── duration_override: int
│
├── RemoveStatusEffect
│   ├── effect_name: String
│   └── remove_type: String (buff, debuff, all)
│
├── SummonEffect
│   ├── unit_scene: PackedScene
│   ├── summon_location: Vector2
│   └── duration: int
│
├── TransformEffect
│   ├── new_form: Unit
│   └── duration: int
│
├── TerrainEffect
│   ├── terrain_type: String (wall, fire, ice, etc.)
│   ├── duration: int
│   └── area: Array[Vector2]
│
├── ModifyStatEffect
│   ├── stat_name: String
│   ├── amount: int
│   └── duration: int
│
├── StealBuffEffect
│   ├── buff_type: String
│   └── transfer_duration: bool
│
└── ChainReactionEffect
    ├── next_ability: Ability
    └── conditions: Array[Condition]
```

### Layer 4: Ability Conditions (When can ability be used?)

```
AbilityCondition (abstract)
├── is_met(actor, target, game_state) -> bool

Concrete Conditions:
├── HealthThresholdCondition
│   ├── threshold: float (0.0 - 1.0)
│   └── comparison: String (below, above)
│
├── StatusCondition
│   ├── required_status: String
│   └── on_target: bool (target vs caster)
│
├── ResourceCondition
│   ├── resource_type: String (mana, energy)
│   └── min_amount: int
│
├── CooldownCondition
│   └── turns_remaining: int
│
├── PositionCondition
│   ├── min_distance: int
│   ├── max_distance: int
│   └── requires_adjacent: bool
│
└── ComboCondition
    ├── previous_ability: String
    └── within_turns: int
```

### Layer 5: Ability Modifiers (Enhance abilities)

```
AbilityModifier (Decorator Pattern)
├── modify(ability) -> Ability

Concrete Modifiers:
├── DamageModifier
│   ├── multiplier: float
│   └── flat_bonus: int
│
├── CooldownModifier
│   └── reduction: int
│
├── RangeModifier
│   └── bonus_range: int
│
├── CostModifier
│   └── cost_multiplier: float
│
├── AddEffectModifier
│   └── extra_effect: AbilityEffect
│
├── ChainModifier
│   ├── max_chains: int
│   └── damage_falloff: float
│
└── PiercingModifier
    └── pierce_count: int
```

### Layer 6: Reactive Abilities (Trigger System)

```
ReactiveAbility (extends Ability)
├── trigger_type: TriggerType
├── trigger_conditions: Array[Condition]
├── charges: int (how many times can trigger)
└── cooldown_after_trigger: int

TriggerType enum:
├── ON_DAMAGED
├── ON_HEALED
├── ON_MOVE
├── ON_ATTACK
├── ON_KILL
├── ON_ALLY_DAMAGED
├── ON_ENEMY_DAMAGED
├── ON_TURN_START
├── ON_TURN_END
├── ON_STATUS_APPLIED
└── ON_ABILITY_USED
```

---

## Integration with Existing Systems

### 1. Action System Integration
```
AbilityAction extends Action:
  - ability: Ability
  - Uses ability's can_use() for can_execute()
  - Uses ability's targeting_pattern for get_valid_targets()
  - Calls ability.execute() in execute()
```

### 2. Intent System Integration
```
AbilityIntent extends Intent:
  - Shows preview of ability effects
  - Visualizes AoE patterns
  - Works with existing opportunity attack system
```

### 3. StatusEffect Integration
```
StatusEffect gains new property:
  - granted_abilities: Array[Ability]

When status applied:
  - Add abilities to unit's available_abilities
When status expires:
  - Remove granted abilities
```

### 4. Unit Integration
```
Unit gains:
  - abilities: Array[Ability]
  - learned_abilities: Array[Ability]
  - equipped_abilities: Array[Ability] (limited slots)
  - ability_modifiers: Array[AbilityModifier]
  - mana/energy: int
  - max_mana: int
```

### 5. EventBus Integration
```
New signals:
  - ability_used(actor, ability, targets)
  - ability_failed(actor, ability, reason)
  - ability_modified(actor, ability, modifier)
  - reactive_ability_triggered(actor, ability, trigger)
```

---

## Data-Driven Ability Creation

### Example 1: Simple Fireball
```gdscript
# res://Abilities/Fireball.tres
[resource]
script = Ability
ability_name = "Fireball"
description = "Launch a ball of fire that explodes on impact"
icon = preload("res://Icons/fireball.png")
cost = 20
cooldown_turns = 3
range = 8
targeting_pattern = SubResource("CircleAoE_Fireball")
effects = [
    SubResource("Damage_50_Fire"),
    SubResource("ApplyBurn_3turns")
]
```

### Example 2: Chain Lightning
```gdscript
# res://Abilities/ChainLightning.tres
[resource]
script = Ability
ability_name = "Chain Lightning"
cost = 25
cooldown_turns = 4
range = 6
targeting_pattern = SubResource("ChainPattern_3jumps")
effects = [SubResource("Damage_30_Lightning")]
modifiers = [SubResource("ChainModifier_50percent_falloff")]
```

### Example 3: Defensive Counter
```gdscript
# res://Abilities/Riposte.tres
[resource]
script = ReactiveAbility
ability_name = "Riposte"
trigger_type = TriggerType.ON_DAMAGED
trigger_conditions = [SubResource("MeleeAttackCondition")]
charges = 1
effects = [SubResource("Damage_25_Physical")]
targeting_pattern = SubResource("AttackerTarget")
```

### Example 4: Teleport Strike
```gdscript
# res://Abilities/TeleportStrike.tres
[resource]
script = Ability
ability_name = "Teleport Strike"
cost = 30
range = 8
targeting_pattern = SubResource("SingleTarget")
effects = [
    SubResource("TeleportToTarget"),
    SubResource("Damage_40_Physical"),
    SubResource("ApplyStun_1turn")
]
```

---

## Scalability Examples

### Adding New Ability Types (Zero Code Changes)

**1. Add Ice Wall Ability**
- Create `IceWallTerrain.tres` (TerrainEffect resource)
- Create `IceWall.tres` (Ability resource)
- Assign LinePattern targeting
- Done! Playable immediately

**2. Add Berserk Buff**
- Create `BerserkEffect.tres` (StatusEffect resource)
  - Set attack_modifier = 10
  - Set defense_modifier = -5
- Create `Berserk.tres` (Ability resource)
  - Add ApplyStatusEffect(BerserkEffect)
- Done!

**3. Add Combo System**
- Create `ComboFinisher.tres` (Ability)
- Add ComboCondition(previous_ability="Setup", within_turns=1)
- Add DamageModifier(multiplier=2.0)
- Done! Combo works automatically

### Modifying Abilities at Runtime

```gdscript
# Talent/Equipment system
func apply_talent(unit: Unit, talent: Talent):
    match talent.name:
        "Improved Fireball":
            var fireball = unit.get_ability("Fireball")
            fireball.modifiers.append(DamageModifier.new(1.5))
            fireball.effects.append(ApplyStatusEffect.new(SlowEffect.new()))

        "Reduced Cooldowns":
            for ability in unit.abilities:
                ability.cooldown_turns = max(1, ability.cooldown_turns - 1)
```

---

## Visual System Integration

### AbilityVisualEffect (Future)
```
AbilityVisualEffect:
├── animation: AnimationPlayer
├── particles: GPUParticles2D
├── sound: AudioStream
├── screen_shake: float
├── camera_zoom: float
└── timing: float

Example:
  Fireball.visual_effect = FireballVisual.new()
    - Shows projectile
    - Plays explosion animation at impact
    - Screen shake on hit
```

---

## Implementation Phases

### Phase 1: Foundation (Core System)
1. Create Ability base class
2. Create TargetingPattern system
3. Create basic AbilityEffect types (Damage, Heal, Move)
4. Create AbilityAction integration
5. Add abilities array to Unit
6. Create simple UI for ability selection

### Phase 2: Targeting & AoE
1. Implement all TargetingPattern types
2. Create targeting preview overlay
3. Add AoE visualization
4. Integrate with cursor system

### Phase 3: Effects & Modifiers
1. Implement all AbilityEffect types
2. Create AbilityModifier system
3. Add AbilityCondition system
4. Create resource-based ability templates

### Phase 4: Reactive & Advanced
1. Implement ReactiveAbility system
2. Add combo/chain system
3. Create terrain effects
4. Add summoning system

### Phase 5: Resources & Progression
1. Add mana/energy system
2. Implement cooldown management
3. Create ability learning/unlocking
4. Add talent/modifier application

---

## Key Design Decisions

### Why Component-Based?
✅ **Pros:**
- Infinite combinations without code
- Easy to balance (change numbers in resources)
- Modifiers work on any ability
- Clear separation of concerns
- Easy to test individual components

❌ **Alternative (Inheritance):**
- Would need new class for each ability
- Hard to modify/combine abilities
- Code changes for every new ability
- Difficult to maintain

### Why Data-Driven Resources?
✅ **Pros:**
- Designers can create abilities without programming
- Hot-reload abilities during development
- Easy to mod/extend
- Version control friendly
- Can generate abilities procedurally

### Why Keep Existing Systems?
✅ **Integration:**
- Action system already works - extend it
- StatusEffect system perfect for ability effects
- Intent system shows ability previews
- EventBus triggers reactive abilities
- No breaking changes to existing code

---

## Questions to Address

### 1. **Ability Slots/Limits**
- How many abilities can a unit have equipped?
- Separate slots for passive vs active?
- Ultimate ability slot?

**Recommendation**: Start with 4 active + 2 passive slots

### 2. **Resource Management**
- Mana, Energy, or both?
- Regeneration per turn or on actions?
- Start full or empty?

**Recommendation**: Single "Energy" resource, regenerate 10 per turn, max 100

### 3. **Cooldown System**
- Per-ability or shared cooldowns?
- Cooldown groups (e.g., all teleports share cooldown)?

**Recommendation**: Per-ability cooldowns, optional groups

### 4. **AI Integration**
- How does AI decide which ability to use?
- Priority system or utility AI?

**Recommendation**: Each ability has `get_ai_priority()` method, AI picks highest

### 5. **Visual Effects**
- Built into abilities or separate system?
- Particle effects, animations, sounds?

**Recommendation**: Separate VisualEffect system, optional on abilities

### 6. **Terrain System**
- New layer or existing tilemap?
- Duration tracking?

**Recommendation**: New TerrainManager, separate from GameBoard

---

## Summary

This architecture enables:
- ✅ **Infinite scalability** - Add abilities without code
- ✅ **High flexibility** - Compose complex abilities from simple parts
- ✅ **Easy balancing** - Change numbers in resources
- ✅ **Modding support** - Players can create abilities
- ✅ **Clean integration** - Works with existing systems
- ✅ **Future-proof** - Easy to extend

**Next Steps:**
1. Review this document
2. Answer the 5 key questions
3. I'll implement Phase 1 (Foundation) if approved

---

*Document Version: 1.0*
*Author: Claude*
*Date: 2026-01-13*

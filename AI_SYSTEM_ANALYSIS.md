# AI System Analysis & Architecture Proposal

**Date**: January 2026
**Status**: 📋 PROPOSAL

---

## Current System Analysis

### Existing Components

#### 1. **AIController.gd** (Monolithic)
- **Behavior Enum**: `AGGRESSIVE`, `DEFENSIVE`, `SUPPORT`, `IDLE`
- **Hardcoded Logic**: `decide_action()` uses match statements
- **Intent System**: Separate logic for showing future attacks
- **Target Selection**: Simple "nearest enemy" pathfinding
- **Attack Logic**: Lowest HP targeting

**Strengths:**
✅ Simple and straightforward
✅ Works for basic AI
✅ Intent system is well-designed
✅ Integrates with GameState properly

**Weaknesses:**
❌ Not scalable - adding behaviors requires modifying AIController
❌ No composition - can't combine behaviors
❌ Stateless - can't remember past actions or track goals
❌ Limited decision making - simple if/else logic
❌ No utility scoring - can't evaluate trade-offs
❌ Unit-agnostic - all units use same logic
❌ Hard to test - tightly coupled to game systems

---

#### 2. **GameState.gd** (Excellent Foundation)
- Immutable snapshot approach ✅
- Spatial queries (units in range, distances) ✅
- Team-based filtering ✅
- Clean API ✅

**No changes needed** - this is well-designed!

---

#### 3. **Intent System** (IntentManager.gd)
- Decoupled from AI decision making ✅
- Shows future enemy actions ✅
- Handles opportunity attacks ✅
- Visual feedback integration ✅

**No changes needed** - keep as is!

---

## Problems to Solve

### 1. Scalability
- Adding new AI types requires editing core AIController
- No way to create unit-specific behaviors
- Can't easily create boss AI or special encounters

### 2. Flexibility
- Can't combine behaviors (e.g., "aggressive + support")
- No way to switch behaviors mid-combat
- Hard to create context-sensitive AI

### 3. Intelligence
- Simple nearest-target logic isn't tactical
- No threat assessment or risk evaluation
- Can't evaluate trade-offs (move vs attack, target priority)
- No positioning strategy (flanking, surrounding, kiting)

### 4. Testability
- Hard to unit test AI decisions
- Tightly coupled to GameBoard
- Can't easily simulate scenarios

### 5. Debugging
- Hard to understand why AI made a decision
- No way to trace decision logic
- Can't easily tune AI behavior

---

## Proposed Architecture: Modular Utility AI

### Design Principles

1. **Strategy Pattern**: Pluggable AI behaviors
2. **Utility AI**: Score-based decision making
3. **Evaluators**: Composable scoring functions
4. **Context**: Memory and state tracking
5. **Separation of Concerns**: Clear boundaries between systems

---

## Architecture Overview

```
┌─────────────────────────────────────────────────────────┐
│                      GameBoard                          │
│  (Owns AI execution, provides GameState)                │
└─────────────────┬───────────────────────────────────────┘
                  │
                  ▼
┌─────────────────────────────────────────────────────────┐
│                   AIController                          │
│  - Orchestrates AI decision making                      │
│  - Delegates to unit's AIBehavior                       │
│  - Provides AIContext with memory                       │
└─────────────────┬───────────────────────────────────────┘
                  │
                  ▼
          ┌───────┴────────┐
          │                │
          ▼                ▼
    ┌──────────┐    ┌──────────┐
    │Unit.ai   │    │AIContext │
    │Behavior  │◄───│(Memory)  │
    └────┬─────┘    └──────────┘
         │
         ▼
    ┌─────────────────────┐
    │  AIBehavior         │
    │  (Strategy Base)    │
    ├─────────────────────┤
    │ + decide_action()   │
    │ + evaluate_action() │
    │ + get_evaluators()  │
    └─────────┬───────────┘
              │
    ┌─────────┴──────────────────┐
    │                            │
    ▼                            ▼
┌────────────────┐      ┌────────────────┐
│AggressiveBehavior    │DefensiveBehavior│
│SupportBehavior│      │CustomBehavior  │
└────────┬───────┘      └────────┬───────┘
         │                       │
         │  Uses                 │
         ▼                       ▼
┌──────────────────────────────────────┐
│        AIEvaluator                   │
│  (Scoring Components)                │
├──────────────────────────────────────┤
│ + evaluate(action, context) -> float│
└──────────────────────────────────────┘
         │
    ┌────┴────────────────┬──────────┐
    │                     │          │
    ▼                     ▼          ▼
[TargetPriority]    [Threat]   [Positioning]
[HealthThreshold]   [Range]    [Support]
[Damage Output]     [Safety]   [Objectives]
```

---

## Core Components

### 1. AIBehavior (Base Class)

```gdscript
## Base class for all AI behaviors.
## Each behavior defines how a unit makes decisions.
class_name AIBehavior
extends Resource

## Human-readable name for this behavior.
@export var behavior_name: String = "Base Behavior"
@export var description: String = ""

## List of evaluators used by this behavior (set by subclasses).
var evaluators: Array[AIEvaluator] = []


## Main decision-making method.
## Returns best action dictionary based on scoring.
func decide_action(actor: Unit, context: AIContext) -> Dictionary:
    # Generate candidate actions
    var candidates = _generate_candidate_actions(actor, context)

    # Score each action using evaluators
    var best_action = null
    var best_score = -INF

    for action in candidates:
        var score = evaluate_action(action, actor, context)
        if score > best_score:
            best_score = score
            best_action = action

    return best_action if best_action else _get_default_action(actor)


## Scores an action using all evaluators.
func evaluate_action(action: Dictionary, actor: Unit, context: AIContext) -> float:
    var total_score = 0.0

    for evaluator in evaluators:
        var score = evaluator.evaluate(action, actor, context)
        total_score += score * evaluator.weight

    return total_score


## Generates list of possible actions.
func _generate_candidate_actions(actor: Unit, context: AIContext) -> Array:
    var actions = []

    # Add WAIT action
    actions.append({
        "type": AIController.ActionType.WAIT,
        "target_cell": actor.cell,
        "target_unit": null
    })

    # Add MOVE actions for each walkable cell
    for cell in context.walkable_cells:
        actions.append({
            "type": AIController.ActionType.MOVE,
            "target_cell": cell,
            "target_unit": null
        })

    # Add ATTACK actions for each attackable target
    for target in context.attackable_targets:
        actions.append({
            "type": AIController.ActionType.ATTACK,
            "target_cell": target.cell,
            "target_unit": target
        })

    # Add ABILITY actions (future)
    # for ability in actor.abilities:
    #     for target in ability.get_valid_targets(...):
    #         actions.append(...)

    return actions


## Default action when no good candidates.
func _get_default_action(actor: Unit) -> Dictionary:
    return {
        "type": AIController.ActionType.WAIT,
        "target_cell": actor.cell,
        "target_unit": null
    }
```

---

### 2. AIEvaluator (Base Class)

```gdscript
## Base class for AI action evaluators.
## Evaluators score how good an action is for a unit.
class_name AIEvaluator
extends Resource

## Name of this evaluator for debugging.
@export var evaluator_name: String = "Base Evaluator"

## Weight/importance of this evaluator (0.0-1.0).
@export var weight: float = 1.0


## Evaluates an action and returns a score (-1.0 to 1.0).
## Higher score = better action.
func evaluate(action: Dictionary, actor: Unit, context: AIContext) -> float:
    push_warning("AIEvaluator.evaluate() not implemented in ", evaluator_name)
    return 0.0


## Helper: Normalizes a value to 0.0-1.0 range.
func normalize(value: float, min_val: float, max_val: float) -> float:
    if max_val == min_val:
        return 0.5
    return clamp((value - min_val) / (max_val - min_val), 0.0, 1.0)


## Helper: Inverse normalize (lower value = higher score).
func inverse_normalize(value: float, min_val: float, max_val: float) -> float:
    return 1.0 - normalize(value, min_val, max_val)
```

---

### 3. AIContext (State & Memory)

```gdscript
## Context object containing state for AI decision making.
## Includes game state, cached queries, and unit memory.
class_name AIContext
extends RefCounted

## Current immutable game state.
var game_state: GameState

## Cached queries (performance optimization).
var walkable_cells: Array = []
var attackable_targets: Array = []
var visible_enemies: Array = []
var nearby_allies: Array = []

## Unit memory (persistent between turns).
var memory: Dictionary = {}
# Examples:
# - "last_damaged_by": Unit reference
# - "target_priority": Unit reference
# - "retreat_threshold": float (0.0-1.0)
# - "turns_since_combat": int
# - "preferred_position": Vector2

## Combat system reference.
var combat_system: CombatSystem


## Constructor.
func _init(p_game_state: GameState, p_combat_system: CombatSystem = null):
    game_state = p_game_state
    combat_system = p_combat_system


## Caches walkable cells for a unit.
func cache_walkable_cells(cells: Array) -> void:
    walkable_cells = cells


## Caches attackable targets for a unit.
func cache_attackable_targets(targets: Array) -> void:
    attackable_targets = targets


## Gets or creates memory value.
func get_memory(key: String, default_value = null):
    return memory.get(key, default_value)


## Sets memory value.
func set_memory(key: String, value) -> void:
    memory[key] = value


## Clears all memory.
func clear_memory() -> void:
    memory.clear()
```

---

## Example Implementations

### Aggressive Behavior

```gdscript
class_name AggressiveBehavior
extends AIBehavior


func _init():
    behavior_name = "Aggressive"
    description = "Focuses on dealing damage to enemies"

    # Add evaluators
    evaluators = [
        TargetHealthEvaluator.new(2.0),    # Prioritize low HP
        DistanceToTargetEvaluator.new(1.5), # Move closer
        DamageOutputEvaluator.new(2.0),     # Maximize damage
        SafetyEvaluator.new(0.5)            # Low concern for safety
    ]
```

---

### Defensive Behavior

```gdscript
class_name DefensiveBehavior
extends AIBehavior


func _init():
    behavior_name = "Defensive"
    description = "Protects allies and avoids danger"

    evaluators = [
        SafetyEvaluator.new(2.0),           # High concern for safety
        AllyProximityEvaluator.new(1.5),    # Stay near allies
        ThreatResponseEvaluator.new(1.0),   # React to threats
        DistanceToTargetEvaluator.new(0.5)  # Low aggression
    ]
```

---

### Support Behavior

```gdscript
class_name SupportBehavior
extends AIBehavior


func _init():
    behavior_name = "Support"
    description = "Assists allies with healing and buffs"

    evaluators = [
        AllyHealthEvaluator.new(2.0),       # Prioritize wounded allies
        AllyProximityEvaluator.new(1.5),    # Stay near allies
        SafetyEvaluator.new(1.0),           # Moderate safety
        AbilityUsageEvaluator.new(1.5)      # Use support abilities
    ]
```

---

## Example Evaluators

### 1. TargetHealthEvaluator

```gdscript
class_name TargetHealthEvaluator
extends AIEvaluator


func _init(p_weight: float = 1.0):
    evaluator_name = "Target Health"
    weight = p_weight


func evaluate(action: Dictionary, actor: Unit, context: AIContext) -> float:
    # Only evaluate ATTACK actions
    if action.type != AIController.ActionType.ATTACK:
        return 0.0

    var target = action.target_unit
    if not target:
        return 0.0

    # Lower HP = higher score (finish off weak enemies)
    var health_ratio = float(target.current_health) / float(target.max_health)
    return inverse_normalize(health_ratio, 0.0, 1.0)
```

---

### 2. DistanceToTargetEvaluator

```gdscript
class_name DistanceToTargetEvaluator
extends AIEvaluator


func _init(p_weight: float = 1.0):
    evaluator_name = "Distance to Target"
    weight = p_weight


func evaluate(action: Dictionary, actor: Unit, context: AIContext) -> float:
    # Only evaluate MOVE actions
    if action.type != AIController.ActionType.MOVE:
        return 0.0

    # Find nearest enemy
    var nearest_enemy = context.game_state.find_nearest_unit(
        actor.cell,
        context.game_state.player_units
    )

    if not nearest_enemy:
        return 0.0

    # Calculate distance from move destination to target
    var move_cell = action.target_cell
    var distance = context.game_state.get_distance(move_cell, nearest_enemy.cell)

    # Closer = better score
    var max_distance = context.game_state.grid.size.x + context.game_state.grid.size.y
    return inverse_normalize(distance, 0, max_distance)
```

---

### 3. SafetyEvaluator

```gdscript
class_name SafetyEvaluator
extends AIEvaluator


func _init(p_weight: float = 1.0):
    evaluator_name = "Safety"
    weight = p_weight


func evaluate(action: Dictionary, actor: Unit, context: AIContext) -> float:
    var target_cell = action.target_cell

    # Count enemies in threat range
    var enemies_nearby = 0
    var enemy_threat_level = 0.0

    for enemy in context.visible_enemies:
        var distance = context.game_state.get_distance(target_cell, enemy.cell)

        # Within attack range?
        if distance <= enemy.attack_range:
            enemies_nearby += 1
            enemy_threat_level += float(enemy.attack) / float(actor.defense)

    # More enemies nearby = worse score
    if enemies_nearby == 0:
        return 1.0  # Perfectly safe

    # Normalize threat (0 = safe, 1 = very dangerous)
    var threat_score = clamp(enemy_threat_level / 5.0, 0.0, 1.0)
    return 1.0 - threat_score  # Invert: low threat = high score
```

---

### 4. DamageOutputEvaluator

```gdscript
class_name DamageOutputEvaluator
extends AIEvaluator


func _init(p_weight: float = 1.0):
    evaluator_name = "Damage Output"
    weight = p_weight


func evaluate(action: Dictionary, actor: Unit, context: AIContext) -> float:
    # Only evaluate ATTACK actions
    if action.type != AIController.ActionType.ATTACK:
        return 0.0

    var target = action.target_unit
    if not target or not context.combat_system:
        return 0.0

    # Predict damage
    var prediction = context.combat_system.predict_damage(actor, target)

    # Score based on:
    # - Raw damage amount
    # - Can kill in one hit (bonus)
    # - Hit chance

    var damage_score = normalize(prediction.damage, 0, target.max_health)
    var kill_bonus = 0.3 if prediction.will_kill else 0.0
    var hit_factor = prediction.hit_chance / 100.0

    return (damage_score + kill_bonus) * hit_factor
```

---

## Integration with Existing System

### Updated AIController

```gdscript
class_name AIController
extends Node

enum ActionType { MOVE, WAIT, ATTACK }

## Unit-specific AI memory (persists between turns).
var unit_memory: Dictionary = {}  # Unit -> AIContext.memory


func decide_action(actor: Unit, game_state: GameState, walkable_cells: Array, combat_system: CombatSystem = null) -> Dictionary:
    # Create AI context
    var context = AIContext.new(game_state, combat_system)
    context.cache_walkable_cells(walkable_cells)

    # Restore unit memory
    if actor in unit_memory:
        context.memory = unit_memory[actor]

    # Cache attackable targets
    if combat_system:
        context.cache_attackable_targets(
            combat_system.get_attackable_targets(actor, game_state)
        )

    # Cache visible enemies
    context.visible_enemies = game_state.player_units.duplicate()

    # Get unit's AI behavior (or default)
    var behavior = actor.ai_behavior if actor.ai_behavior else AggressiveBehavior.new()

    # Let behavior decide action
    var action = behavior.decide_action(actor, context)

    # Save unit memory
    unit_memory[actor] = context.memory

    return action
```

---

### Add to Unit.gd

```gdscript
## AI behavior for enemy units.
@export var ai_behavior: AIBehavior = null
```

---

## Benefits of New System

### 1. Scalability ✅
- Add new behaviors without touching AIController
- Create unit-specific AI easily
- Combine evaluators for complex behaviors

### 2. Flexibility ✅
- Swap behaviors at runtime (enrage, fear, etc.)
- Compose evaluators for unique AI personalities
- Context-sensitive decision making

### 3. Intelligence ✅
- Utility-based scoring evaluates trade-offs
- Multiple considerations (damage, safety, positioning)
- Memory allows tracking goals and state

### 4. Testability ✅
- Evaluators are pure functions (easy to unit test)
- Behaviors are Resources (can be tested independently)
- Context can be mocked

### 5. Debugging ✅
- Can log which evaluator scored what
- Trace decision logic easily
- Tune evaluator weights visually

### 6. Designer-Friendly ✅
- Behaviors are Resources (edit in editor)
- Weights are @export (tweak without code)
- Reusable across units

---

## Migration Path

### Phase 1: Foundation
1. Create `AIBehavior`, `AIEvaluator`, `AIContext` base classes
2. Update `AIController` to use new system
3. Keep old `decide_action()` as fallback

### Phase 2: Basic Evaluators
1. Implement core evaluators:
   - TargetHealthEvaluator
   - DistanceToTargetEvaluator
   - SafetyEvaluator
   - DamageOutputEvaluator

### Phase 3: Behaviors
1. Create concrete behaviors:
   - AggressiveBehavior
   - DefensiveBehavior
   - SupportBehavior
2. Assign to units in Main.tscn

### Phase 4: Advanced Features
1. Add ability evaluators
2. Add positioning evaluators (flanking, chokepoints)
3. Add objective evaluators (protect ally, capture point)
4. Add memory-based evaluators (revenge, fear)

### Phase 5: Cleanup
1. Remove old enum-based system
2. Remove hardcoded behavior logic
3. Polish and optimize

---

## File Structure

```
GameBoard/
├── AI/
│   ├── AIController.gd (orchestrator)
│   ├── AIContext.gd (state & memory)
│   │
│   ├── Behaviors/
│   │   ├── AIBehavior.gd (base)
│   │   ├── AggressiveBehavior.gd
│   │   ├── DefensiveBehavior.gd
│   │   ├── SupportBehavior.gd
│   │   ├── CowardlyBehavior.gd
│   │   ├── BerserkBehavior.gd
│   │   └── TacticalBehavior.gd
│   │
│   └── Evaluators/
│       ├── AIEvaluator.gd (base)
│       │
│       ├── Combat/
│       │   ├── TargetHealthEvaluator.gd
│       │   ├── DamageOutputEvaluator.gd
│       │   ├── KillPotentialEvaluator.gd
│       │   └── AttackOpportunityEvaluator.gd
│       │
│       ├── Positioning/
│       │   ├── DistanceToTargetEvaluator.gd
│       │   ├── SafetyEvaluator.gd
│       │   ├── CoverEvaluator.gd
│       │   ├── FlankingEvaluator.gd
│       │   └── ChokePointEvaluator.gd
│       │
│       ├── Support/
│       │   ├── AllyHealthEvaluator.gd
│       │   ├── AllyProximityEvaluator.gd
│       │   ├── ProtectAllyEvaluator.gd
│       │   └── HealPriorityEvaluator.gd
│       │
│       └── Abilities/
│           ├── AbilityUsageEvaluator.gd
│           ├── BuffPriorityEvaluator.gd
│           └── DebuffPriorityEvaluator.gd
│
├── GameState.gd (unchanged - keep as is)
├── IntentManager.gd (unchanged - keep as is)
└── TurnManager.gd (unchanged)
```

---

## Future Enhancements

### 1. Behavior Trees
- For complex branching logic
- State machine integration
- Interrupt-based decision making

### 2. Goal-Oriented Action Planning (GOAP)
- Define goals: "Defeat enemy", "Protect ally", "Capture point"
- Chain actions to achieve goals
- Dynamic planning

### 3. Machine Learning
- Learn optimal evaluator weights
- Adapt to player strategies
- Difficulty scaling

### 4. Coordination
- Squad tactics (flanking, focus fire)
- Shared blackboard
- Leader/follower patterns

---

## Example: Creating Custom Boss AI

```gdscript
class_name BossBehavior
extends AIBehavior


func _init():
    behavior_name = "Boss"
    description = "Multi-phase boss with enrage mechanic"

    evaluators = [
        # Phase 1: Balanced (HP > 50%)
        TargetHealthEvaluator.new(1.0),
        SafetyEvaluator.new(1.0),
        DamageOutputEvaluator.new(1.0),
    ]


## Override to add phase-based logic.
func decide_action(actor: Unit, context: AIContext) -> Dictionary:
    # Check HP for phase transition
    var hp_ratio = float(actor.current_health) / float(actor.max_health)

    # Phase 2: Enraged (HP < 50%)
    if hp_ratio < 0.5:
        context.set_memory("enraged", true)
        # Adjust evaluator weights dynamically
        for evaluator in evaluators:
            if evaluator is DamageOutputEvaluator:
                evaluator.weight = 3.0  # More aggressive
            elif evaluator is SafetyEvaluator:
                evaluator.weight = 0.2  # Reckless

    # Use AoE abilities when surrounded
    var nearby_enemies = context.game_state.get_units_in_range(actor.cell, 2)
    if nearby_enemies.size() >= 3:
        context.set_memory("use_aoe", true)

    return super.decide_action(actor, context)
```

---

## Summary

### Current System: Monolithic
- ❌ Hardcoded behaviors
- ❌ Not scalable
- ❌ Hard to extend
- ✅ Simple and working

### Proposed System: Modular Utility AI
- ✅ Pluggable behaviors (Strategy Pattern)
- ✅ Composable evaluators (Utility AI)
- ✅ Memory and state tracking
- ✅ Unit-specific AI
- ✅ Easy to test and debug
- ✅ Designer-friendly
- ✅ Infinitely extensible

### Recommendation
**Implement the modular system** - it provides the scalability and flexibility needed for a rich tactical RPG experience while maintaining the solid foundation you already have.

---

**Next Steps**: Would you like me to implement Phase 1 (foundation classes)?

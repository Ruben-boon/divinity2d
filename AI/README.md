# New AI System Documentation

## Overview

This is a **complete replacement** of the old AI system with a priority-based, greedy action selection system. The new system is:

- **Priority-driven**: Actions are evaluated from high to low priority
- **Condition-based**: "Use if" checks determine when abilities should be used
- **Movement pattern driven**: Separate, reusable positioning strategies
- **Action budget system**: Flexible action point management with constraints

---

## Key Features

✅ **Separate Movement Patterns** - Reusable positioning strategies
✅ **Priority System** - Explicit priority values (10-100 scale)
✅ **Condition System** - Flexible "use if" checks for abilities
✅ **Greedy Execution** - Try high priority first, fall back if can't execute
✅ **Action Budget** - Prevents double basic attacks, allows multiple abilities/movement

---

## Architecture

```
AIBrain (main controller)
  ↓
DecisionMaker (greedy selection)
  ↓
├─ Build action pool (abilities + basic attack)
├─ Sort by priority (high → low)
├─ For each action:
│   ├─ Check conditions (cooldown, targets, buffs, etc.)
│   ├─ Can execute now? → Return action
│   ├─ Can execute after moving? → Return move+action
│   └─ Can't execute? → Try next priority
└─ Return selected actions
```

---

## File Structure

- **AIBrain.gd** - Main entry point (orchestrates decision-making)
- **DecisionMaker.gd** - Greedy priority-based action selection
- **ActionBudgetSystem.gd** - Tracks action spending and constraints
- **TacticalPathfinder.gd** - Finds optimal positions for executing actions
- **Actions/AIAction.gd** - Base action class
- **MovementPatterns/** - Positioning strategies
  - `MovementPattern.gd` - Base class
  - `ChasePattern.gd` - Melee (get adjacent)
  - `MaxRangePattern.gd` - Ranged Direct (stay at max range)
  - `MediumProjectilePattern.gd` - Ranged Projectile (medium range, avoid adjacent)
- **Conditions/** - "Use if" checks
  - `Condition.gd` - Base class
  - `CooldownReadyCondition.gd` - Check cooldown
  - `TargetCountCondition.gd` - Check target count
  - `BuffAbsentCondition.gd` - Check if buff already active
  - `HealthThresholdCondition.gd` - Check HP threshold
  - `TargetInRangeCondition.gd` - Check if targets in range

---

## Usage

### 1. Assign Movement Pattern to EnemyUnit

In the Godot editor:
1. Select an `EnemyUnit` node
2. In the Inspector → **AI** section
3. Assign a **Movement Pattern** resource:
   - **ChasePattern.tres** - For melee units
   - **MaxRangePattern.tres** - For ranged direct units
   - **MediumProjectilePattern.tres** - For ranged projectile units

### 2. Configure Ability Priorities

Override `_initialize_ability_configs()` in your enemy script:

```gdscript
extends EnemyUnit

func _ready():
    super._ready()

    # Set ability priorities
    set_ability_priority(0, 70)  # Fireball = high priority
    set_ability_priority(1, 30)  # Heal = low priority

    # Add conditions
    var fireball_target_condition = TargetCountCondition.new()
    fireball_target_condition.min_targets = 2
    add_ability_condition(0, fireball_target_condition)

    var heal_hp_condition = HealthThresholdCondition.new()
    heal_hp_condition.health_percent = 0.5
    heal_hp_condition.below_threshold = true
    add_ability_condition(1, heal_hp_condition)

    # Set basic attack priority (fallback)
    set_basic_attack_priority(50)
```

---

## Priority Scale

```
100-90: EMERGENCY (low HP abilities, self-preservation)
 89-70: HIGH (powerful CC, high damage AOE)
 69-50: MEDIUM (basic attacks, standard abilities)
 49-30: LOW (buffs, utility)
 29-10: VERY LOW (movement-only, defensive positioning)
```

---

## Action Budget Rules

### Budget Constraints
- **Can use multiple abilities** (budget permitting)
- **Can use multiple moves** (budget permitting)
- **CANNOT basic attack twice** (enforced by ActionBudgetSystem)

### Examples

**Budget = 1:**
- Can attack now → Attack
- Can't attack now → Move toward target (setup for next turn)

**Budget = 2:**
- Can attack now → Attack + Attack/Ability again (if possible)
- Can attack after moving → Move + Attack
- Can't attack → Move + Move (or Move + Ability)

**Budget = 3:**
- Can do 3 actions: Move + Ability + Attack, or Move + Move + Attack, etc.

---

## Movement Patterns

### ChasePattern (Melee)
- **Goal**: Get adjacent to target (distance 1)
- **Ideal cells**: Any cell adjacent to target
- **Fallback**: Move as close as possible

### MaxRangePattern (Ranged Direct)
- **Goal**: Stay at preferred range (default: 5 cells)
- **Ideal cells**: Cells at exact preferred range
- **Fallback**: Get as close to preferred range as possible

### MediumProjectilePattern (Ranged Projectile)
- **Goal**: Maintain medium range, avoid being adjacent
- **Min range**: 2 cells (avoid melee)
- **Max range**: 5 cells
- **Ideal range**: 3 cells (sweet spot)
- **Fallback**: Move away if too close, move closer if too far

---

## Example Enemy Configuration

```gdscript
# MeleeBruiser.gd (extends EnemyUnit)

func _ready():
    super._ready()

    # Movement: Chase pattern (get adjacent)
    movement_pattern = preload("res://AI/MovementPatterns/ChasePattern.tres")

    # Action budget: 2 (can move + attack)
    action_budget = 2

    # Priorities
    set_ability_priority(0, 80)  # Stun ability (high priority)
    set_basic_attack_priority(50)  # Basic attack (medium priority)

    # Conditions
    var cooldown_check = CooldownReadyCondition.new()
    cooldown_check.ability_index = 0
    add_ability_condition(0, cooldown_check)
```

---

## How It Works (Step-by-Step)

1. **Turn Starts**
   - `AIBrain.decide_turn()` is called
   - Budget is initialized (e.g., budget = 2)

2. **Build Action Pool**
   - Collect all abilities + basic attack
   - Each has a priority and conditions

3. **Sort by Priority**
   - Sort actions from highest to lowest priority
   - Example: [Fireball (70), Basic Attack (50), Heal (30)]

4. **Greedy Selection Loop**
   - For each action (high → low):
     - **Check conditions**: Is cooldown ready? Can hit 2+ targets?
     - **Can execute now?** (without moving)
       - YES → Select this action, consume budget
     - **Can execute after moving?** (budget allows move+action)
       - YES → Select move+action, consume budget
     - **Can't execute?** → Try next lower priority action

5. **Execute Actions**
   - GameBoard executes actions in sequence
   - After each action, rebuild game state (units may have died)

6. **Turn Ends**
   - Advance to next unit

---

## Differences from Old System

| Old System | New System |
|------------|------------|
| Implicit priority via scoring | **Explicit priority values** |
| No condition system | **"Use if" conditions** |
| Hardcoded movement logic | **Separate movement patterns** |
| Complex scoring functions | **Simple greedy selection** |
| Action costs unclear | **Clear action budget tracking** |
| Could basic attack twice | **Cannot basic attack twice** |

---

## Testing

To test the new system:
1. Assign a movement pattern to an enemy in the editor
2. Run the game
3. Watch console output for AI decision-making:
   - `[DecisionMaker]` shows action evaluation
   - `[NewAI_Execute]` shows action execution
   - `[AIBrain]` shows selected actions

---

## Future Extensions

- **Target selection strategies** (closest, lowest HP, highest threat)
- **Tactical positioning** (flanking, cover, high ground)
- **Combo detection** (chain abilities for maximum effect)
- **Dynamic priority adjustment** (adapt to battlefield state)
- **Personality system** (aggressive, defensive, support)

---

## Migration Guide

The old AI system (`GameBoard/AI/`) is still in the codebase but **no longer used**.

To fully remove it:
1. Delete `GameBoard/AI/` folder
2. Remove `ai_controller` references from `GameBoard.gd`
3. Remove old `_execute_ai_turn()` method

The new system is **backwards compatible** - enemies without movement patterns will error gracefully.

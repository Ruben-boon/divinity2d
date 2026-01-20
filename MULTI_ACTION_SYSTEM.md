# Simplified Multi-Action Enemy System

## Overview

Enemies can now perform multiple actions per turn based on their **action budget**. **Every action costs 1 point**: movement, instant abilities, and attack intents all consume the same amount.

This creates a simple, flexible system where enemies can mix and match actions:
- Weak enemies (budget=2): Move + Attack, or Ability + Attack, or Move + Ability
- Standard enemies (budget=3): Move + Ability + Attack, or Dig + Ability + Attack
- Strong enemies (budget=4+): Multiple complex combos

## Core Concept

**Everything costs 1 action:**
- Movement = 1 action
- Instant ability (buff, debuff, utility) = 1 action
- Movement-replacement ability (dig, teleport) = 1 action (counts as movement)
- Attack intent = Automatic after using actions

### Action Budget Levels

```gdscript
action_budget = 1  # Weakest: Can only do ONE thing (move OR ability OR wait)
action_budget = 2  # Weak: Can do TWO things (move + attack, ability + attack, etc.)
action_budget = 3  # Standard: Can do THREE things (move + ability + attack)
action_budget = 4  # Strong: Can do FOUR things (very dangerous combos)
```

### 3. New Status Effects

- **RootedEffect** (`StatusEffects/RootedEffect.gd`): Prevents movement but allows actions

### New Abilities

#### Enrage (Instant)
- **Effect**: +2 attack for 3 turns
- **Cost**: 1 action
- **Range**: Self
- **Cooldown**: 4 turns
- **AI Priority**: 85

#### Net (Instant)
- **Effect**: Roots target for 1 turn
- **Range**: 5 cells (artillery - ignores blocking)
- **Cost**: 1 action
- **Cooldown**: 5 turns
- **AI Priority**: 75

#### Stunning Roar (Instant AoE)
- **Effect**: Stuns all units in 2-cell radius for 1 turn
- **Range**: Self-centered
- **Cost**: 1 action
- **Cooldown**: 6 turns
- **AI Priority**: 80

#### Dig (Movement Replacement)
- **Effect**: Teleport to any empty cell within 8 range
- **Cost**: 1 action (counts as movement)
- **Cooldown**: 4 turns
- **AI Priority**: 70

## AI Decision Flow (Simplified)

The AI builds a priority list of ALL possible actions (abilities + movement), sorts by priority, and executes the top N actions up to the budget.

### Example Flow:
```
1. Evaluate all available actions:
   - Enrage (priority: 85 + score)
   - Net (priority: 75 + score)
   - Move (priority: 50)

2. Sort by priority (highest first)

3. Execute actions up to budget:
   - If budget = 2: Execute top 2 actions
   - Skip duplicate movement (only one move OR dig allowed)

4. Set attack intent after all actions
```

## Real Examples

### Weak Enemy (action_budget = 2)

**Scenario 1: Not in position**
- Action 1: Move toward player (1 action)
- Action 2: Wait (no more valid actions)
- **Result**: Moved, sets attack intent for next turn

**Scenario 2: Already in position**
- Action 1: Enrage (1 action)
- Action 2: Wait (sets attack intent)
- **Result**: Buffed and ready to attack next turn

**Scenario 3: Has Net ability**
- Action 1: Net player (1 action)
- Action 2: Wait (sets attack intent)
- **Result**: Player rooted, will attack next turn

### Standard Enemy (action_budget = 3)

**Scenario 1: Needs to close distance**
- Action 1: Enrage (1 action, priority 85)
- Action 2: Move toward player (1 action, priority 50)
- Action 3: No more actions, sets intent
- **Result**: Buffed, moved, ready to attack

**Scenario 2: Using Dig**
- Action 1: Enrage (1 action, priority 85)
- Action 2: Dig behind player (1 action, priority 70)
- Action 3: No more actions, sets intent
- **Result**: Buffed, teleported into flanking position

**Scenario 3: Multiple abilities**
- Action 1: Net player (1 action, priority 75)
- Action 2: Enrage (1 action, priority 85)
- Action 3: Move closer (1 action, priority 50)
- **Result**: Player rooted, buffed, moved closer

### Strong Enemy (action_budget = 4)

**Full Combo:**
- Action 1: Enrage (1 action)
- Action 2: Net player (1 action)
- Action 3: Dig to optimal position (1 action)
- Action 4: Could use another ability if available!
- **Result**: Extremely dangerous multi-action turn

## Implementation Details

### AIController Simplified System (`GameBoard/AIController.gd`)

```gdscript
func decide_actions(enemy: EnemyUnit, ...) -> Array[Dictionary]:
    var possible_actions = []

    # 1. Evaluate ALL abilities
    for ability in enemy.abilities:
        if can_use(ability):
            possible_actions.append({
                "type": "ABILITY",
                "ability": ability,
                "priority": ability.ai_priority + score,
                "is_movement": ability.execution_type == MOVEMENT_REPLACEMENT
            })

    # 2. Evaluate movement
    possible_actions.append({
        "type": "MOVE",
        "priority": 50.0,
        "is_movement": true
    })

    # 3. Sort by priority (highest first)
    possible_actions.sort_by_priority()

    # 4. Select top N actions up to budget
    # Only allow one movement (normal OR dig/teleport)
    var selected = []
    var has_moved = false

    for action in possible_actions:
        if action.is_movement and has_moved:
            continue  # Skip duplicate movement

        selected.append(action)
        if action.is_movement:
            has_moved = true

        if selected.size() >= enemy.action_budget:
            break

    return selected
```

### GameBoard Execution (`GameBoard/GameBoard.gd`)

```gdscript
func _execute_ai_turn(enemy: EnemyUnit):
    # 1. Execute stored intent (attack from last turn)
    if has_intent(enemy):
        execute_intent()

    # 2. Reset action budget
    enemy.reset_action_budget()

    # 3. Execute all actions in sequence (each costs 1)
    var actions = ai_controller.decide_actions(enemy, ...)

    for action in actions:
        if not enemy.has_actions_remaining():
            break

        execute_action(action)
        enemy.consume_action(1)  # Everything costs 1

    # 4. Create new intent for next turn
    decide_intent()
```

## Configuration Guide

### Creating an Instant Ability

```tres
[resource]
script = ExtResource("Ability.gd")
ability_name = "Enrage"
execution_type = 0  # INSTANT (costs 1 action)
action_point_cost = 0
cooldown_turns = 4
ai_priority = 85  # High priority - AI will prefer this
```

### Creating a Movement-Replacement Ability

```tres
[resource]
script = ExtResource("Ability.gd")
ability_name = "Dig"
execution_type = 1  # MOVEMENT_REPLACEMENT (costs 1 action, counts as movement)
targeting_pattern = TeleportPattern  # Must return positions
range = 8
cooldown_turns = 4
ai_priority = 70
```

### Setting Enemy Action Budget

```tres
[node name="WeakEnemy" type="EnemyUnit"]
action_budget = 2  # Can do 2 things per turn
abilities = [Enrage]  # One ability

[node name="StandardEnemy" type="EnemyUnit"]
action_budget = 3  # Can do 3 things per turn
abilities = [Enrage, Net]  # Multiple abilities

[node name="BossEnemy" type="EnemyUnit"]
action_budget = 4  # Can do 4 things per turn
abilities = [Enrage, Net, Dig]  # Many abilities for complex combos
```

## Balancing Guidelines

### Action Budget Recommendations

- **action_budget = 1**: Tutorial/weakest enemies (only move OR attack)
- **action_budget = 2**: Early game enemies (move + attack, or ability + attack)
- **action_budget = 3**: Mid-game enemies (can combo abilities with movement)
- **action_budget = 4**: Late game/boss enemies (very dangerous, multiple combos)

### Ability Priority Guidelines

Higher priority = AI prefers this action over others
- **85-100**: Critical buffs/debuffs (Enrage, defensive stance)
- **70-84**: Utility/CC (Net, Dig, pull effects)
- **50-69**: Situational abilities
- **50**: Normal movement (baseline)

### Cooldown Recommendations

Balance cooldowns so enemies can't spam abilities:
- **Buff abilities**: 4-5 turns (Enrage)
- **CC abilities**: 5-6 turns (Net, Stun Roar)
- **Movement abilities**: 3-4 turns (Dig)
- **Powerful attacks**: 6+ turns

## Testing Checklist

### Weak Enemy (budget=2) Tests

- [ ] With no abilities: Should move + attack
- [ ] With Enrage: Should enrage + move/attack (priority-based)
- [ ] When already in range: Should enrage + attack (no wasted movement)
- [ ] When rooted: Should enrage + attack (can't move)

### Standard Enemy (budget=3) Tests

- [ ] With Enrage + Net: Should use both + movement
- [ ] With Dig: Should use abilities + dig instead of normal move
- [ ] Multiple high-priority abilities: Should execute top 3 by priority
- [ ] Low health: Should still follow priority system

### Strong Enemy (budget=4) Tests

- [ ] Full combo: Enrage + Net + Dig + still has 1 action left
- [ ] Priority sorting: Should always do highest priority actions first
- [ ] Mixed abilities: Should smart-mix movement and abilities

## Design Philosophy

### Simplified System Benefits

1. **Easy to understand**: Every action costs 1, no exceptions
2. **Flexible**: AI dynamically chooses best actions
3. **Predictable**: Players can count enemy actions
4. **Scalable**: Just add more abilities or increase budget

### Why Priority-Based Selection?

Instead of hard-coded phases (instant → movement → intent), the AI evaluates ALL possible actions and picks the best ones. This means:
- High-value abilities get used when available
- Movement only happens if it's more valuable than abilities
- Enemies make smart decisions based on the situation

### Intent System Integration

Abilities execute during the action phase, but **attacks are still telegraphed via intents**. This maintains the Into the Breach design:
- Enemy turn: Use actions (abilities, movement)
- End of turn: Show intent (telegraph next attack)
- Next enemy turn: Execute intent, then use new actions

This gives players one full turn to react to telegraphed attacks!

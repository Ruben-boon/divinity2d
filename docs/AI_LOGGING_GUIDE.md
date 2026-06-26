# AI Logging System - Comprehensive Documentation

## Overview

We've implemented an extensive AI logging system that provides complete visibility into enemy decision-making, movement patterns, battlefield analysis, and tactical reasoning.

## Changes Made

### 1. **Removed Non-AI Logging** ✅
Cleaned up ~118 debug logging lines from:
- `GameBoard.gd` - Removed all print statements for movement, abilities, turn flow
- `TurnManager.gd` - Removed turn progression and initiative logging
- `Unit.gd` - Removed status effect, damage, and combat logging
- `EnemyUnit.gd` - Removed auto-pattern assignment logging

**Result**: Console output is now clean and focused exclusively on AI reasoning.

---

### 2. **Created AILogger Utility** ✅
New file: `AI/AILogger.gd`

Provides centralized logging functions:
- `log_battlefield_state()` - Visual battlefield map with all units, distances, HP
- `log_movement_decision()` - Movement pattern reasoning with distances
- `log_action_evaluation()` - Action priority and success/failure reasons
- `log_tactical_scoring()` - Cell-by-cell scoring with distances
- `log_projectile_validation()` - Projectile path checks and blocking
- `log_condition_check()` - Ability condition validation
- `log_action_summary()` - Final selected actions summary

---

### 3. **Enhanced AI Components** ✅

#### **AIBrain.gd**
- Shows turn start with budget and position
- Logs complete battlefield state at turn start
- Displays iteration-by-iteration action selection
- Shows budget consumption for each action
- Provides final action summary

#### **DecisionMaker.gd**
- Lists all potential actions with priorities
- Logs evaluation of each action (skip/fail/selected)
- Shows cooldown checks with remaining turns
- Displays condition validation results
- Detailed projectile validation with blocking info

#### **TacticalPathfinder.gd**
- Shows ideal position calculation
- Logs movement pattern decision process
- Scores all candidate cells with reasons
- Displays distance to target and ideal position
- Explains why positions are chosen/rejected

#### **Movement Patterns**
All patterns now log detailed reasoning:

**ChasePattern.gd**:
- Goal: Get adjacent (distance 1)
- Checks all 4 adjacent cells
- Shows walkable/occupied status
- Explains fallback to closest cell

**MaxRangePattern.gd**:
- Goal: Stay at preferred range (default: 5)
- Shows cells at exact range
- Displays approximation when exact unavailable
- Explains distance differences

**MediumProjectilePattern.gd**:
- Goal: Stay at range 2-5 (ideal: 3)
- Detects "too close" situations
- Shows retreat calculations
- Scores alternative positions

---

## Example AI Log Output

```
══════════════════════════════════════════════════════════════════════
  🤖 AI TURN: EnemyArcher
  Budget: 2 actions | Position: (15, 10)
══════════════════════════════════════════════════════════════════════

┌─────────────────────────────────────────────────────────────┐
│ TURN START                                                   │
├─────────────────────────────────────────────────────────────┤
│ ACTOR: EnemyArcher at (15, 10)
│   HP: 80/80 | Team: ENEMY
│   Movement Pattern: MediumProjectilePattern
│   Attack Type: RANGED_PROJECTILE | Range: 6
├─────────────────────────────────────────────────────────────┤
│ TARGETS (2):
│   1. Warrior        at (12, 10) (dist: 3) HP: 120/120
│   2. Ranger         at (10, 8) (dist: 7) HP: 80/80
├─────────────────────────────────────────────────────────────┤
│ ALLIES (1):
│   - EnemySwordsman at (14, 12) (dist: 2) HP: 100/100
├─────────────────────────────────────────────────────────────┤
│ MOVEMENT: 15 walkable cells
│   (14, 10) (16, 10) (15, 9) (15, 11) (13, 10) ...
└─────────────────────────────────────────────────────────────┘

┌─ ACTION SELECTION (Greedy Priority) ─────────────────────────┐
│
│ Iteration 1: 2 AP remaining
├───────────────────────────────────────────────────────────────┤
│ Evaluating 2 potential actions:
│   1. [P:80] Quick Shot
│   2. [P:50] Basic Attack
│
  ✓ [P:80] Quick Shot - SELECTED

    [TacticalPathfinder] Finding execution position for Quick Shot
      Actor: (15, 10), Target: (12, 10) (Warrior)

┌─────────────────────────────────────────────────────────────┐
│ MOVEMENT PATTERN: MediumProjectilePattern                    │
├─────────────────────────────────────────────────────────────┤
│ Current Position: (15, 10)
│ Target Position:  (12, 10) (Warrior)
│ Current Distance: 3 cells
├─────────────────────────────────────────────────────────────┤
│ IDEAL POSITION: (15, 10)
│   → Already at ideal position, staying put
└─────────────────────────────────────────────────────────────┘

      [MediumProjectilePattern] Goal: Stay at range 2-5 (ideal: 3)
        Current distance: 3
        → Already at ideal range, staying at (15, 10)
      → Staying at current position (already ideal)

    [PROJECTILE] (15, 10) → (12, 10)
      ✓ Clear path, will hit target

│ ✓ SELECTED: Quick Shot (Priority: 80, Cost: 1 AP)
│
│ Iteration 2: 1 AP remaining
├───────────────────────────────────────────────────────────────┤
│ Evaluating 1 potential actions:
│   1. [P:50] Basic Attack
│
  ✗ [P:80] Quick Shot - SKIP: Already used this turn
    ✓ Cooldown (0 turns remaining)
    [PROJECTILE] (15, 10) → (12, 10)
      ✓ Clear path, will hit target
│ ✓ SELECTED: Basic Attack (Priority: 50, Cost: 1 AP)
│
└───────────────────────────────────────────────────────────────┘

┌─────────────────────────────────────────────────────────────┐
│ ACTION SUMMARY: 2 actions selected (Budget: 2/2)             │
├─────────────────────────────────────────────────────────────┤
│ 1. [Cost:1] Quick Shot at (12, 10)
│    → Target: (12, 10)
│ 2. [Cost:1] Basic Attack at (12, 10)
│    → Target: (12, 10)
└─────────────────────────────────────────────────────────────┘
```

---

## Key Features

### 1. **Battlefield Visualization**
Every AI turn starts with a complete battlefield snapshot:
- Actor position, HP, team, movement pattern
- All enemy targets with distances and HP
- Allied units and their positions
- Walkable cells (compact or bounded display)

### 2. **Movement Pattern Transparency**
Detailed logging of WHY units move:
- **ChasePattern**: See which adjacent cells are checked
- **MaxRangePattern**: See distance calculations
- **MediumProjectilePattern**: See retreat logic and range scoring

### 3. **Action Prioritization**
See the greedy priority system in action:
- All actions sorted by priority
- Evaluation order (high to low)
- Reasons for skipping/failing
- Budget constraints enforced

### 4. **Projectile Intelligence**
Detailed projectile validation:
- Path calculation step-by-step
- Unit blocking detection
- Friendly fire checks
- Out-of-bounds detection

### 5. **Tactical Scoring**
Cell-by-cell position scoring:
- Distance to target
- Distance to ideal position
- Score calculation with reasoning
- "Too close" penalties for ranged units

---

## Debug Build Only

All logging is wrapped in `OS.is_debug_build()` checks:
- **Debug build**: Full verbose logging
- **Release build**: Zero performance impact

---

## How to Use

### View Logs During Gameplay
1. Run the game in debug mode
2. Wait for enemy turns
3. Watch console output for detailed AI reasoning
4. See exactly why each decision was made

### Analyze AI Behavior
- **Movement issues?** Check movement pattern logs
- **Wrong target selection?** Check distance calculations
- **Not attacking?** Check projectile validation
- **Ability not used?** Check condition/cooldown logs

### Tune AI Priorities
1. Read action evaluation logs
2. See which actions are selected
3. Adjust priorities in EnemyUnit configs
4. Re-test and observe changes

---

## Troubleshooting

### Too Much Output?
Comment out specific logging functions in AILogger.gd:
```gdscript
# static func log_tactical_scoring(...):  # Disable cell scoring
# static func log_projectile_validation(...):  # Disable projectile checks
```

### Missing Logs?
Verify you're running in debug mode:
```bash
# Check if debug build
if OS.is_debug_build():
    print("Debug mode active ✓")
```

### Performance Issues?
Logging is debug-only, but if needed:
1. Limit `log_tactical_scoring()` to first N cells
2. Reduce battlefield state logging frequency
3. Disable pattern-specific logs

---

## Future Enhancements

Potential additions:
- [ ] Visual overlay showing considered positions
- [ ] Log file export for batch analysis
- [ ] AI decision replay system
- [ ] Performance profiling integration
- [ ] Turn-by-turn comparison tool

---

## Summary

You now have **complete visibility** into AI decision-making:
- **Why** enemies move where they move
- **How** movement patterns influence decisions
- **What** actions are considered
- **Which** positions are scored highest
- **When** projectiles block or miss

Perfect for:
- Debugging AI behavior
- Tuning difficulty
- Understanding positioning
- Optimizing movement patterns
- Teaching tactical game AI

The console output is now a **narrative** of AI reasoning, not just event logs.

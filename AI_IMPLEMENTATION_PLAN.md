# AI System Implementation Plan

**Reference**: See `AI_SYSTEM_ANALYSIS.md` for full architecture details
**Status**: 📋 READY TO IMPLEMENT

---

## Quick Reference

### What We're Building
A **modular utility AI system** where:
- Behaviors are pluggable (Strategy Pattern)
- Evaluators score actions (Utility AI)
- Context provides memory and state
- Units can have unique AI personalities

### Why
Current system is hardcoded and not scalable. New system allows:
- ✅ Add AI types without editing core files
- ✅ Unit-specific behaviors
- ✅ Composable intelligence
- ✅ Easy testing and debugging

---

## Implementation Checklist

### Phase 1: Foundation (3 files) ⏳

#### File 1: `GameBoard/AI/AIContext.gd`
**Purpose**: Holds game state, cached queries, and unit memory

**Key Properties**:
- `game_state: GameState` - Immutable snapshot
- `walkable_cells: Array` - Cached from GameBoard
- `attackable_targets: Array` - Cached from CombatSystem
- `memory: Dictionary` - Persistent between turns
- `combat_system: CombatSystem` - For damage predictions

**Key Methods**:
```gdscript
func _init(game_state, combat_system)
func cache_walkable_cells(cells)
func cache_attackable_targets(targets)
func get_memory(key, default)
func set_memory(key, value)
```

**Location**: Create new folder `GameBoard/AI/`, add this file
**Reference**: AI_SYSTEM_ANALYSIS.md lines 180-236

---

#### File 2: `GameBoard/AI/AIEvaluator.gd`
**Purpose**: Base class for all scoring components

**Key Properties**:
- `evaluator_name: String` - For debugging
- `weight: float` - Importance (0.0-1.0)

**Key Methods**:
```gdscript
func evaluate(action: Dictionary, actor: Unit, context: AIContext) -> float
    # Returns -1.0 to 1.0 score

func normalize(value, min_val, max_val) -> float
func inverse_normalize(value, min_val, max_val) -> float
```

**Location**: `GameBoard/AI/AIEvaluator.gd`
**Reference**: AI_SYSTEM_ANALYSIS.md lines 141-163

---

#### File 3: `GameBoard/AI/AIBehavior.gd`
**Purpose**: Base class for all AI behaviors

**Key Properties**:
- `behavior_name: String`
- `description: String`
- `evaluators: Array[AIEvaluator]`

**Key Methods**:
```gdscript
func decide_action(actor: Unit, context: AIContext) -> Dictionary
    # 1. Generate candidate actions
    # 2. Score each with evaluators
    # 3. Return best action

func evaluate_action(action, actor, context) -> float
    # Sum scores from all evaluators

func _generate_candidate_actions(actor, context) -> Array
    # Returns: WAIT, MOVE (all cells), ATTACK (all targets)
```

**Location**: `GameBoard/AI/AIBehavior.gd`
**Reference**: AI_SYSTEM_ANALYSIS.md lines 72-139

---

### Phase 2: Core Evaluators (4 files) ⏳

#### File 4: `GameBoard/AI/Evaluators/TargetHealthEvaluator.gd`
**Purpose**: Prefers attacking low-HP enemies

**Logic**:
```gdscript
# Only scores ATTACK actions
# Lower HP = higher score (finish weak enemies)
# Score = inverse_normalize(hp_ratio, 0, 1)
```

**Location**: `GameBoard/AI/Evaluators/TargetHealthEvaluator.gd`
**Reference**: AI_SYSTEM_ANALYSIS.md lines 310-327

---

#### File 5: `GameBoard/AI/Evaluators/DistanceToTargetEvaluator.gd`
**Purpose**: Prefers moving closer to enemies

**Logic**:
```gdscript
# Only scores MOVE actions
# Find nearest enemy
# Distance from move_cell to enemy
# Closer = higher score
```

**Location**: `GameBoard/AI/Evaluators/DistanceToTargetEvaluator.gd`
**Reference**: AI_SYSTEM_ANALYSIS.md lines 332-357

---

#### File 6: `GameBoard/AI/Evaluators/SafetyEvaluator.gd`
**Purpose**: Avoids dangerous positions

**Logic**:
```gdscript
# Scores all action types
# Count enemies in attack range of target_cell
# Calculate threat based on enemy attack/actor defense
# More threat = lower score
```

**Location**: `GameBoard/AI/Evaluators/SafetyEvaluator.gd`
**Reference**: AI_SYSTEM_ANALYSIS.md lines 362-392

---

#### File 7: `GameBoard/AI/Evaluators/DamageOutputEvaluator.gd`
**Purpose**: Maximizes damage dealt

**Logic**:
```gdscript
# Only scores ATTACK actions
# Use combat_system.predict_damage()
# Score based on: damage amount, kill potential, hit chance
```

**Location**: `GameBoard/AI/Evaluators/DamageOutputEvaluator.gd`
**Reference**: AI_SYSTEM_ANALYSIS.md lines 397-427

---

### Phase 3: Concrete Behaviors (3 files) ⏳

#### File 8: `GameBoard/AI/Behaviors/AggressiveBehavior.gd`
**Purpose**: High damage, low safety

**Setup**:
```gdscript
extends AIBehavior

func _init():
    evaluators = [
        TargetHealthEvaluator.new(2.0),
        DistanceToTargetEvaluator.new(1.5),
        DamageOutputEvaluator.new(2.0),
        SafetyEvaluator.new(0.5)  # Low weight
    ]
```

**Location**: `GameBoard/AI/Behaviors/AggressiveBehavior.gd`
**Reference**: AI_SYSTEM_ANALYSIS.md lines 238-250

---

#### File 9: `GameBoard/AI/Behaviors/DefensiveBehavior.gd`
**Purpose**: High safety, low aggression

**Setup**:
```gdscript
extends AIBehavior

func _init():
    evaluators = [
        SafetyEvaluator.new(2.0),  # High weight
        AllyProximityEvaluator.new(1.5),  # Stay with team
        ThreatResponseEvaluator.new(1.0),
        DistanceToTargetEvaluator.new(0.5)  # Low weight
    ]
```

**Note**: For Phase 3, we can skip AllyProximityEvaluator and ThreatResponseEvaluator initially, just use:
- SafetyEvaluator(2.0)
- DistanceToTargetEvaluator(0.5)

**Location**: `GameBoard/AI/Behaviors/DefensiveBehavior.gd`
**Reference**: AI_SYSTEM_ANALYSIS.md lines 255-267

---

#### File 10: `GameBoard/AI/Behaviors/SupportBehavior.gd`
**Purpose**: Assists allies (simplified for now)

**Setup**:
```gdscript
extends AIBehavior

func _init():
    evaluators = [
        SafetyEvaluator.new(1.5),
        DistanceToTargetEvaluator.new(0.5)  # Low aggression
    ]
```

**Note**: Full support logic requires ability evaluators (Phase 4)

**Location**: `GameBoard/AI/Behaviors/SupportBehavior.gd`
**Reference**: AI_SYSTEM_ANALYSIS.md lines 272-284

---

### Phase 4: Integration ⏳

#### Update 1: `GameBoard/AIController.gd`
**Changes**:
1. Add `unit_memory: Dictionary` property (Unit -> memory)
2. Update `decide_action()` to:
   - Create AIContext
   - Restore unit memory
   - Cache walkable_cells, attackable_targets
   - Get unit's ai_behavior (or default to Aggressive)
   - Call behavior.decide_action()
   - Save unit memory
   - Return action

**Location**: Modify existing file
**Reference**: AI_SYSTEM_ANALYSIS.md lines 432-463

---

#### Update 2: `Units/Unit.gd`
**Changes**:
1. Add property: `@export var ai_behavior: AIBehavior = null`
2. That's it!

**Location**: Modify existing file
**Reference**: AI_SYSTEM_ANALYSIS.md lines 468-471

---

#### Update 3: `Main.tscn` (Optional)
**Changes**:
1. Assign behaviors to enemy units:
   - Enemy1: AggressiveBehavior resource
   - Enemy2: DefensiveBehavior resource
2. Or leave null to use default (Aggressive)

**Location**: Godot editor
**Reference**: Not in analysis doc, but straightforward

---

### Phase 5: Testing ⏳

#### Test Scenarios
1. **Aggressive AI**:
   - Enemy moves toward player
   - Attacks lowest HP target
   - Ignores danger

2. **Defensive AI**:
   - Enemy stays back if safe
   - Avoids risky positions
   - Only engages when safe

3. **Action Scoring**:
   - Log evaluator scores
   - Verify best action chosen
   - Debug with print statements

4. **Memory**:
   - Track unit goals across turns
   - Verify memory persists
   - Test memory clearing on death

---

## File Creation Order

**Recommended sequence**:
1. ✅ AIContext.gd (no dependencies)
2. ✅ AIEvaluator.gd (no dependencies)
3. ✅ AIBehavior.gd (depends on AIEvaluator, AIContext)
4. ✅ TargetHealthEvaluator.gd (extends AIEvaluator)
5. ✅ DistanceToTargetEvaluator.gd (extends AIEvaluator)
6. ✅ SafetyEvaluator.gd (extends AIEvaluator)
7. ✅ DamageOutputEvaluator.gd (extends AIEvaluator)
8. ✅ AggressiveBehavior.gd (extends AIBehavior, uses evaluators)
9. ✅ DefensiveBehavior.gd (extends AIBehavior, uses evaluators)
10. ✅ SupportBehavior.gd (extends AIBehavior, uses evaluators)
11. ✅ Update AIController.gd
12. ✅ Update Unit.gd
13. ✅ Test in Main.tscn

---

## Key Integration Points

### 1. AIController.decide_action() Signature (DO NOT CHANGE)
```gdscript
func decide_action(
    actor: Unit,
    game_state: GameState,
    walkable_cells: Array,
    combat_system: CombatSystem = null
) -> Dictionary
```
**Why**: GameBoard calls this, don't break the interface!

---

### 2. Action Dictionary Format (DO NOT CHANGE)
```gdscript
{
    "type": AIController.ActionType,  # MOVE, WAIT, or ATTACK
    "target_cell": Vector2,
    "target_unit": Unit or null
}
```
**Why**: GameBoard expects this format!

---

### 3. ActionType Enum (KEEP AS IS)
```gdscript
enum ActionType { MOVE, WAIT, ATTACK }
```
**Why**: Used throughout codebase!

---

## Backward Compatibility

### Fallback Strategy
If unit has no `ai_behavior` set:
```gdscript
var behavior = actor.ai_behavior if actor.ai_behavior else AggressiveBehavior.new()
```

### Old System Removal
- **Keep** old enum `AIBehavior` (AGGRESSIVE, etc.) for now
- **Keep** old methods (`_decide_aggressive_move`, etc.) as reference
- **Remove** in cleanup phase after testing

---

## Debug Helpers

### Log Evaluator Scores
```gdscript
# In AIBehavior.evaluate_action()
for evaluator in evaluators:
    var score = evaluator.evaluate(action, actor, context)
    print("[", evaluator.evaluator_name, "] Score: ", score * evaluator.weight)
```

### Log Best Action
```gdscript
# In AIBehavior.decide_action()
print("[", behavior_name, "] Best action: ", best_action.type, " Score: ", best_score)
```

### Visualize Scoring
```gdscript
# Future: Draw debug overlay showing scores for each cell
```

---

## Common Pitfalls

### ❌ Don't Forget class_name
```gdscript
class_name AIEvaluator  # REQUIRED for preload/instantiation
extends Resource
```

### ❌ Don't Forget extends
```gdscript
# Evaluators
extends Resource  # NOT Node!

# Behaviors
extends Resource  # NOT Node!

# Context
extends RefCounted  # NOT Resource!
```

### ❌ Don't Break Action Format
```gdscript
# WRONG
return {"action": "move", "cell": Vector2(1, 1)}

# CORRECT
return {
    "type": AIController.ActionType.MOVE,
    "target_cell": Vector2(1, 1),
    "target_unit": null
}
```

### ❌ Don't Modify game_state
```gdscript
# GameState is immutable!
# Don't: game_state.all_units.append(...)
# Context.memory is for mutable state
```

---

## Performance Considerations

### Optimization 1: Cache Evaluators
```gdscript
# In Behavior._init()
# Create evaluators ONCE, not every decide_action()
evaluators = [
    TargetHealthEvaluator.new(2.0),
    # ...
]
```

### Optimization 2: Early Exit
```gdscript
# In Evaluator.evaluate()
if action.type != AIController.ActionType.ATTACK:
    return 0.0  # Skip irrelevant actions
```

### Optimization 3: Limit Candidates
```gdscript
# Don't evaluate EVERY walkable cell
# Sample or prune candidates first
```

---

## Verification Checklist

Before marking Phase complete:

### Phase 1
- [ ] AIContext.gd compiles without errors
- [ ] AIEvaluator.gd compiles without errors
- [ ] AIBehavior.gd compiles without errors
- [ ] Can instantiate all three classes
- [ ] class_name declarations work

### Phase 2
- [ ] All 4 evaluators compile
- [ ] Can instantiate each evaluator
- [ ] evaluate() returns float in range
- [ ] Weights are applied correctly

### Phase 3
- [ ] All 3 behaviors compile
- [ ] Behaviors create evaluators in _init()
- [ ] decide_action() returns valid action dict
- [ ] Can assign behavior to unit

### Phase 4
- [ ] AIController uses new system
- [ ] Old behavior still works (fallback)
- [ ] Unit.ai_behavior property exists
- [ ] No errors in console

### Phase 5
- [ ] Aggressive AI attacks aggressively
- [ ] Defensive AI plays safe
- [ ] Actions make sense
- [ ] No crashes or infinite loops

---

## Success Criteria

**System is complete when**:
1. ✅ All 10 files created and compile
2. ✅ Enemy units can use different behaviors
3. ✅ Behaviors make intelligent decisions
4. ✅ Can create custom behaviors easily
5. ✅ No errors in console during gameplay
6. ✅ Old system still works as fallback

---

## Quick Start Commands

```bash
# Create folder structure
mkdir -p GameBoard/AI
mkdir -p GameBoard/AI/Behaviors
mkdir -p GameBoard/AI/Evaluators

# Verify files
ls GameBoard/AI/
ls GameBoard/AI/Behaviors/
ls GameBoard/AI/Evaluators/
```

---

## Next Steps

1. **Review this plan** - Make sure you understand it
2. **Read AI_SYSTEM_ANALYSIS.md** - See full code examples
3. **Tell me to start** - I'll implement Phase 1-3 in order
4. **Test each phase** - Verify before moving to next
5. **Iterate** - Tune evaluator weights based on gameplay

---

## Reference Documents

- **AI_SYSTEM_ANALYSIS.md** - Full architecture, code examples, rationale
- **AI_IMPLEMENTATION_PLAN.md** - This file, step-by-step guide
- **Existing Files**:
  - `GameBoard/AIController.gd` - Current implementation
  - `GameBoard/GameState.gd` - Query API
  - `GameBoard/IntentManager.gd` - Intent system (unchanged)

---

**Status**: 📋 Ready to implement when you say "go"!
**Estimated Implementation Time**:
- Phase 1-3: ~1 hour
- Phase 4-5: ~30 minutes
- **Total**: ~1.5 hours

**Last Updated**: January 2026

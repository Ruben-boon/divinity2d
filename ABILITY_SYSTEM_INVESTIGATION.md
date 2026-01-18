# Ability System Investigation Report

## Executive Summary

The ability system in div22d is **exclusively designed for PlayerUnit** and **completely inaccessible to EnemyUnit**. While the framework exists for potential enemy ability support, there are explicit code barriers preventing it.

---

## 1. Do Enemies Have Access to Abilities?

**Answer: NO**

### Evidence:

**Location**: `/Users/ruben/div22d/Abilities/Ability.gd:136-140`

```gdscript
## Returns AI priority for this ability (0-100, higher = more preferred).
## NOTE: Only works with PlayerUnit (requires action points).
func get_ai_priority(actor: Unit, game_state: GameState) -> int:
	# Only PlayerUnit has action points
	if not actor is PlayerUnit:
		return 0  # ← Returns 0 for EnemyUnit, making ability unusable
```

**Key Points:**
- Abilities explicitly check `if not actor is PlayerUnit: return 0`
- EnemyUnit has NO `abilities` array (unlike PlayerUnit which has `@export var abilities: Array[Ability]`)
- The `can_use()` method relies on `actor.can_afford(action_point_cost)`, which only exists on PlayerUnit
- EnemyUnit uses a completely different system: **Intent System** for attacks

### Class Comparison:

| Feature | PlayerUnit | EnemyUnit |
|---------|-----------|-----------|
| Abilities Array | ✅ `@export var abilities: Array[Ability]` | ❌ None |
| Action Points | ✅ `var current_action_points` | ❌ None |
| can_afford() | ✅ Implemented | ❌ None |
| Intent System | ❌ None | ✅ attack_range, attack_type, attack_damage |
| Attack Types | ❌ None | ✅ MELEE, RANGED_DIRECT, RANGED_PROJECTILE |

---

## 2. How Are Abilities Structured and Assigned to Units?

### Ability Class Structure

**File**: `/Users/ruben/div22d/Abilities/Ability.gd`

```gdscript
class_name Ability
extends Resource

# Basic Info
@export var ability_name: String = "Unnamed Ability"
@export var description: String = ""
@export var icon: Texture = null

# Resource Costs
@export var action_point_cost: int = 2
@export var cooldown_turns: int = 0
var current_cooldown: int = 0

# Range & Targeting
@export var range: int = 1
@export var requires_line_of_sight: bool = false
@export var targeting_pattern: TargetingPattern = null

# Effects & Conditions
@export var effects: Array[AbilityEffect] = []
@export var conditions: Array[AbilityCondition] = []
@export var modifiers: Array[AbilityModifier] = []

# AI Behavior
@export var ai_priority: int = 50  # 0-100, higher = preferred
```

### Key Methods:

1. **can_use(actor, game_state) → bool**
   - Checks cooldown, action points, conditions
   - Validates that valid targets exist
   - **FAILS for EnemyUnit** (no action points)

2. **get_valid_targets(actor, game_state) → Array[Vector2]**
   - Delegates to targeting_pattern
   - Returns all cells that can be targeted

3. **execute(actor, target_cell, game_board) → void**
   - Verifies can_use()
   - Spends action points
   - Plays animation
   - Applies all effects to affected cells

4. **get_ai_priority(actor, game_state) → int**
   - Returns 0 if actor is not PlayerUnit
   - Returns priority score (0-100) for player units only

### Assignment to PlayerUnit:

**File**: `/Users/ruben/div22d/Units/PlayerUnit.gd`

```gdscript
@export_group("Abilities")
## All abilities this unit has learned (includes basic attack).
@export var abilities: Array[Ability] = []
## Maximum number of ability slots.
@export var max_ability_slots: int = 4

func learn_ability(ability: Ability) -> bool:
	if abilities.size() >= max_ability_slots:
		return false
	abilities.append(ability)
	EventBus.ability_learned.emit(self, ability)
	return true

func get_usable_abilities(game_state: GameState) -> Array[Ability]:
	var usable: Array[Ability] = []
	for ability in abilities:
		if ability and can_use_ability(ability, game_state):
			usable.append(ability)
	return usable
```

---

## 3. Difference Between Player Abilities and Enemy Attacks

### Player Attack System (Ability-Based)

1. **Triggered by**: Player input via AbilityBar UI
2. **Cost**: Action Points (1-N AP per ability)
3. **Execution**: 
   - UI displays all learned abilities
   - Player selects ability and target
   - AbilityAction wraps the ability in Command Pattern
   - ability.execute() handles damage/effects

### Enemy Attack System (Intent-Based)

1. **Triggered by**: AI Controller after movement
2. **Cost**: None (automatic)
3. **Execution**:
   - **Phase 1**: Execute stored intent from previous turn
   - **Phase 2**: Move (if beneficial)
   - **Phase 3**: Create new intent for next turn

**Intent System Details** (Stored in IntentManager):

```gdscript
# From AIController.decide_intent()
match actor.attack_type:
	EnemyUnit.AttackType.MELEE:
		→ MeleeIntent (adjacent attack)
	EnemyUnit.AttackType.RANGED_DIRECT:
		→ RangedDirectIntent (line of sight)
	EnemyUnit.AttackType.RANGED_PROJECTILE:
		→ RangedProjectileIntent (physical projectile)
```

**Execution Flow**:
```
Enemy Turn Start
├─ Execute stored intent from last turn (if exists)
├─ Move toward optimal position
└─ Create new intent for next turn
     (damage resolves NEXT turn, telegraphing the attack)
```

### Key Differences:

| Aspect | Player (Ability) | Enemy (Intent) |
|--------|-----------------|---------|
| **Triggering** | Player click | AI decision + intent system |
| **Cost** | Action Points | None |
| **Damage Timing** | Immediate | Next turn (telegraphed) |
| **Customization** | Full TargetingPattern + Effects system | Fixed attack_type + attack_damage |
| **Cooldowns** | Per-ability cooldown | None |
| **Flexibility** | Abilities array + conditions | attack_range + attack_type only |

---

## 4. Enemy Ability Support Systems

### What EXISTS for Potential Enemy Abilities:

1. **AI Context** (`/Users/ruben/div22d/GameBoard/AI/AIContext.gd`)
   - Caches attackable_targets for evaluation
   - Could theoretically support ability targeting

2. **AI Behavior System** (`/Users/ruben/div22d/GameBoard/AI/AIBehavior.gd`)
   - Evaluator-based scoring for action selection
   - Can theoretically score ability actions
   - **BUT**: Line 74-77 shows commented-out code:
     ```gdscript
     # Future: Add ABILITY actions
     # for ability in actor.abilities:
     #     for target in ability.get_valid_targets(...):
     #         actions.append(...)
     ```

3. **AbilityAction Wrapper** (`/Users/ruben/div22d/Actions/AbilityAction.gd`)
   - Wraps Ability in Command Pattern
   - Works with any Unit type (theoretically)
   - **BUT**: Relies on ability.can_use() which blocks EnemyUnit

### What PREVENTS Enemy Abilities:

1. **No Abilities Array on EnemyUnit**
   - EnemyUnit extends Unit but doesn't add `abilities: Array[Ability]`
   - No learn_ability() or get_usable_abilities() methods

2. **No Action Point System for Enemies**
   - Ability.can_use() checks `actor.can_afford(action_point_cost)`
   - EnemyUnit has no action points or can_afford() method
   - Would fail the first check: `if not actor.can_afford(action_point_cost): return false`

3. **Explicit Type Check in get_ai_priority()**
   - Returns 0 if actor is not PlayerUnit
   - No fallback for EnemyUnit

4. **Commented-out Code in AIBehavior**
   - Future support is planned but not implemented
   - Shows developer awareness that enemies could use abilities

---

## 5. How the Ability Class Works and Compatibility

### Ability Execution Flow:

```
1. can_use(actor, game_state)
   ├─ Check cooldown
   ├─ Check action_point_cost (FAILS for EnemyUnit - no method)
   └─ Check conditions

2. execute(actor, target_cell, game_board)
   ├─ Build game_state
   ├─ Verify can_use()
   ├─ actor.spend_action_points() (FAILS for EnemyUnit)
   ├─ Set cooldown
   ├─ actor.play_attack(target_cell)
   ├─ Get affected cells from targeting_pattern
   ├─ For each affected cell:
   │  └─ Apply all effects
   └─ Emit ability_used signal
```

### Why EnemyUnit Can't Use Abilities:

```gdscript
# Ability.gd line 38
if not actor.can_afford(action_point_cost):  # ← RuntimeError for EnemyUnit
	return false

# Ability.gd line 78
actor.spend_action_points(action_point_cost)  # ← RuntimeError for EnemyUnit
```

**Solution would require**:
1. Add `abilities: Array[Ability]` to EnemyUnit
2. Add action point system OR modify can_use() to skip AP check
3. Implement get_ai_priority() support in AIBehavior
4. Uncomment and implement ability action generation in AIBehavior

---

## 6. Current Enemy Attack System (Intent-Based)

### Why Intents Instead of Abilities:

**Advantage**: Telegraphing
- Enemies show their next action before executing
- Players can strategize and react
- Creates tension and fairness

**How It Works**:

1. **Turn N (Enemy Move Phase)**:
   ```gdscript
   # From GameBoard._execute_ai_turn()
   var action = ai_controller.decide_action(enemy, ...)
   # Execute MOVE action only
   await _execute_move(enemy, action.target_cell, ...)
   ```

2. **Turn N (Intent Creation Phase)**:
   ```gdscript
   # After movement, create intent for NEXT turn
   var new_intent = ai_controller.decide_intent(enemy, game_state)
   intent_manager.register_intent(enemy, new_intent)
   ```

3. **Turn N+1 (Enemy Attack Phase)**:
   ```gdscript
   # Execute the stored intent first
   if intent_manager.has_intent(enemy):
       await intent_manager.execute_intent(enemy, game_state)
   ```

### Intent Types:

```gdscript
# EnemyUnit.AttackType enum
MELEE              # Adjacent tile (range 1)
RANGED_DIRECT      # Line of sight, ignores blocking
RANGED_PROJECTILE  # Physical projectile, blocked by units
```

Each intent type:
- Calculates target cells dynamically
- Shows visual indicator before damage
- Can be affected by position changes

---

## File Structure Summary

### Ability System Files:

```
Abilities/
├── Ability.gd                 # Base ability class (PlayerUnit only)
├── AbilityEffects/
│   ├── DamageEffect.gd       # Apply damage
│   ├── HealEffect.gd         # Healing
│   ├── PushEffect.gd         # Movement effect
│   └── ...
├── TargetingPatterns/
│   ├── SingleTargetPattern.gd
│   ├── CircleAoEPattern.gd
│   ├── LinePattern.gd
│   └── ...
├── AbilityConditions/         # Conditions to cast ability
├── AbilityModifiers/          # Modify ability behavior
└── [Specific abilities]/
    ├── ShieldBashAbility.gd   # Example: melee + push
    ├── DashStrikeAbility.gd
    ├── ChargeStrikeAbility.gd
    └── ...
```

### Enemy Attack System Files:

```
GameBoard/
├── AIController.gd            # Enemy decision-making
├── AI/
│   ├── AIBehavior.gd         # Base behavior class
│   ├── AIContext.gd          # Context for decisions
│   └── Evaluators/           # Score actions
├── IntentManager.gd          # Stores + executes intents
└── IntentVisualizer.gd       # Shows intent preview

Actions/
├── Intents/
│   ├── Intent.gd
│   ├── MeleeIntent.gd
│   ├── RangedDirectIntent.gd
│   └── RangedProjectileIntent.gd
```

---

## Design Implications

### Current Philosophy:

1. **PlayerUnit = Strategic Resource Management**
   - Limited action points per turn
   - Choose between movement + abilities
   - Cooldowns create ability gating
   - Variety through ability combinations

2. **EnemyUnit = Telegraphed Threats**
   - No resource limitations
   - Abilities through intents (telegraphed attacks)
   - Behavior determined by AIBehavior
   - Attack types fixed per unit type

### Why Not Add Enemy Abilities?

**Potential Issues**:

1. **Unfair Advantage**: Enemies could spam abilities without AP cost
2. **Complexity**: Ability targeting on top of intent system creates confusion
3. **Telegraphing**: Intents show intent; abilities don't (unless modified)
4. **Balance**: Player abilities cost AP; enemy abilities wouldn't

**How to Add (if needed)**:

1. Modify Ability.can_use() to optionally skip AP check
2. Add abilities: Array[Ability] to EnemyUnit
3. Modify AIBehavior to generate ability actions
4. Create "EnemyAbilityIntent" wrapper for telegraphing
5. Modify IntentManager to handle ability execution

---

## Conclusion

The ability system is **fundamentally a PlayerUnit feature** with no support for EnemyUnit. This is intentional design:

- **Players**: Use abilities through action points (strategic)
- **Enemies**: Use intents for attacks (telegraphed)

The architectural separation is clear and purposeful. Adding enemy ability support would require:
1. Changes to Ability class (AP check override)
2. New properties on EnemyUnit
3. AIBehavior implementation for ability targeting
4. Intent wrapping for telegraphing

The commented-out code in AIBehavior suggests this was considered but deferred as a future feature.


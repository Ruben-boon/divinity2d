# Tactical RPG System - Architecture Analysis

**Last Updated:** January 2026
**Purpose:** Comprehensive schematic overview for planning extensibility refactor (relics, modifiers, event hooks)

---

## Table of Contents

1. [System Components](#section-1-system-components)
2. [Data Flow Diagrams](#section-2-data-flow-diagrams)
3. [Dependency Graph](#section-3-dependency-graph)
4. [Event System](#section-4-event-system)
5. [Extension Points Analysis](#section-5-extension-points-analysis)
6. [Problem Areas for Extensibility](#section-6-problem-areas-for-extensibility)

---

## Section 1: System Components

### 1.1 Core Game Loop

**GameBoard** (`GameBoard/GameBoard.gd`)
- **Responsibilities:**
  - Main game orchestrator and spatial index (`_units` dictionary: Vector2 → Unit)
  - Movement execution for all units (player & AI)
  - Ability targeting and execution coordination
  - Delegates turn management to TurnManager
  - Delegates AI decisions to AIController
  - Owns all manager instances
- **What it owns:**
  - `_units: Dictionary` - Spatial index of all units
  - `_walkable_cells: Array` - Cached walkable cells for selected unit
  - `_attackable_targets: Array` - Cached attack targets
  - Turn action tracking (`_has_moved_this_turn`)
  - Ability targeting state (`_is_targeting_ability`, `_selected_ability`)
- **What it controls:**
  - Unit movement via `move_unit_to_cell()` and `_execute_move()`
  - Ability execution via `_execute_ability()`
  - Player input handling (cursor clicks, ability selection)
  - AI turn execution via `_execute_ai_turn()`
  - Visual overlays (UnitOverlay, UnitPath)

**TurnManager** (`GameBoard/TurnManager.gd`)
- **Responsibilities:**
  - Maintains initiative queue sorted by speed
  - Tracks current unit and round number
  - Processes status effects at turn boundaries
  - Handles turn progression and round cycling
- **What it owns:**
  - `initiative_queue: Array[Unit]` - Turn order queue
  - `current_unit_index: int` - Current turn position
  - `round_number: int` - Current round
- **What it controls:**
  - Turn advancement via `advance_turn()`
  - Initiative recalculation when speed changes
  - Unit insertion/removal from queue
  - Status effect processing at turn start/end
  - Action point restoration for PlayerUnits

### 1.2 AI & Combat Systems

**AIController** (`GameBoard/AIController.gd`)
- **Responsibilities:**
  - Enemy decision-making for movement and attacks
  - Intent creation (what enemy will do next turn)
  - Ability evaluation and target selection
  - Positioning logic for movement-based abilities
- **What it owns:**
  - `unit_memory: Dictionary` - Persistent AI memory (Unit → memory dict)
  - Legacy enum-based behaviors (AGGRESSIVE, DEFENSIVE, etc.)
  - Modular AIBehavior system (new)
- **What it controls:**
  - Action decisions via `decide_action()` (returns action dict)
  - Intent creation via `decide_intent()` (returns Intent object)
  - Ability scoring and prioritization
  - Attack position calculation for ranged units
  - Movement vs ability trade-offs

**IntentManager** (`GameBoard/IntentManager.gd`)
- **Responsibilities:**
  - Tracks all active enemy intents (Into the Breach style)
  - Manages intent visualization on game board
  - Executes intents at turn start
  - Handles opportunity attacks when player moves
  - Updates intents when units move/die
- **What it owns:**
  - `active_intents: Dictionary` - Unit → Intent mapping
  - `units_that_opportunity_attacked: Array[Unit]` - Prevents double-attacks
- **What it controls:**
  - Intent registration and cancellation
  - Intent execution and animation
  - Opportunity attack triggers
  - Intent visualization (via Intent.visualize())
  - Global intent updates on movement/death

**CombatSystem** (mentioned in code, location unclear)
- **Responsibilities:**
  - Attack resolution and damage calculation
  - Attackable target determination
- **Status:** Referenced but implementation not fully visible in read files

### 1.3 Unit System

**Unit** (`Units/Unit.gd`)
- **Responsibilities:**
  - Base class for all units (extends Path2D)
  - Health, stats, and status effect tracking
  - Movement animation along curves
  - Visual feedback (damage numbers, shake, flash)
- **What it owns:**
  - Core stats: `max_health`, `current_health`, `speed`, `attack`, `crit_chance`
  - Movement: `move_range`, `move_speed`, `cell` (grid position)
  - `status_effects: Array[StatusEffect]` - Active status effects
  - Visual components: `_sprite`, `_anim_player`, `_path_follow`, `health_bar`
- **What it controls:**
  - Movement animation via `walk_along(path)`
  - Attack/idle/walk animations
  - Damage/healing application
  - Status effect processing (calls effects, filters expired)
  - Death trigger via `die()`

**PlayerUnit** (extends Unit, not fully read)
- **Additional Responsibilities:**
  - Action point system (AP-based turns)
  - Player-specific abilities
  - AP restoration and cooldown ticking

**EnemyUnit** (extends Unit, not fully read)
- **Additional Responsibilities:**
  - Enemy-specific attack types (MELEE, RANGED_DIRECT, RANGED_PROJECTILE)
  - Ability cooldown tracking (`ability_cooldowns: Dictionary`)
  - Enemy AI behavior assignment

### 1.4 Ability System

**Ability** (`Abilities/Ability.gd`)
- **Responsibilities:**
  - Defines ability stats (cost, cooldown, range, priority)
  - Composes TargetingPattern + AbilityEffects
  - Executes ability flow (movement → animation → effects)
  - Validates ability usage
- **What it owns:**
  - `action_point_cost: int`, `cooldown_turns: int`, `current_cooldown: int`
  - `range: int`, `requires_line_of_sight: bool`
  - `targeting_pattern: TargetingPattern` - How to target
  - `effects: Array[AbilityEffect]` - What happens when executed
  - `conditions: Array[AbilityCondition]` - When it can be used
  - `modifiers: Array[AbilityModifier]` - Currently unused!
  - `ai_priority: int` - AI evaluation score
- **What it controls:**
  - `can_use()` validation (AP, cooldown, conditions, valid targets)
  - `get_valid_targets()` delegation to targeting pattern
  - `get_affected_cells()` delegation to targeting pattern
  - `execute()` orchestration (movement if needed → AP cost → animation → effects)

**TargetingPattern** (`Abilities/TargetingPatterns/TargetingPattern.gd`)
- **Responsibilities:**
  - Defines WHAT can be targeted (valid cells)
  - Defines WHAT AREA is affected (AoE shape)
  - Determines if movement is required (position-based vs target-based)
- **Key Methods:**
  - `get_valid_targets()` - Returns targetable cells
  - `get_affected_cells()` - Returns cells that will be hit
  - `returns_positions()` - True for movement-based abilities (like Swipe)
  - `requires_movement_to()` - True if target_cell != caster_cell for position-based

**AbilityEffect** (`Abilities/AbilityEffects/AbilityEffect.gd`)
- **Responsibilities:**
  - Base class for all ability effects
  - Executes a specific action on a target
- **Concrete Implementations:**
  - `DamageEffect` - Deals damage (supports scaling, crits, damage types)
  - `HealEffect` - Heals HP
  - `ApplyStatusEffect` - Applies a status effect
  - `PushEffect` - Pushes units away (NOTE: requires game_board, currently broken)
  - `MoveEffect` - Moves units (teleport, charge, etc.)
- **Key Methods:**
  - `execute(caster, target, game_state, game_board)` - Performs the effect
  - `get_preview()` - Returns tooltip info

### 1.5 Status Effect System

**StatusEffect** (`StatusEffects/StatusEffect.gd`)
- **Responsibilities:**
  - Base class for buffs/debuffs
  - Stat modifiers (speed, attack, movement)
  - Behavior flags (prevents_action, prevents_movement)
  - Per-turn effects (damage_per_turn, heal_per_turn)
- **What it owns:**
  - `duration: int` - Remaining turns (-1 = permanent)
  - Modifiers: `speed_modifier`, `attack_modifier`, `movement_modifier`
  - Flags: `prevents_action`, `prevents_movement`
  - DoT/HoT: `damage_per_turn`, `heal_per_turn`
- **Lifecycle Hooks:**
  - `on_applied()` - When first applied
  - `on_turn_start()` - Beginning of unit's turn (apply DoT/HoT)
  - `on_turn_end()` - End of unit's turn (decrement duration)

**Concrete Status Effects:**
- `PoisonEffect` - Damage over time
- `HasteEffect` - Speed boost
- `StunEffect` - Prevents action
- `RegenerationEffect` - Healing over time
- `BurnEffect` - Damage over time (fire variant)
- `DefenseBuffEffect` - Defense increase

### 1.6 Intent System (Into the Breach Style)

**Intent** (`Actions/Intents/Intent.gd`)
- **Responsibilities:**
  - Base class for enemy attack previews
  - Shows what enemy will do NEXT turn
  - Targets TILES, not units
- **What it owns:**
  - `caster: Unit`, `target_cell: Vector2`, `damage: int`
  - `has_been_executed: bool` - Prevents double-execution (opportunity attacks)
  - `indicator_texture: Texture`, `indicator_color: Color`
- **Key Methods:**
  - `is_valid()` - Checks if intent can still execute
  - `execute(game_state)` - Plays animation and deals damage
  - `visualize()` / `hide()` - Shows/hides visual indicator
  - `on_unit_moved()` - Updates when units move

**Concrete Intent Types:**
- `MeleeIntent` - Adjacent tile attack
- `RangedDirectIntent` - Straight-line ranged attack (ignores blocking)
- `RangedProjectileIntent` - Projectile attack (stops at first unit)
- `AbilityIntent` - Enemy ability usage preview (supports AoE, movement-based)

### 1.7 Event System

**EventBus** (`autoload/EventBus.gd`)
- **Responsibilities:**
  - Central event hub for game-wide signals
  - Enables loose coupling between systems
- **What it owns:**
  - 40+ signals across 8 categories:
    - Combat (damaged, healed, died, attacks)
    - Movement (moved, pushed, pulled, teleported)
    - Tiles (entered, exited, effects)
    - Status effects (applied, expired, triggered)
    - Abilities (used, failed, learned)
    - Intents (created, executed, cancelled)
    - Turns (started, ended, round completed)
    - UI (selected, deselected, action selected)

### 1.8 Supporting Systems

**Grid** (`GameBoard/Grid.gd` + `Grid.tres`)
- Shared resource for coordinate conversion
- `size: Vector2` (20x20), `cell_size: Vector2` (80x80)
- Methods: `calculate_map_position()`, `calculate_grid_coordinates()`, `is_within_bounds()`

**Pathfinder** (`GameBoard/Pathfinder.gd`)
- A* pathfinding with AStarGrid2D
- Manhattan heuristic, no diagonals

**GameState** (`GameBoard/GameState.gd`)
- Immutable snapshot for AI decision-making
- Spatial queries without exposing GameBoard internals
- Cached unit lists: `all_units`, `player_units`, `enemy_units`
- `units_by_cell: Dictionary` - Spatial index
- Query methods: `get_unit_at()`, `get_units_in_range()`, `find_nearest_unit()`

**CollisionSystem** (referenced, not fully read)
- Collision detection for movement
- Damage on collision resolution

**MovementOverlayManager** (referenced, not fully read)
- Manages visual overlays for walkable cells
- Shows movement costs, ability targets, AoE previews

---

## Section 2: Data Flow Diagrams

### 2.1 Player Turn Flow (Ability Execution)

```
┌─────────────────────────────────────────────────────────────────────┐
│ PLAYER TURN START                                                   │
└─────────────────────────────────────────────────────────────────────┘
                             │
                             ▼
┌─────────────────────────────────────────────────────────────────────┐
│ TurnManager.advance_turn()                                          │
│  ├─ Process status effects (turn_start)                             │
│  ├─ Restore action points (PlayerUnit)                              │
│  ├─ Tick ability cooldowns                                          │
│  └─ Emit turn_started signal                                        │
└─────────────────────────────────────────────────────────────────────┘
                             │
                             ▼
┌─────────────────────────────────────────────────────────────────────┐
│ GameBoard._on_turn_started(unit)                                    │
│  ├─ Reset _has_moved_this_turn = false                              │
│  ├─ _select_unit(unit)                                              │
│  │   ├─ unit.is_selected = true                                     │
│  │   ├─ _walkable_cells = get_walkable_cells(unit)                  │
│  │   │   └─ MovementOverlayManager.show_movement() ◄─── Overlay!    │
│  │   └─ _unit_path.initialize(_walkable_cells)                      │
│  └─ TurnOrderUI.highlight_current(unit)                             │
└─────────────────────────────────────────────────────────────────────┘
                             │
                             ▼
┌─────────────────────────────────────────────────────────────────────┐
│ PLAYER INPUT: Click Ability Button                                  │
└─────────────────────────────────────────────────────────────────────┘
                             │
                             ▼
┌─────────────────────────────────────────────────────────────────────┐
│ AbilityBar.ability_selected ──signal──> GameBoard                   │
└─────────────────────────────────────────────────────────────────────┘
                             │
                             ▼
┌─────────────────────────────────────────────────────────────────────┐
│ GameBoard._on_ability_selected(ability)                             │
│  ├─ Build GameState snapshot                                        │
│  ├─ ability.can_use(unit, game_state)?                              │
│  │   ├─ Check cooldown, AP, conditions                              │
│  │   └─ Check valid targets exist                                   │
│  ├─ _is_targeting_ability = true                                    │
│  ├─ _selected_ability = ability                                     │
│  ├─ _ability_valid_targets = ability.get_valid_targets()            │
│  │   └─ Delegates to TargetingPattern.get_valid_targets()           │
│  └─ MovementOverlayManager.show_ability_targets() ◄─── Yellow!      │
└─────────────────────────────────────────────────────────────────────┘
                             │
                             ▼
┌─────────────────────────────────────────────────────────────────────┐
│ PLAYER INPUT: Move Cursor Over Valid Target                         │
└─────────────────────────────────────────────────────────────────────┘
                             │
                             ▼
┌─────────────────────────────────────────────────────────────────────┐
│ Cursor.moved ──signal──> GameBoard._on_Cursor_moved(cell)           │
│  └─ _update_ability_aoe_preview(cell)                               │
│      ├─ _ability_aoe_preview = ability.get_affected_cells()         │
│      │   └─ Delegates to TargetingPattern.get_affected_cells()      │
│      └─ MovementOverlayManager.show_aoe_preview() ◄─── Red AoE!     │
└─────────────────────────────────────────────────────────────────────┘
                             │
                             ▼
┌─────────────────────────────────────────────────────────────────────┐
│ PLAYER INPUT: Click Target Cell                                     │
└─────────────────────────────────────────────────────────────────────┘
                             │
                             ▼
┌─────────────────────────────────────────────────────────────────────┐
│ Cursor.accept_pressed ──signal──> GameBoard                         │
└─────────────────────────────────────────────────────────────────────┘
                             │
                             ▼
┌─────────────────────────────────────────────────────────────────────┐
│ GameBoard._on_Cursor_accept_pressed(cell)                           │
│  ├─ Validate: _is_targeting_ability == true?                        │
│  ├─ Validate: cell in _ability_valid_targets?                       │
│  └─ _execute_ability(caster, ability, cell)  ◄────────────┐         │
└─────────────────────────────────────────────────────────┼─┘         │
                                                          │           │
              ┌───────────────────────────────────────────┘           │
              ▼                                                       │
┌─────────────────────────────────────────────────────────────────────┐
│ Ability.execute(caster, target_cell, game_board)                    │
│  ├─ Check if needs_movement (via targeting_pattern)                 │
│  │   └─ targeting_pattern.requires_movement_to(target, caster.cell) │
│  ├─ IF MOVEMENT NEEDED:                                             │
│  │   ├─ Validate target_cell in walkable_cells                      │
│  │   ├─ await game_board._execute_move(caster, target_cell)         │
│  │   │   └─ Updates caster.cell to new position                     │
│  │   └─ Rebuild GameState after movement                            │
│  ├─ Spend AP (caster.spend_action_points())                         │
│  ├─ Set cooldown (ability.current_cooldown = cooldown_turns)        │
│  ├─ Play attack animation (unless self-buff)                        │
│  │   └─ await caster.play_attack(target_cell)                       │
│  ├─ Get affected_cells from targeting_pattern                       │
│  └─ FOR EACH cell in affected_cells:                                │
│      ├─ Get target_unit at cell (if any)                            │
│      └─ FOR EACH effect in ability.effects:                         │
│          └─ effect.execute(caster, target_unit, game_state, gb) ────┤
└─────────────────────────────────────────────────────────────────────┘
                             │
              ┌──────────────┴─────────────────┐
              ▼                                ▼
┌────────────────────────────┐   ┌────────────────────────────┐
│ DamageEffect.execute()     │   │ ApplyStatusEffect.execute()│
│  ├─ Calculate damage       │   │  ├─ Duplicate effect       │
│  ├─ Check crit             │   │  ├─ Override duration?     │
│  ├─ target.take_damage()   │   │  └─ target.add_status()    │
│  └─ EventBus.unit_damaged  │   │      └─ EventBus.status    │
└────────────────────────────┘   └────────────────────────────┘
                             │
                             ▼
┌─────────────────────────────────────────────────────────────────────┐
│ BACK TO GameBoard._execute_ability()                                │
│  ├─ AbilityBar.refresh_buttons() (update UI)                        │
│  ├─ Wait 0.5s for visuals                                           │
│  └─ Check if AP == 0 or no valid actions remaining                  │
│      ├─ IF YES: _deselect_unit() → advance_turn()                   │
│      └─ IF NO: Show movement overlay (if not moved yet)             │
└─────────────────────────────────────────────────────────────────────┘
```

### 2.2 Enemy Turn Flow (AI Decision → Intent Execution)

```
┌─────────────────────────────────────────────────────────────────────┐
│ ENEMY TURN START                                                    │
└─────────────────────────────────────────────────────────────────────┘
                             │
                             ▼
┌─────────────────────────────────────────────────────────────────────┐
│ TurnManager.advance_turn()                                          │
│  ├─ Process status effects (turn_start)                             │
│  ├─ Check can_act() (stun check)                                    │
│  └─ Emit turn_started signal                                        │
└─────────────────────────────────────────────────────────────────────┘
                             │
                             ▼
┌─────────────────────────────────────────────────────────────────────┐
│ GameBoard._on_turn_started(enemy_unit)                              │
│  ├─ Wait 0.5s (visual clarity)                                      │
│  └─ _execute_ai_turn(enemy_unit) ────────────────────┐              │
└──────────────────────────────────────────────────────┼──────────────┘
                                                       │
              ┌────────────────────────────────────────┘
              ▼
┌─────────────────────────────────────────────────────────────────────┐
│ PHASE 1: EXECUTE STORED INTENT (from last turn)                     │
│                                                                      │
│ IF IntentManager.has_intent(enemy):                                 │
│  ├─ Build GameState                                                 │
│  ├─ await IntentManager.execute_intent(enemy, game_state)           │
│  │   └─ Intent.execute(game_state)                                  │
│  │       ├─ await caster.play_attack(target_cell)                   │
│  │       ├─ Get affected_units from game_state                      │
│  │       ├─ unit.take_damage(damage) for each target                │
│  │       └─ Mark has_been_executed = true                           │
│  └─ Wait 0.3s (delay after attack)                                  │
└─────────────────────────────────────────────────────────────────────┘
                             │
                             ▼
┌─────────────────────────────────────────────────────────────────────┐
│ PHASE 2: MOVEMENT PHASE                                             │
│                                                                      │
│ GameBoard._execute_ai_turn() continued...                           │
│  ├─ Rebuild GameState (units may have died)                         │
│  ├─ walkable_cells = get_walkable_cells(enemy)                      │
│  └─ action = AIController.decide_action(enemy, state, walkable) ────┤
└─────────────────────────────────────────────────────────────────────┘
                             │
              ┌──────────────┴────────────────────┐
              ▼                                   ▼
┌───────────────────────────────┐   ┌────────────────────────────────┐
│ AIController.decide_action()  │   │ (modular AIBehavior system     │
│  ├─ FIRST: Try position for  │   │  or legacy enum-based)         │
│  │   high-priority ability   │   │                                │
│  │   └─ _try_position_for()  │   │ Returns action dictionary:     │
│  ├─ SECOND: Fall back to     │   │  {                             │
│  │   normal behavior         │   │   type: MOVE/WAIT/ATTACK,      │
│  │   └─ decide_aggressive()  │   │   target_cell: Vector2,        │
│  │       ├─ Check if can     │   │   target_unit: Unit            │
│  │       │   attack NOW      │   │  }                             │
│  │       ├─ Find attack pos  │   │                                │
│  │       └─ Move toward opt  │   │                                │
│  │           range           │   │                                │
│  └─ Returns action dict      │   │                                │
└───────────────────────────────┘   └────────────────────────────────┘
                             │
                             ▼
┌─────────────────────────────────────────────────────────────────────┐
│ Execute movement action based on type:                              │
│                                                                      │
│ IF action.type == MOVE:                                             │
│  └─ await _execute_move(enemy, target_cell, walkable_cells)         │
│      ├─ Calculate path via PathFinder                               │
│      ├─ Update spatial index (_units dict)                          │
│      ├─ enemy.walk_along(path)                                      │
│      ├─ await enemy.walk_finished                                   │
│      └─ EventBus.unit_moved                                         │
│                                                                      │
│ IF action.type == WAIT:                                             │
│  └─ Do nothing, wait 0.3s                                           │
└─────────────────────────────────────────────────────────────────────┘
                             │
                             ▼
┌─────────────────────────────────────────────────────────────────────┐
│ PHASE 3: CREATE NEW INTENT (for next turn)                          │
│                                                                      │
│ IF enemy.can_act() (not stunned):                                   │
│  ├─ Rebuild GameState (after movement)                              │
│  ├─ new_intent = AIController.decide_intent(enemy, state, gb, cs) ──┤
│  │   └─ Check abilities first (high priority)                       │
│  │       ├─ _try_create_ability_intent()                            │
│  │       │   └─ Evaluate all abilities, pick best                   │
│  │       └─ Returns AbilityIntent                                   │
│  │   └─ Fall back to basic attack intents                           │
│  │       ├─ MELEE: Adjacent tiles                                   │
│  │       ├─ RANGED_DIRECT: Straight to nearest player               │
│  │       └─ RANGED_PROJECTILE: With blocking calc                   │
│  └─ IntentManager.register_intent(enemy, new_intent)                │
│      ├─ Cancel existing intent if any                               │
│      ├─ Store in active_intents[enemy]                              │
│      ├─ intent.visualize() ◄─── Red/Yellow danger tiles!            │
│      └─ EventBus.intent_created                                     │
│                                                                      │
│ ELSE (enemy stunned):                                               │
│  └─ IntentManager.cancel_intent(enemy)                              │
└─────────────────────────────────────────────────────────────────────┘
                             │
                             ▼
┌─────────────────────────────────────────────────────────────────────┐
│ TurnManager.advance_turn() → Next unit                              │
└─────────────────────────────────────────────────────────────────────┘
```

### 2.3 Damage Flow (Source to Unit Taking Damage)

```
┌─────────────────────────────────────────────────────────────────────┐
│ DAMAGE SOURCE                                                       │
├─────────────────────────────────────────────────────────────────────┤
│ • Intent.execute() (enemy attacks)                                  │
│ • DamageEffect.execute() (abilities)                                │
│ • CollisionSystem.resolve_collision() (push damage)                 │
│ • StatusEffect.on_turn_start() (poison, burn)                       │
└─────────────────────────────────────────────────────────────────────┘
                             │
                             ▼
┌─────────────────────────────────────────────────────────────────────┐
│ DamageEffect.execute(caster, target, game_state, game_board)        │
│  ├─ Calculate final_damage = amount                                 │
│  ├─ Apply stat scaling (if scales_with_stat == "attack")            │
│  │   └─ final_damage += caster.attack                               │
│  ├─ Apply critical hit (if can_crit)                                │
│  │   ├─ Roll vs caster.crit_chance                                  │
│  │   └─ If crit: final_damage *= 1.5                                │
│  ├─ target.take_damage(final_damage, caster, is_crit)               │
│  └─ EventBus.unit_damaged.emit(target, damage, caster, type)        │
└─────────────────────────────────────────────────────────────────────┘
                             │
                             ▼
┌─────────────────────────────────────────────────────────────────────┐
│ Unit.take_damage(amount, attacker, is_critical)                     │
│  ├─ current_health = max(0, current_health - amount)                │
│  ├─ _spawn_damage_number(amount, is_crit, false)                    │
│  │   └─ Creates floating damage number in CanvasLayer              │
│  ├─ _shake_sprite() (visual feedback)                               │
│  ├─ _flash_white() (visual feedback)                                │
│  ├─ EventBus.unit_damaged.emit(self, amount, attacker, "physical")  │
│  └─ IF current_health == 0:                                         │
│      └─ die(attacker) ───────────────────────────────────────┐      │
└──────────────────────────────────────────────────────────────┼──────┘
                                                               │
              ┌────────────────────────────────────────────────┘
              ▼
┌─────────────────────────────────────────────────────────────────────┐
│ Unit.die(killer)                                                    │
│  ├─ EventBus.unit_died.emit(self, killer) ───────────────────┐      │
│  └─ (Future: death animation, removal)                       │      │
└──────────────────────────────────────────────────────────────┼──────┘
                                                               │
              ┌────────────────────────────────────────────────┘
              ▼
┌─────────────────────────────────────────────────────────────────────┐
│ EventBus.unit_died listeners:                                       │
│  ├─ GameBoard._on_unit_died(unit, killer)                           │
│  │   ├─ TurnManager.remove_unit(unit)                               │
│  │   │   └─ Remove from initiative_queue                            │
│  │   ├─ _apply_death_visual(unit)                                   │
│  │   │   └─ Gray out sprite, make semi-transparent                  │
│  │   └─ _units.erase(unit.cell)                                     │
│  │       └─ Remove from spatial index                               │
│  └─ IntentManager._on_unit_died(unit, killer)                       │
│      ├─ IF has_intent(unit): cancel_intent(unit)                    │
│      └─ update_all_intents() (targets may have died)                │
└─────────────────────────────────────────────────────────────────────┘
```

### 2.4 Movement Flow (Request to Unit Moving)

```
┌─────────────────────────────────────────────────────────────────────┐
│ MOVEMENT SOURCE                                                     │
├─────────────────────────────────────────────────────────────────────┤
│ • Player click (_execute_move)                                      │
│ • Enemy AI decision (_execute_move)                                 │
│ • Ability with movement (Ability.execute)                           │
│ • Push effect (move_unit_to_cell with type="push")                  │
│ • Teleport (move_unit_to_cell with type="teleport")                 │
└─────────────────────────────────────────────────────────────────────┘
                             │
              ┌──────────────┴─────────────────┐
              ▼                                ▼
┌────────────────────────────┐   ┌────────────────────────────────┐
│ _execute_move()            │   │ move_unit_to_cell()            │
│ (For normal movement)      │   │ (Universal movement handler)   │
│                            │   │                                │
│ ├─ Check occupied          │   │ ├─ Collision detection         │
│ ├─ Check walkable          │   │ ├─ Collision resolution        │
│ ├─ Calculate path          │   │ ├─ Update spatial index        │
│ ├─ EventBus.movement_start │   │ ├─ Update unit.cell            │
│ ├─ Update _units dict      │   │ ├─ Emit movement events        │
│ ├─ unit.walk_along(path)   │   │ │   └─ push/pull/teleport      │
│ ├─ EventBus.unit_moved     │   │ ├─ _animate_movement()         │
│ └─ EventBus.tile events    │   │ │   └─ Different per type      │
│                            │   │ └─ Return success/blocked      │
└────────────────────────────┘   └────────────────────────────────┘
                             │
                             ▼
┌─────────────────────────────────────────────────────────────────────┐
│ Unit.walk_along(path: PackedVector2Array)                           │
│  ├─ face_towards(path[1]) (turn sprite to face direction)           │
│  ├─ curve.add_point() for each cell in path                         │
│  ├─ cell = path[-1] (update destination)                            │
│  ├─ _is_walking = true                                              │
│  └─ play_walk() (start walk animation)                              │
└─────────────────────────────────────────────────────────────────────┘
                             │
                             ▼
┌─────────────────────────────────────────────────────────────────────┐
│ Unit._process(delta) (while _is_walking)                            │
│  ├─ _path_follow.progress += move_speed * delta                     │
│  └─ IF progress_ratio >= 1.0:                                       │
│      ├─ _is_walking = false                                         │
│      ├─ Snap to final position                                      │
│      ├─ play_idle()                                                 │
│      └─ emit_signal("walk_finished") ─────────────────────┐         │
└───────────────────────────────────────────────────────────┼─────────┘
                                                            │
              ┌─────────────────────────────────────────────┘
              ▼
┌─────────────────────────────────────────────────────────────────────┐
│ EventBus.unit_moved listeners:                                      │
│  ├─ IntentManager._on_unit_moved(unit, from, to, type)              │
│  │   ├─ Check for opportunity attacks (if type == VOLUNTARY)        │
│  │   │   └─ _check_opportunity_attacks() ───────────────┐           │
│  │   ├─ Update projectile paths (RangedProjectileIntent)│           │
│  │   ├─ Update melee ability intents (AbilityIntent)    │           │
│  │   └─ update_all_intents()                            │           │
│  └─ (Other listeners...)                                 │           │
└──────────────────────────────────────────────────────────┼───────────┘
                                                           │
              ┌────────────────────────────────────────────┘
              ▼
┌─────────────────────────────────────────────────────────────────────┐
│ OPPORTUNITY ATTACK FLOW (if VOLUNTARY movement)                     │
│                                                                      │
│ IntentManager._check_opportunity_attacks(unit, from, to)            │
│  ├─ Only for PLAYER units                                           │
│  ├─ Find all melee intents targeting from_cell                      │
│  │   ├─ MeleeIntent: target_cell == from_cell?                      │
│  │   └─ AbilityIntent: from_cell in affected_cells?                 │
│  ├─ FOR EACH triggered_intent:                                      │
│  │   ├─ await intent.execute(game_state)                            │
│  │   ├─ Mark units_that_opportunity_attacked.append(caster)         │
│  │   ├─ Hide intent immediately                                     │
│  │   └─ Remove from active_intents                                  │
│  └─ Check if player died → advance turn                             │
└─────────────────────────────────────────────────────────────────────┘
```

### 2.5 Intent Flow (Creation to Visualization to Execution)

```
┌─────────────────────────────────────────────────────────────────────┐
│ INTENT CREATION (End of Enemy Movement Phase)                       │
└─────────────────────────────────────────────────────────────────────┘
                             │
                             ▼
┌─────────────────────────────────────────────────────────────────────┐
│ GameBoard._execute_ai_turn() - Phase 3                              │
│  ├─ Build GameState (after enemy moved)                             │
│  └─ new_intent = AIController.decide_intent(enemy, state, gb, cs)   │
└─────────────────────────────────────────────────────────────────────┘
                             │
                             ▼
┌─────────────────────────────────────────────────────────────────────┐
│ AIController.decide_intent(enemy, game_state, gb, cs)               │
│  ├─ FIRST: Check if enemy has ability ready next turn               │
│  │   └─ _try_create_ability_intent()                                │
│  │       ├─ Evaluate all abilities (priority + score)               │
│  │       ├─ Check cooldown_next_turn (will it be ready?)            │
│  │       ├─ Get valid targets from targeting_pattern                │
│  │       ├─ Score each target (_score_ability_target)               │
│  │       └─ Return AbilityIntent(enemy, ability, index, target, gb) │
│  │                                                                   │
│  ├─ SECOND: Fall back to basic attack intents                       │
│  │   ├─ MELEE: _decide_melee_intent()                               │
│  │   │   └─ Check adjacent cells for players → MeleeIntent          │
│  │   ├─ RANGED_DIRECT: _decide_ranged_direct_intent()               │
│  │   │   └─ Find nearest player → RangedDirectIntent                │
│  │   └─ RANGED_PROJECTILE: _decide_ranged_projectile_intent()       │
│  │       └─ Find nearest + calc path → RangedProjectileIntent       │
│  └─ Return intent or null                                           │
└─────────────────────────────────────────────────────────────────────┘
                             │
                             ▼
┌─────────────────────────────────────────────────────────────────────┐
│ IntentManager.register_intent(enemy, new_intent)                    │
│  ├─ Cancel existing intent if any                                   │
│  ├─ active_intents[enemy] = new_intent                              │
│  ├─ new_intent.visualize() ───────────────────────────┐             │
│  └─ EventBus.intent_created.emit(enemy, new_intent)   │             │
└────────────────────────────────────────────────────────┼─────────────┘
                                                         │
              ┌──────────────────────────────────────────┘
              ▼
┌─────────────────────────────────────────────────────────────────────┐
│ INTENT VISUALIZATION (type-specific)                                │
├─────────────────────────────────────────────────────────────────────┤
│ MeleeIntent.visualize():                                            │
│  └─ Red danger tile on target_cell                                  │
│                                                                      │
│ RangedDirectIntent.visualize():                                     │
│  └─ Yellow danger tile on target_cell                               │
│                                                                      │
│ RangedProjectileIntent.visualize():                                 │
│  ├─ Yellow danger tiles along projectile_path                       │
│  └─ Shows first blocker unit (or target if clear)                   │
│                                                                      │
│ AbilityIntent.visualize():                                          │
│  ├─ IF self-buff: Icon above unit                                   │
│  ├─ ELSE: Danger tiles on ALL affected_cells                        │
│  └─ Color: RED (melee), YELLOW (ranged), GREEN (buff), PURPLE (...) │
└─────────────────────────────────────────────────────────────────────┘
                             │
                             ▼
┌─────────────────────────────────────────────────────────────────────┐
│ INTENT STORED UNTIL ENEMY'S NEXT TURN                               │
│ (Player can see what enemy will do and react)                       │
└─────────────────────────────────────────────────────────────────────┘
                             │
                             ▼
┌─────────────────────────────────────────────────────────────────────┐
│ INTENT UPDATE EVENTS (optional, maintains accuracy)                 │
├─────────────────────────────────────────────────────────────────────┤
│ EventBus.unit_moved:                                                │
│  └─ IntentManager._on_unit_moved()                                  │
│      ├─ RangedProjectileIntent.on_unit_moved() (recalc path)        │
│      ├─ AbilityIntent.on_unit_moved() (if melee, move with caster)  │
│      └─ Re-visualize if path changed                                │
│                                                                      │
│ EventBus.unit_died:                                                 │
│  └─ IntentManager._on_unit_died()                                   │
│      ├─ Cancel intent if dead unit had one                          │
│      └─ Update all intents (targets may be dead)                    │
└─────────────────────────────────────────────────────────────────────┘
                             │
                             ▼
┌─────────────────────────────────────────────────────────────────────┐
│ INTENT EXECUTION (Start of Enemy's Turn)                            │
└─────────────────────────────────────────────────────────────────────┘
                             │
                             ▼
┌─────────────────────────────────────────────────────────────────────┐
│ GameBoard._execute_ai_turn() - Phase 1                              │
│  └─ await IntentManager.execute_intent(enemy, game_state)           │
└─────────────────────────────────────────────────────────────────────┘
                             │
                             ▼
┌─────────────────────────────────────────────────────────────────────┐
│ Intent.execute(game_state)                                          │
│  ├─ Check is_valid() (caster alive, targets valid)                  │
│  ├─ Check has_been_executed (opportunity attack flag)               │
│  ├─ await caster.play_attack(target_cell)                           │
│  ├─ Get affected_units from game_state                              │
│  ├─ FOR EACH unit: unit.take_damage(damage, caster)                 │
│  ├─ Mark has_been_executed = true                                   │
│  └─ EventBus.intent_executed.emit(caster, self, hit_units)          │
└─────────────────────────────────────────────────────────────────────┘
                             │
                             ▼
┌─────────────────────────────────────────────────────────────────────┐
│ IntentManager.cancel_intent(enemy)                                  │
│  ├─ intent.hide() (remove visual indicators)                        │
│  ├─ active_intents.erase(enemy)                                     │
│  └─ EventBus.intent_cancelled                                       │
└─────────────────────────────────────────────────────────────────────┘
                             │
                             ▼
┌─────────────────────────────────────────────────────────────────────┐
│ Enemy moves, then creates NEW intent for next turn (loop continues) │
└─────────────────────────────────────────────────────────────────────┘
```

---

## Section 3: Dependency Graph

### 3.1 Component Dependency Map

```
┌─────────────────────────────────────────────────────────────────────┐
│                            EventBus                                 │
│                         (Autoload - Global)                         │
└─────────────────────────────────────────────────────────────────────┘
                             ▲ ▲ ▲ ▲ ▲ ▲ ▲
                             │ │ │ │ │ │ │
        ┌────────────────────┴─┴─┴─┴─┴─┴─┴─────────────────┐
        │                                                   │
        │                                                   │
┌───────▼──────────────────────────────┐        ┌──────────▼──────────┐
│           GameBoard                  │        │    TurnManager      │
│  (Owns all managers, orchestrates)   │◄───────┤  (Turn progression) │
└──────────────┬───────────────────────┘        └─────────────────────┘
               │                                           ▲
               │ owns/creates                              │
               │                                           │
    ┌──────────┼────────────┬──────────────┬──────────────┼───┐
    │          │            │              │              │   │
    ▼          ▼            ▼              ▼              ▼   ▼
┌────────┐ ┌────────┐ ┌──────────┐ ┌────────────┐ ┌─────────┐
│  AI    │ │Intent  │ │ Combat   │ │  Movement  │ │Collision│
│Control │ │Manager │ │ System   │ │  Overlay   │ │ System  │
│  ler   │ │        │ │          │ │  Manager   │ │         │
└────┬───┘ └───┬────┘ └─────┬────┘ └────────────┘ └─────────┘
     │         │            │
     │ creates │ manages    │ uses
     │         │            │
     ▼         ▼            │
┌─────────────────┐         │
│     Intent      │         │
│  (MeleeIntent,  │         │
│ RangedIntent,   │         │
│ AbilityIntent)  │         │
└─────────────────┘         │
                            │
                            │
        ┌───────────────────┴───────────────────┐
        │                                       │
        ▼                                       ▼
┌───────────────┐                      ┌────────────────┐
│     Unit      │                      │   Ability      │
│ (PlayerUnit,  │◄─────────────────────┤   (Resource)   │
│  EnemyUnit)   │  uses                └────────┬───────┘
└───────┬───────┘                               │
        │                                       │ composed of
        │ has                                   │
        ▼                                       ▼
┌─────────────────┐              ┌──────────────────────────┐
│  StatusEffect   │              │   TargetingPattern       │
│   (Resource)    │              │     (Resource)           │
└─────────────────┘              └──────────────────────────┘
                                               │
                                               │ composed of
                                               ▼
                                 ┌──────────────────────────┐
                                 │   AbilityEffect          │
                                 │  (DamageEffect,          │
                                 │   HealEffect,            │
                                 │   ApplyStatusEffect,     │
                                 │   PushEffect, etc.)      │
                                 └──────────────────────────┘
```

### 3.2 Who Depends on What

**GameBoard depends on:**
- TurnManager (created and owned)
- AIController (created and owned)
- IntentManager (created and owned)
- CombatSystem (created and owned)
- MovementOverlayManager (created and owned)
- CollisionSystem (created and owned)
- Grid (resource reference)
- UnitOverlay, UnitPath, Cursor (scene children)
- EventBus (signals)
- Unit (via `_units` dictionary)

**TurnManager depends on:**
- Unit (manages queue of units)
- EventBus (emits signals)
- NO dependency on GameBoard (good!)

**AIController depends on:**
- Unit (analyzes for decisions)
- GameState (reads world state)
- CombatSystem (for attack range queries)
- Intent classes (creates intents)
- Ability (evaluates abilities)
- NO direct dependency on GameBoard (mostly clean, gets game_board passed in)

**IntentManager depends on:**
- Intent (stores and executes)
- Unit (tracks per-unit intents)
- GameState (for intent validation)
- GameBoard (TIGHTLY COUPLED - gets parent reference for GameState building)
- EventBus (listens to movement, death, turn events)

**Unit depends on:**
- Grid (coordinate conversion)
- StatusEffect (stores array)
- EventBus (emits damage/heal/death)
- DamageNumberScene (UI feedback)
- NO dependency on GameBoard (good!)

**Ability depends on:**
- TargetingPattern (delegates targeting logic)
- AbilityEffect (executes effects)
- AbilityCondition (validates usage)
- AbilityModifier (CURRENTLY UNUSED!)
- Unit (caster/target)
- GameState (validation)
- GameBoard (passed in for movement/effects - COUPLING)

**AbilityEffect depends on:**
- Unit (caster/target)
- GameState (world queries)
- EventBus (emits events)
- GameBoard (SOME effects need it - PushEffect, MoveEffect)

**Intent depends on:**
- Unit (caster)
- GameState (target validation)
- GameBoard (visualization - adds sprites as children)

### 3.3 Circular Dependencies

**CRITICAL ISSUE #1: GameBoard ↔ Ability ↔ AbilityEffect**

```
GameBoard
    │
    ├─ Creates AbilityBar
    ├─ Calls Ability.execute(caster, target, game_board)  ──┐
    │                                                        │
    └─ Provides _execute_move() for abilities to use        │
                                                             ▼
                                                        Ability
                                                             │
                                                             ├─ Calls game_board._execute_move()
                                                             │   (for movement-based abilities)
                                                             ├─ Calls effect.execute(..., game_board)
                                                             │
                                                             ▼
                                                    AbilityEffect
                                                             │
                                                             └─ NEEDS game_board for:
                                                                 - PushEffect (move_unit_to_cell)
                                                                 - MoveEffect (teleport)
                                                                 - Future effects (pull, etc.)
```

**Problem:** Ability system CANNOT function independently - requires GameBoard reference.

**CRITICAL ISSUE #2: IntentManager → GameBoard**

```
IntentManager
    │
    ├─ get_parent() to get GameBoard reference
    ├─ Calls game_board.get_all_units()
    ├─ Accesses game_board.grid
    └─ Accesses game_board.turn_manager.round_number
```

**Problem:** IntentManager assumes it's a child of GameBoard, tightly coupled.

### 3.4 Tight Coupling Issues

**1. AbilityEffect → GameBoard**
- **Issue:** Effects need `move_unit_to_cell()`, `get_all_units()`, `grid`
- **Why it matters:** Cannot test effects in isolation, cannot use effects outside GameBoard context
- **Current workaround:** Pass `game_board` parameter to `execute()`, hope it exists

**2. Intent → GameBoard**
- **Issue:** Intent.visualize() adds Sprite2D children to game_board directly
- **Why it matters:** Intents cannot be visualized without GameBoard scene tree
- **Current workaround:** Pass game_board in Intent constructor

**3. Ability → GameBoard**
- **Issue:** Ability.execute() calls `game_board._execute_move()`
- **Why it matters:** Abilities cannot be executed outside GameBoard
- **Current workaround:** Pass game_board parameter

**4. IntentManager → GameBoard**
- **Issue:** Uses `get_parent()` to access GameBoard
- **Why it matters:** VERY brittle - breaks if IntentManager moved in scene tree
- **Current workaround:** None, assumes scene structure

---

## Section 4: Event System

### 4.1 All EventBus Signals (40+ signals)

#### Combat Events (7 signals)
| Signal | Parameters | Who Emits | Who Listens |
|--------|-----------|-----------|-------------|
| `unit_damaged` | unit, damage, attacker, type | Unit.take_damage(), DamageEffect.execute() | ❌ None currently |
| `unit_healed` | unit, amount, source | Unit.heal(), HealEffect.execute() | ❌ None currently |
| `unit_died` | unit, killer | Unit.die() | GameBoard, IntentManager |
| `attack_started` | attacker, defender | ❌ Not emitted yet | ❌ None |
| `attack_hit` | attacker, defender, damage, is_crit | ❌ Not emitted yet | ❌ None |
| `attack_missed` | attacker, defender | ❌ Not emitted yet | ❌ None |
| `critical_hit` | attacker, defender, damage | ❌ Not emitted yet | ❌ None |

#### Movement Events (5 signals)
| Signal | Parameters | Who Emits | Who Listens |
|--------|-----------|-----------|-------------|
| `movement_started` | unit, path | GameBoard._execute_move() | ❌ None currently |
| `unit_moved` | unit, from, to, movement_type | GameBoard (move_unit_to_cell, _execute_move) | IntentManager |
| `unit_pushed` | pusher, pushed, to, strength | GameBoard.move_unit_to_cell() | ❌ None currently |
| `unit_pulled` | puller, pulled, to | GameBoard.move_unit_to_cell() | ❌ None currently |
| `unit_teleported` | unit, from, to | GameBoard.move_unit_to_cell() | ❌ None currently |

#### Tile Events (3 signals)
| Signal | Parameters | Who Emits | Who Listens |
|--------|-----------|-----------|-------------|
| `tile_entered` | unit, tile_pos | GameBoard.move_unit_to_cell(), _execute_move() | ❌ None currently |
| `tile_exited` | unit, tile_pos | GameBoard.move_unit_to_cell(), _execute_move() | ❌ None currently |
| `tile_effect_applied` | unit, effect_name, tile_pos | ❌ Not emitted yet | ❌ None |

#### Status Effect Events (3 signals)
| Signal | Parameters | Who Emits | Who Listens |
|--------|-----------|-----------|-------------|
| `status_effect_applied` | unit, effect_name, duration | StatusEffect.on_applied(), ApplyStatusEffect | IntentManager |
| `status_effect_expired` | unit, effect_name | StatusEffect.on_turn_end() | ❌ None currently |
| `status_effect_triggered` | unit, effect_name, value | StatusEffect.on_turn_start() | ❌ None currently |

#### Ability Events (5 signals)
| Signal | Parameters | Who Emits | Who Listens |
|--------|-----------|-----------|-------------|
| `ability_used` | user, ability, hit_units | Ability.execute() | ❌ None currently |
| `ability_failed` | user, ability, reason | Ability.execute() | ❌ None currently |
| `ability_learned` | unit, ability | ❌ Not emitted yet | ❌ None |
| `ability_forgotten` | unit, ability | ❌ Not emitted yet | ❌ None |
| `ability_modified` | unit, ability, modifier | ❌ Not emitted yet | ❌ None |

#### Intent Events (4 signals)
| Signal | Parameters | Who Emits | Who Listens |
|--------|-----------|-----------|-------------|
| `intent_created` | caster, intent | IntentManager.register_intent() | ❌ None currently |
| `intent_executed` | caster, intent, hit_units | Intent.execute() | ❌ None currently |
| `intent_cancelled` | caster, intent | IntentManager.cancel_intent() | ❌ None currently |
| `intents_need_update` | (none) | IntentManager.update_all_intents() | ❌ None currently |

#### Turn Events (3 signals)
| Signal | Parameters | Who Emits | Who Listens |
|--------|-----------|-----------|-------------|
| `turn_started` | unit | TurnManager.advance_turn() | GameBoard, IntentManager |
| `turn_ended` | unit | TurnManager.advance_turn() | ❌ None currently |
| `round_completed` | round_num | TurnManager.advance_turn() | IntentManager |

#### UI Events (3 signals)
| Signal | Parameters | Who Emits | Who Listens |
|--------|-----------|-----------|-------------|
| `unit_selected` | unit | GameBoard._select_unit() | ❌ None currently |
| `unit_deselected` | unit | GameBoard._deselect_unit() | ❌ None currently |
| `action_selected` | action_name | ❌ Not emitted yet | ❌ None |

#### Action Point Events (2 signals)
| Signal | Parameters | Who Emits | Who Listens |
|--------|-----------|-----------|-------------|
| `action_points_changed` | unit, current_ap, max_ap | ❌ Not emitted yet (TODO: PlayerUnit) | ❌ None |
| `initiative_order_changed` | queue | TurnManager (initialize, recalculate, remove, insert) | TurnOrderUI |

#### Game State Events (4 signals)
| Signal | Parameters | Who Emits | Who Listens |
|--------|-----------|-----------|-------------|
| `game_started` | (none) | ❌ Not emitted yet | ❌ None |
| `game_ended` | victory (bool) | ❌ Not emitted yet | ❌ None |
| `player_victory` | (none) | ❌ Not emitted yet | ❌ None |
| `player_defeat` | (none) | ❌ Not emitted yet | ❌ None |

### 4.2 Current Usage vs Potential Usage

**Heavily Used (Good!):**
- `unit_died` - GameBoard + IntentManager listen
- `unit_moved` - IntentManager listens (opportunity attacks, path updates)
- `turn_started` - GameBoard + IntentManager listen
- `initiative_order_changed` - TurnOrderUI listens

**Emitted But Not Listened To (Wasted Potential):**
- `unit_damaged` - Perfect hook for relics/effects!
- `unit_healed` - Perfect hook for heal modifiers!
- `movement_started` - Could trigger tile effects!
- `unit_pushed/pulled/teleported` - Could trigger special effects!
- `tile_entered/exited` - Could trigger tile hazards/buffs!
- `status_effect_triggered/expired` - Could chain effects!
- `ability_used` - Could trigger combos, relics!
- `intent_created/executed` - Could show UI notifications!

**Not Emitted Yet (Missing Hooks):**
- `attack_started/hit/missed/critical_hit` - Essential for combat modifiers!
- `action_points_changed` - Essential for AP-based relics!
- `ability_modified` - Essential for dynamic ability changes!
- `tile_effect_applied` - Essential for tile effects system!

### 4.3 Missing Event Categories

**What's NOT in EventBus that SHOULD be:**

1. **Pre-Action Events (For Modification)**
   - `before_damage_calculated` - Allow damage modifiers
   - `before_movement` - Allow movement prevention/alteration
   - `before_ability_execute` - Allow ability cancellation/modification
   - `before_turn_end` - Allow turn extension effects

2. **Resource Events**
   - `mana_changed`, `energy_changed`, etc. (if adding new resources)

3. **Equipment Events**
   - `item_equipped`, `item_used`, `relic_activated`

4. **Positioning Events**
   - `unit_flanked`, `unit_surrounded`, `line_formed`

5. **Combo/Chain Events**
   - `combo_started`, `combo_continued`, `chain_broken`

---

## Section 5: Extension Points Analysis

### 5.1 Where COULD We Add Hooks for Modifiers?

#### 5.1.1 Ability System Hooks

**Current State:**
- `Ability.modifiers: Array[AbilityModifier]` exists but is NEVER USED
- No hook points for applying modifiers

**Potential Hook Points:**

```gdscript
# Ability.gd - CURRENT (no hooks)
func get_valid_targets(actor: Unit, game_state: GameState) -> Array[Vector2]:
    return targeting_pattern.get_valid_targets(actor.cell, actor, game_state, range)

# Ability.gd - WITH HOOKS
func get_valid_targets(actor: Unit, game_state: GameState) -> Array[Vector2]:
    var base_range = range

    # HOOK: Modify range before calculating targets
    for modifier in modifiers:
        base_range = modifier.modify_range(base_range, actor, game_state)

    # HOOK: Modify targeting pattern
    var pattern = targeting_pattern
    for modifier in modifiers:
        pattern = modifier.modify_targeting_pattern(pattern, actor, game_state)

    return pattern.get_valid_targets(actor.cell, actor, game_state, base_range)
```

**Where to add hooks:**
1. `Ability.can_use()` - Before checking conditions
2. `Ability.get_valid_targets()` - Before/after getting targets
3. `Ability.get_affected_cells()` - Before/after getting AoE
4. `Ability.execute()` - Before/after each effect, before/after movement
5. `Ability.action_point_cost` getter - Dynamic cost based on modifiers

#### 5.1.2 Damage Calculation Hooks

**Current State:**
- `DamageEffect.execute()` calculates damage directly
- No intermediate steps for modification

**Potential Hook Points:**

```gdscript
# DamageEffect.gd - CURRENT (no hooks)
func execute(caster: Unit, target: Unit, game_state: GameState, game_board = null):
    var final_damage = amount
    if scales_with_stat == "attack":
        final_damage += caster.attack
    # ... crit logic ...
    target.take_damage(final_damage)

# DamageEffect.gd - WITH HOOKS
func execute(caster: Unit, target: Unit, game_state: GameState, game_board = null):
    var damage_event = DamageEvent.new(caster, target, amount, damage_type)

    # HOOK 1: Pre-calculation (modify base damage)
    EventBus.before_damage_calculated.emit(damage_event)

    # Calculate with stat scaling
    if scales_with_stat == "attack":
        damage_event.amount += caster.get_effective_attack()

    # HOOK 2: Post-calculation, pre-application (final damage mods)
    EventBus.before_damage_applied.emit(damage_event)

    # Apply damage
    target.take_damage(damage_event.amount, caster, damage_event.is_critical)

    # HOOK 3: Post-damage (trigger effects)
    EventBus.damage_dealt.emit(damage_event)
```

**Where to add hooks:**
1. **Before damage calculated** - Modify base damage value
2. **Before damage applied** - Apply resistances, shields, damage reduction
3. **After damage dealt** - Trigger "on damage dealt" effects
4. **After damage taken** - Trigger "on damage taken" effects

#### 5.1.3 Movement System Hooks

**Current State:**
- `move_unit_to_cell()` has collision detection, but no pre/post hooks
- `get_walkable_cells()` has no modification points

**Potential Hook Points:**

```gdscript
# GameBoard.gd - WITH HOOKS
func get_walkable_cells(unit: Unit) -> Array:
    var max_movement = unit.move_range  # PROBLEM: Hardcoded!

    # HOOK: Modify movement range
    var movement_event = MovementRangeEvent.new(unit, max_movement)
    EventBus.before_calculate_movement.emit(movement_event)
    max_movement = movement_event.final_range

    # Calculate walkable cells...
    var walkable = _calculate_walkable_cells(...)

    # HOOK: Modify walkable cells (add/remove cells)
    var mod_event = WalkableCellsEvent.new(unit, walkable)
    EventBus.walkable_cells_calculated.emit(mod_event)

    return mod_event.final_cells
```

**Where to add hooks:**
1. **Before movement calculation** - Modify movement range
2. **After movement calculation** - Add/remove walkable cells (flight, water walk)
3. **Before movement** - Allow cancellation (root, stun)
4. **During movement** - Trigger tile effects per cell
5. **After movement** - Trigger "on move" effects

#### 5.1.4 Status Effect Hooks

**Current State:**
- StatusEffects are self-contained with `on_applied()`, `on_turn_start()`, `on_turn_end()`
- No way to react to status effects being applied to others

**Potential Hook Points:**

```gdscript
# StatusEffect.gd - WITH HOOKS
func on_applied(unit: Unit) -> void:
    # HOOK 1: Pre-application (allow cancellation/modification)
    var event = StatusEffectEvent.new(unit, self)
    EventBus.before_status_applied.emit(event)

    if event.cancelled:
        return

    # Apply duration modifiers from event
    duration = event.modified_duration

    # Original logic
    print("[StatusEffect] ", effect_name, " applied to ", unit.unit_name)
    EventBus.status_effect_applied.emit(unit, effect_name, duration)

    # HOOK 2: Post-application (trigger reactions)
    EventBus.after_status_applied.emit(event)
```

**Where to add hooks:**
1. **Before status applied** - Modify duration, resist, cancel
2. **After status applied** - Trigger "when ally/enemy gains status" effects
3. **Before status expires** - Extend duration, trigger "on expiry" effects
4. **Before status triggers** - Modify DoT/HoT values

#### 5.1.5 Unit Stat Hooks

**Current State:**
- Stats are calculated with `get_effective_speed()`, `get_effective_attack()`, etc.
- StatusEffects provide modifiers, but NO other sources

**Potential Hook Points:**

```gdscript
# Unit.gd - WITH HOOKS
func get_effective_attack() -> int:
    var total_attack = attack

    # Existing: Status effect modifiers
    for effect in status_effects:
        total_attack += effect.attack_modifier

    # HOOK: Equipment modifiers
    for equipment in equipped_items:
        total_attack += equipment.attack_bonus

    # HOOK: Relic modifiers
    for relic in active_relics:
        total_attack = relic.modify_attack(total_attack, self)

    # HOOK: Dynamic modifiers (flanking, etc.)
    var event = StatCalculationEvent.new(self, "attack", total_attack)
    EventBus.stat_calculated.emit(event)

    return max(0, event.final_value)
```

**Where to add hooks:**
1. **All stat getters** - `get_effective_X()` for every stat
2. **Before stat used** - Allow situational bonuses (flanking, high ground)
3. **Derived stats** - Crit chance, crit damage, accuracy, evasion

### 5.2 What's Currently Hardcoded That Should Be Dynamic?

#### 5.2.1 Hardcoded Combat Values

**Problem Areas:**

```gdscript
# DamageEffect.gd - HARDCODED CRIT MULTIPLIER
if crit_roll < caster.crit_chance:
    is_crit = true
    final_damage = int(final_damage * 1.5)  # ← HARDCODED 1.5x!

# SHOULD BE:
var crit_multiplier = 1.5
var event = CriticalHitEvent.new(caster, target, final_damage, crit_multiplier)
EventBus.before_critical_hit.emit(event)  # Relics can modify multiplier!
final_damage = int(final_damage * event.final_multiplier)
```

**Other Hardcoded Combat Values:**
- Movement cost per cell (always 1 AP) - should support terrain costs
- Opportunity attack damage (uses full intent damage) - should allow modifiers
- Push damage (always 5) - hardcoded in CollisionSystem
- Collision behavior (always blocks) - should support phasing, ghosting

#### 5.2.2 Hardcoded Ability Behavior

**Problem Areas:**

```gdscript
# Ability.gd - HARDCODED MOVEMENT LOGIC
if needs_movement:
    var move_succeeded = await game_board._execute_move(...)
    # ← No hook for "move then attack" modifiers!
    # ← No way to cancel movement but still attack!
    # ← No way to attack DURING movement (charge attacks)!

# SHOULD HAVE:
var movement_event = AbilityMovementEvent.new(ability, caster, target_cell)
EventBus.before_ability_movement.emit(movement_event)
if movement_event.skip_movement:
    # Relic: "Abilities with range 1 don't require movement"
    pass
else:
    await game_board._execute_move(...)
```

**Other Hardcoded Ability Behaviors:**
- AP costs are static values - should support dynamic costs (cheaper at low HP, etc.)
- Cooldowns tick uniformly - should support cooldown reduction effects
- Range is static - should support situational range bonuses
- AoE shape is fixed - should support AoE size modifiers

#### 5.2.3 Hardcoded Turn Order

**Problem Areas:**

```gdscript
# TurnManager.gd - HARDCODED INITIATIVE
func _compare_initiative(a: Unit, b: Unit) -> bool:
    var a_init = a.get_initiative_value()  # Just speed
    var b_init = b.get_initiative_value()  # Just speed
    # ← No modifiers for first turn!
    # ← No "always goes first" relics!
    # ← No initiative re-rolls!

# SHOULD HAVE:
var event = InitiativeCalculationEvent.new(unit)
event.base_initiative = unit.get_initiative_value()
EventBus.calculate_initiative.emit(event)
# Relics can modify initiative here!
return event.final_initiative
```

#### 5.2.4 Hardcoded Resource Systems

**Problem Areas:**

```gdscript
# PlayerUnit - HARDCODED AP RESTORATION
func restore_action_points():
    current_action_points = max_action_points  # ← Always full restore!

# SHOULD BE:
var event = APRestorationEvent.new(self, max_action_points)
EventBus.before_ap_restored.emit(event)
current_action_points = event.final_ap
EventBus.action_points_changed.emit(self, current_action_points, max_action_points)
```

### 5.3 What's Tightly Coupled That Should Be Loosened?

#### 5.3.1 GameBoard God Object

**Problem:** GameBoard owns and orchestrates EVERYTHING
- Movement execution
- Ability execution
- Turn management
- AI decisions
- Intent visualization
- Collision resolution
- Overlay rendering

**Should be:** GameBoard should be a **coordinator**, not an **executor**

**Better Design:**

```gdscript
# CURRENT (GameBoard does everything)
func _execute_ability(caster, ability, cell):
    # ... 100+ lines of orchestration ...

# BETTER (GameBoard delegates)
func _execute_ability(caster, ability, cell):
    ability_executor.execute(caster, ability, cell, self)
    # AbilityExecutor handles orchestration, GameBoard just coordinates
```

#### 5.3.2 Effects Needing GameBoard

**Problem:** AbilityEffects need `game_board` reference for:
- `PushEffect` - needs `move_unit_to_cell()`
- `MoveEffect` - needs `move_unit_to_cell()`
- Future effects - will all need GameBoard methods

**Should be:** Effects should interact through **interfaces**, not concrete GameBoard

**Better Design:**

```gdscript
# CURRENT (tight coupling)
class PushEffect extends AbilityEffect:
    func execute(..., game_board):
        game_board.move_unit_to_cell(...)  # Directly calls GameBoard!

# BETTER (interface-based)
class PushEffect extends AbilityEffect:
    func execute(..., world_interface):
        world_interface.move_unit(...)  # Calls interface method

# WorldInterface (interface class)
class WorldInterface:
    func move_unit(unit, target, type): pass
    func get_units_at(cell): pass
    func spawn_projectile(...): pass

# GameBoard implements WorldInterface
class GameBoard extends Node2D implements WorldInterface:
    func move_unit(unit, target, type):
        return move_unit_to_cell(unit, target, type)
```

---

## Section 6: Problem Areas for Extensibility

### 6.1 Specific Relic/Effect Examples That Would Be Difficult

#### Example 1: "Add +1 Range to All Abilities"

**Current Implementation Difficulty: 🔴 VERY HARD**

**Why it's hard:**
```gdscript
# Ability.gd
func get_valid_targets(actor, game_state) -> Array[Vector2]:
    # range is directly passed to targeting_pattern
    return targeting_pattern.get_valid_targets(actor.cell, actor, game_state, range)
    # ↑ NO HOOK TO MODIFY RANGE!

# Would need to:
# 1. Modify EVERY ability resource file individually (not scalable!)
# 2. OR add hook in Ability.get_valid_targets() (doesn't exist yet)
# 3. OR override targeting_pattern.get_valid_targets() per pattern (tedious)
```

**What we'd need:**
1. **Before target calculation hook**
2. **Ability modifier system** (exists but unused!)
3. **Relic system that can inject modifiers**

**How it SHOULD work:**
```gdscript
# Relic: +1 Range
class RangeBoostRelic extends Relic:
    func modify_ability_range(ability, base_range, actor):
        return base_range + 1

# Ability.gd - WITH HOOKS
func get_valid_targets(actor, game_state):
    var modified_range = range
    for relic in actor.active_relics:
        modified_range = relic.modify_ability_range(self, modified_range, actor)
    return targeting_pattern.get_valid_targets(..., modified_range)
```

#### Example 2: "On Damage Dealt, Apply Burn"

**Current Implementation Difficulty: 🟡 MEDIUM**

**Why it's medium (not hard):**
```gdscript
# DamageEffect.gd already emits EventBus.unit_damaged
# So we CAN listen to this event!

# Relic system:
class BurnOnHitRelic extends Relic:
    func _init():
        EventBus.unit_damaged.connect(_on_damage_dealt)

    func _on_damage_dealt(target, damage, attacker, damage_type):
        if attacker == owner_unit:  # ← PROBLEM: How do we know owner?
            target.add_status_effect(BurnEffect.new(3, 2))
```

**Problems:**
1. **No owner tracking** - Relics don't know which unit owns them
2. **No relic activation system** - Would need to check "is relic active?"
3. **No filtering** - Triggers on ALL damage, can't filter by ability type
4. **No damage threshold** - Can't do "if damage > 10, apply burn"

**What we'd need:**
1. **Relic base class** with `owner: Unit`
2. **Relic manager** to handle activation/deactivation
3. **Enhanced event data** - DamageEvent class with source ability, type, etc.

#### Example 3: "On Defensive Ability Used, Create Explosion"

**Current Implementation Difficulty: 🔴 VERY HARD**

**Why it's hard:**
```gdscript
# Current ability system:
# - Ability.execute() emits EventBus.ability_used(user, ability, hit_units)
# - But NO way to classify abilities as "defensive"!
# - No tag system, no ability categorization

# Would need:
# 1. Ability tagging system (offensive, defensive, movement, etc.)
# 2. Way to spawn new abilities/effects mid-turn
# 3. Explosion effect template (doesn't exist)
```

**What we'd need:**
1. **Ability tags/categories** - `@export var tags: Array[String] = ["defensive"]`
2. **Dynamic effect spawning** - `spawn_ability_at(explosion_ability, cell, caster)`
3. **Event filtering** - Check if ability has "defensive" tag

**How it SHOULD work:**
```gdscript
# Ability.gd - WITH TAGS
@export var tags: Array[String] = []  # ["offensive", "defensive", "movement"]

# Relic
class ExplosiveDefenseRelic extends Relic:
    func _init():
        EventBus.ability_used.connect(_on_ability_used)

    func _on_ability_used(user, ability, hit_units):
        if user == owner and "defensive" in ability.tags:
            # Spawn explosion centered on user
            var explosion = load("res://Abilities/Explosion.tres")
            spawn_ability(user, explosion, user.cell)
```

#### Example 4: "First Attack Each Turn Costs 0 AP"

**Current Implementation Difficulty: 🔴 EXTREMELY HARD**

**Why it's extremely hard:**
```gdscript
# Current AP system:
# 1. Ability.execute() immediately spends AP
# 2. No way to "preview" AP cost before spending
# 3. No tracking of "attacks this turn"
# 4. No way to modify AP cost dynamically

# PlayerUnit.gd
func spend_action_points(amount: int):
    current_action_points -= amount  # Direct subtraction, no hook!

# Ability.gd
func execute(...):
    actor.spend_action_points(action_point_cost)  # Hardcoded cost!
```

**What we'd need:**
1. **Before AP spent hook** - Modify cost before spending
2. **Per-turn tracking** - "attacks_this_turn" counter
3. **AP cost calculation hook** - Dynamic AP costs
4. **Ability classification** - Know which abilities are "attacks"

**How it SHOULD work:**
```gdscript
# Relic
class FirstStrikeFreeRelic extends Relic:
    var attacks_this_turn = 0

    func _init():
        EventBus.turn_started.connect(_on_turn_start)
        EventBus.before_ap_spent.connect(_on_before_ap_spent)  # ← Doesn't exist!

    func _on_turn_start(unit):
        if unit == owner:
            attacks_this_turn = 0

    func _on_before_ap_spent(event: APSpentEvent):
        if event.source_ability and "attack" in event.source_ability.tags:
            if attacks_this_turn == 0:
                event.modify_cost(0)  # First attack costs 0!
                attacks_this_turn += 1
```

#### Example 5: "Gain +2 Defense When Standing on Fire Tiles"

**Current Implementation Difficulty: 🔴 IMPOSSIBLE (No Tile System)**

**Why it's impossible:**
```gdscript
# PROBLEM 1: No tile type system
# - TerrainLayer only has walkable/unwalkable
# - No fire tiles, water tiles, etc.
# - No tile effect system AT ALL

# PROBLEM 2: No dynamic stat recalculation
# - get_effective_defense() is only called when needed
# - No "recalculate when position changes" trigger

# PROBLEM 3: No positional awareness in stat calculation
# - get_effective_attack() doesn't know where unit is standing
```

**What we'd need:**
1. **Tile type system** - Fire, water, ice, etc.
2. **Tile effect triggers** - `EventBus.tile_entered` actually used
3. **Positional stat modifiers** - Pass `current_cell` to stat getters
4. **Stat recalculation triggers** - When unit moves, recalculate stats

#### Example 6: "When Enemy Dies, Heal All Allies for 10 HP"

**Current Implementation Difficulty: 🟢 EASY**

**Why it's easy:**
```gdscript
# This one ACTUALLY WORKS with current system!

class VampirismRelic extends Relic:
    func _init():
        EventBus.unit_died.connect(_on_unit_died)

    func _on_unit_died(dead_unit, killer):
        if killer == owner and dead_unit.team != owner.team:
            # Get all allies
            var game_state = _get_game_state()  # ← Still need this helper
            for ally in game_state.player_units:
                if ally.is_alive():
                    ally.heal(10)
```

**Why it works:**
- `unit_died` signal already exists
- `Unit.heal()` is public API
- EventBus is globally accessible
- No modification of damage/abilities needed

**Small problems:**
- No easy way to get GameState from relic
- No owner tracking on relic

### 6.2 Architecture Bottlenecks Summary

#### Critical Bottlenecks for Relic System

**1. No Relic Foundation**
- ❌ No `Relic` base class
- ❌ No `RelicManager` to track active relics
- ❌ No `owner: Unit` tracking
- ❌ No activation/deactivation system
- ❌ No relic UI display

**2. Insufficient Event Hooks**
- ❌ No "before damage calculated" hooks
- ❌ No "before AP spent" hooks
- ❌ No "before movement" hooks
- ❌ No "stat calculated" hooks
- ❌ No "ability cost calculated" hooks

**3. Hardcoded Values Everywhere**
- ❌ Crit multiplier (1.5x) is hardcoded
- ❌ Movement cost (1 AP per cell) is hardcoded
- ❌ AP restoration (full restore) is hardcoded
- ❌ Ability ranges are static values
- ❌ AoE sizes are static values

**4. No Modifier/Tag Systems**
- ❌ `Ability.modifiers` exists but is NEVER USED
- ❌ No ability tags (offensive, defensive, movement)
- ❌ No damage type resistances
- ❌ No situational modifiers (flanking, high ground)

**5. Tight Coupling to GameBoard**
- ❌ Effects need `game_board` reference
- ❌ Intents need `game_board` reference
- ❌ No clean interfaces for world interaction
- ❌ Can't test effects in isolation

**6. No Tile Effect System**
- ❌ No tile types (fire, water, ice)
- ❌ No tile effect triggers
- ❌ `tile_entered/exited` signals are emitted but NEVER LISTENED TO
- ❌ No positional modifiers

**7. No Dynamic Stat Recalculation**
- ❌ Stats only calculated when accessed
- ❌ No "recalculate when position changes"
- ❌ No situational stat modifiers
- ❌ get_effective_X() functions have no extension points

---

## Recommendations for Refactoring

### Phase 1: Event Infrastructure
1. Add missing "before_X" events (before_damage_calculated, before_ap_spent, etc.)
2. Create Event data classes (DamageEvent, MovementEvent, APEvent, etc.)
3. Ensure ALL game actions emit events

### Phase 2: Modifier System
1. Implement `AbilityModifier` system (currently unused)
2. Add `Relic` base class with owner tracking
3. Create `RelicManager` for activation/deactivation
4. Add ability tags/categories

### Phase 3: Decouple from GameBoard
1. Create `WorldInterface` abstract class
2. Refactor `AbilityEffect` to use interface instead of `game_board`
3. Refactor `Intent` visualization to use interface
4. Create `EffectExecutor` separate from GameBoard

### Phase 4: Dynamic Values
1. Make all hardcoded values configurable
2. Add hooks for dynamic calculations
3. Implement tile type system
4. Add positional modifiers

### Phase 5: Testing & Polish
1. Unit tests for modifiers
2. Relic examples (10+ relics)
3. UI for displaying active relics
4. Balance testing

---

**End of Analysis**

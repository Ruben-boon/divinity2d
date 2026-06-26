# Enemy Unit System

AI-controlled opponents. Enemies are `EnemyUnit` (`Units/EnemyUnit.gd`, extends
`Unit`), driven by the AI brain and telegraphed to the player via intents.

> The old "movement-only, `decide_move()` + `ai_behavior` enum, alternating
> player/enemy halves" design is gone. Turn order is a unified initiative queue
> (`TurnManager`), there is a full combat system, and enemy decisions run through
> `AIBrain` / `DecisionMaker`.

## EnemyUnit (`Units/EnemyUnit.gd`)

Key exported config:
- **AI:** `movement_pattern: MovementPattern` (how it positions), `ai_scorer_type`
  (reserved).
- **Attack & Intent:** `attack_range: int`, `attack_type: AttackType` (MELEE / …),
  used by the basic attack and intent telegraphing.
- **Abilities:** `abilities: Array[Ability]` (+ `max_ability_slots`), and a
  `basic_attack: BasicAttack`.
- **Action budget:** `action_budget` / `remaining_actions` — how many actions the
  enemy may take per turn (reset each turn via `reset_action_budget()`,
  spent via `consume_action()`).

Per-enemy cooldowns: `ability_cooldowns: Dictionary` with
`tick_ability_cooldowns()`, `is_ability_ready(i)`, `set_ability_cooldown(i)`
(see `docs/COOLDOWN_SYSTEM_EXPLAINED.md`). Enemies do **not** use action points.

Ability/basic-attack tuning is held in per-enemy configs (priority + conditions):
`set_ability_priority()`, `add_ability_condition()`, `set_basic_attack_priority()`.

## AI decision flow

1. On an enemy's turn, `GameBoard._execute_ai_turn(enemy)` runs.
2. `AIBrain.decide_turn(...)` (`AI/AIBrain.gd`) does greedy, priority-based action
   selection, producing a sequence of `AIAction`s for the turn.
3. `AI/DecisionMaker.gd` scores candidate actions (and checks cooldown readiness,
   conditions, movement patterns under `AI/MovementPatterns/`).
4. Chosen actions resolve, telegraphed through the **intent** system so the player
   sees what's coming (see `docs/ABILITY_INTENT_SYSTEM.md`).

For the full AI design and scoring details, see **`AI/README.md`** and
**`docs/AI_SYSTEM_ANALYSIS.md`**.

## Current enemies (`Main.tscn`)

- **Gnoll** (`E_R_Projectile`) — ranged enemy, `team = ENEMY`.
- **Bear** (`E_Melee`) — melee enemy, `team = ENEMY`.

## Adding an enemy

1. Instance the unit scene under `GameBoard`; set `team = ENEMY`.
2. Configure `attack_range`, `attack_type`, `basic_attack`, `movement_pattern`,
   `abilities`, and `action_budget` in the inspector.
3. Assign per-ability priorities/conditions if you want non-default AI weighting.
4. It joins the initiative queue automatically at game start.

## Related docs
- `docs/AI_SYSTEM_ANALYSIS.md`, `AI/README.md` — AI internals
- `docs/HOW_TO_ASSIGN_ENEMY_ABILITIES.md` — wiring enemy abilities
- `docs/ABILITY_INTENT_SYSTEM.md`, `docs/INTENT_COLOR_SYSTEM.md` — telegraphing
- `docs/COOLDOWN_SYSTEM_EXPLAINED.md` — enemy cooldowns
- `docs/TURN_SYSTEM.md` — initiative & turn flow

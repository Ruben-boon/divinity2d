# Initiative-Based Turn System

Speed-based initiative queue: units act in order of their `speed` stat (highest
first), with mixed player/enemy turns. Implemented by
**`GameBoard/TurnManager.gd`**.

## How it works

1. `GameBoard._start_game()` collects all units and calls `turn_manager.initialize(units)`.
2. `initialize()` builds the initiative queue, sorts it by `get_initiative_value()`
   (speed) descending, and emits `combat_started`.
3. `start_first_turn()` begins the first unit's turn (processing start-of-turn
   status effects first).
4. On each turn, GameBoard reacts to `turn_started`:
   - **Player unit** → auto-selected; player moves and/or uses abilities (gated by
     action points), then ends the turn.
   - **Enemy unit** → after a 0.5s delay, `GameBoard._execute_ai_turn()` runs the
     AI (see `AI/AIBrain.gd`).
5. `advance_turn()` moves to the next unit; when the queue wraps, `round_number`
   increments and `round_completed` is emitted.

Per-turn processing in `advance_turn()` / `start_first_turn()`:
- End of turn: `previous_unit.process_status_effects_end_turn()`
- Start of turn: `next_unit.process_status_effects_start_turn()`,
  `tick_ability_cooldowns()`, and (PlayerUnit only) `restore_action_points()`
- Units that can't act (e.g. stunned) are skipped via `can_act()`.

## TurnManager API (`GameBoard/TurnManager.gd`)

**Signals:**
```gdscript
signal turn_started(unit: Unit)
signal turn_ended(unit: Unit)
signal round_completed(round_num: int)
signal initiative_order_changed(queue: Array)
```
(These are also mirrored on `EventBus`.)

**Methods:**
```gdscript
func initialize(units: Array) -> void
func start_first_turn() -> void
func get_current_unit() -> Unit
func advance_turn() -> void
func recalculate_initiative() -> void   # re-sort after a speed change
func remove_unit(unit: Unit) -> void    # death / temporary removal
func insert_unit(unit: Unit) -> void    # summons
```

**Tie-breaking:** higher speed acts first; on a tie, player units go before
enemies (`_compare_initiative`).

## Related components

- **AI** — `AI/AIBrain.gd` (+ `AI/DecisionMaker.gd`, movement patterns). Decides
  and scores enemy actions. *(There is no `AIController.gd` — that was an older name.)*
- **GameState** — `GameBoard/GameState.gd`. Immutable snapshot used by AI for
  spatial queries.
- **GameBoard** — `GameBoard/GameBoard.gd`. Orchestrates turns, executes moves,
  handles player input, owns the manager instances.
- **Intents** — enemy actions are telegraphed via the intent system before they
  resolve (see `docs/ABILITY_INTENT_SYSTEM.md`).

## Current roster (`Main.tscn`)

| Node | Display name | Team | Speed |
|---|---|---|---|
| Knight | Knight | Player | 1 |
| Monk | Monk | Player | 1 |
| E_R_Projectile | Gnoll | Enemy | (see scene) |
| E_Melee | Bear | Enemy | (see scene) |

> Speeds/stats are tuned in the scene inspector; treat the table as a pointer, not
> a balance source of truth.

## Adding a unit

1. Instance the unit scene under `GameBoard`.
2. Set `team`, `unit_name`, `speed`, `move_range`, and abilities in the inspector.
3. It's added to the queue automatically when `initialize()` runs at game start.

## Changing turn order at runtime

```gdscript
unit.speed = 7
turn_manager.recalculate_initiative()
```

## Related docs
- `docs/ABILITY_INTENT_SYSTEM.md`, `docs/INTENT_COLOR_SYSTEM.md`
- `docs/ENEMY_SYSTEM.md`, `docs/AI_SYSTEM_ANALYSIS.md`
- `docs/COOLDOWN_SYSTEM_EXPLAINED.md`

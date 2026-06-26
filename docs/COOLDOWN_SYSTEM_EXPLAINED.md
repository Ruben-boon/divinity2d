# Cooldown System for Enemy vs Player Abilities

Enemies don't have action points, so the cooldown system is tracked differently
for players vs enemies. The same `Ability` resource works for both.

## How It Works

### PlayerUnit (has Action Points)
- Uses `action_point_cost` to limit ability usage (gated by AP, since cards were removed).
- Cooldowns are stored on the **Ability resource** itself (`current_cooldown`).
- When a player uses an ability (`Ability.execute()`):
  1. Spends action points (`spend_action_points`).
  2. Sets `current_cooldown = _get_effective_cooldown(actor)` (relics can modify it).
- Cooldowns tick down via `PlayerUnit.tick_ability_cooldowns()`.

### EnemyUnit (no Action Points)
- Ignores `action_point_cost`.
- Cooldowns are stored **per-enemy-instance** in `ability_cooldowns: Dictionary`
  (maps ability index → remaining turns). See `Units/EnemyUnit.gd`.
- Cooldown is set when the enemy's intent resolves — `Intents/AbilityIntent.gd`
  calls `caster.set_ability_cooldown(ability_index)` — and also at the GameBoard
  ability-execution callsites (`GameBoard/GameBoard.gd`).

## Why Per-Enemy Tracking?

Multiple enemies share the same ability `.tres` file. If cooldowns lived on the
resource, two enemies with the same ability would share one cooldown. Storing the
cooldown in each `EnemyUnit.ability_cooldowns` dictionary keeps them independent:

```
Enemy1.ability_cooldowns[0] = 3   → only Enemy1's cooldown
Enemy2.ability_cooldowns[0] = 0   → Enemy2 can still use it
```

## Key API (`Units/EnemyUnit.gd`)

```gdscript
var ability_cooldowns: Dictionary = {}   # ability index -> remaining turns

func tick_ability_cooldowns() -> void
func is_ability_ready(ability_index: int) -> bool
func set_ability_cooldown(ability_index: int) -> void   # sets to ability.cooldown_turns
```

The AI checks readiness before choosing an ability:
- `AI/DecisionMaker.gd` calls `enemy.is_ability_ready(action.ability_index)`.
- `AI/Conditions/CooldownReadyCondition.gd` wraps the same check as a condition.

## Where cooldowns tick

- `GameBoard/TurnManager.gd` calls `tick_ability_cooldowns()` on the unit whose
  turn is starting (in `advance_turn()` and at first-turn setup). This covers both
  players and enemies.
- `GameBoard/GameBoard.gd._on_turn_started()` additionally calls
  `tick_ability_cooldowns()` for `EnemyUnit`.

> ⚠️ Note: enemy cooldowns are currently ticked in **both** TurnManager and
> GameBoard on the same turn start. If you change tick timing, check both
> callsites to avoid double-ticking.

## Summary

| Feature | PlayerUnit | EnemyUnit |
|---|---|---|
| Action points | Yes (`current_action_points`) | No |
| AP cost | Checked & spent | Ignored |
| Cooldown storage | Ability resource (`current_cooldown`) | Per-unit dict (`ability_cooldowns`) |
| Cooldown set | In `Ability.execute()` | In `AbilityIntent` / GameBoard execution |
| Readiness check | `Ability.can_use()` | `is_ability_ready()` via DecisionMaker |

## Related code
- `Abilities/Ability.gd` — `execute()`, `can_use()`, `tick_cooldown()`, `_get_effective_cooldown()`
- `Units/EnemyUnit.gd` — per-enemy cooldown dictionary + API
- `AI/DecisionMaker.gd`, `AI/Conditions/CooldownReadyCondition.gd` — readiness checks
- `Intents/AbilityIntent.gd`, `GameBoard/GameBoard.gd`, `GameBoard/TurnManager.gd` — set/tick callsites

# Tower Defense Mechanic — Implementation Plan

A friendly, stationary **Tower** the player must defend. Enemies prefer to attack
it (weighted, per-enemy). If the tower dies → **defeat**. Kill all enemies → **victory**.

> Status: planned (not yet implemented). v1 scope. See "Deferred" at the bottom.

---

## Design summary (resolved)

| Decision | Choice |
|---|---|
| Structure | `TowerUnit extends Unit` (not PlayerUnit), `Team.PLAYER` |
| Turn order | Excluded from initiative queue — never takes a turn |
| AI targeting | Weighted score in `DecisionMaker._find_best_target`: distance + per-enemy `tower_focus` + exposure bonus |
| `tower_focus` | `@export` on `EnemyUnit`, default leans toward tower; `0.0` = pure player-hunter |
| Movement | Immovable (can't be pushed/pulled); **can** take collision damage when slammed into |
| Status effects | Immune (`add_status_effect` early-returns) — avoids no-turn-tick problem |
| Healing | Allowed (repair) — works for free via `Unit.heal()` |
| Health bar | Standard `UnitHealthBar`, always visible (free) |
| Count / placement | Exactly one, hand-placed in `Main.tscn` as child of `GameBoard` |
| Stats / art | `max_health = 20`; sprite = `tinyswordspack/.../Red Buildings/Tower.png` |
| Lose | Tower died → `EventBus.player_defeat()` |
| Win | No living `EnemyUnit` remains → `EventBus.player_victory()` |
| End-state | Checked in `_on_unit_died`, `_game_over` guard; defeat beats victory on ties |
| Halt | `_game_over` gates `advance_turn`, `_unhandled_input`, AI action loop |
| End screen | One reusable `EndScreen` CanvasLayer, `show_victory()`/`show_defeat()`, dim + fade-in, Retry + Quit |

---

## Implementation steps

### 1. `TowerUnit` class — `Units/TowerUnit.gd`
- `class_name TowerUnit extends Unit`.
- Override `add_status_effect(effect)` → early-return (status-immune).
- Add `func is_immovable() -> bool: return true` (consumed by push/pull sources).
- Add `func acts_in_turn_order() -> bool: return false` (consumed by TurnManager).
  - Add the same method to base `Unit` returning `true`, so the check is polymorphic and
    doesn't require type-sniffing `TowerUnit` in TurnManager.

### 2. `TowerUnit.tscn` — `Units/TowerUnit.tscn`
- Mirror `Units/Unit.tscn` node structure: `Path2D(script=TowerUnit.gd, grid=Grid.tres)`
  → `PathFollow2D` → `Sprite (AnimatedSprite2D)` + `AnimationPlayer`.
- `SpriteFrames` with a single-frame `idle` animation using `Tower.png`.
- `AnimationPlayer` with `idle` (+ `selected` to satisfy `Unit.is_selected` setter, though
  tower is never selected), autoplay `idle`. Mirror Unit.tscn's modulate-based anims.
- `max_health = 20`.

### 3. Place the tower in `Main.tscn`
- Add one `TowerUnit` instance as a child of `GameBoard`, on a chosen cell.
  Picked up automatically by `GameBoard._reinitialize()` (scans children for `Unit`).

### 4. Exclude tower from initiative — `GameBoard/TurnManager.gd`
- In `initialize()`, skip units where `not unit.acts_in_turn_order()` when appending to
  `initiative_queue`. (Tower still lives in `_units` / `GameState`, just not the queue.)

### 5. AI targeting — `AI/DecisionMaker.gd` `_find_best_target`
- Replace pure closest-distance pick with a score per candidate:
  - base: `-distance` (closer = higher)
  - `+ tower_focus` bonus if candidate is a `TowerUnit` (read `actor.tower_focus`)
  - `+ exposure_bonus` if candidate is the tower AND no player unit is adjacent to it
    (undefended → enemies lunge).
- Tower stays in `game_state.player_units` automatically (it's PLAYER team), so it's
  already a candidate; we only change how candidates are ranked.
- No changes to positioning/projectile/pathfinding — `TowerUnit` is a `Unit`, works as-is.

### 6. `tower_focus` export — `Units/EnemyUnit.gd`
- `@export var tower_focus: float = <default>` in the `AI` group (next to `movement_pattern`).
- Default leans toward tower; `0.0` = ignore tower / pure player-hunter (assassin archetype).

### 7. Immovability — push/pull sources
- Guard at the source(s) that apply forced movement to a target: if
  `target.is_immovable()`, skip moving it (it can still be a collision *target* — that path
  is unchanged and already deals tower damage when an enemy is slammed into it).
- Confirm exact call sites during implementation (MoveEffect / PushEffect / CollisionSystem
  forced-move path). The base `Unit.is_immovable()` returns false so existing units are unaffected.

### 8. Win/lose detection — `GameBoard/GameBoard.gd` `_on_unit_died`
- Add `var _game_over := false`.
- In `_on_unit_died`, after existing cleanup:
  - if `_game_over`: return.
  - if dead unit is `TowerUnit`: `_game_over = true`; `EventBus.player_defeat.emit()`;
    show defeat screen. (Defeat checked first → beats victory on ties.)
  - else if no living `EnemyUnit` in `_units`: `_game_over = true`;
    `EventBus.player_victory.emit()`; show victory screen.

### 9. Halt the game on `_game_over`
- `advance_turn` path: early-return when `_game_over` (cheapest: guard in `_on_turn_ended`/
  the GameBoard callers, or check before calling `turn_manager.advance_turn()`).
- `_unhandled_input`: early-return at top when `_game_over`.
- `_execute_ai_turn` action loop: bail out (alongside the existing
  `if turn_manager.get_current_unit() != enemy: return` safety checks) when `_game_over`.

### 10. End screen — `UI/EndScreen.gd` + `UI/EndScreen.tscn`
- `CanvasLayer` (high layer, like `DamageNumberLayer`).
- Dim full-screen background + centered panel + title label + Retry/Quit buttons.
- `show_victory()` / `show_defeat()` set title text + theming; fade-in tween.
- Retry → `get_tree().reload_current_scene()`. Quit → `get_tree().quit()`.
- Instantiated/added by `GameBoard` when an end-state fires.

---

## Emergent behaviors (free, from the weighted targeting)
- **Body-block trap:** player between enemy and tower → enemy kills blocker; blocker leaving
  exposes tower. Player is taxed for defending.
- **Projectile shield:** player in a ranged enemy's firing lane eats the shot meant for the
  tower (projectile stops at first unit). Stepping out exposes the tower.
- **Siege chip-focus:** high-`tower_focus` enemy keeps hammering the tower past juicier players.

## Deferred (future "siege archetype" pass)
- Enemies that **push/pull the defending player** out of the lane / off the adjacent tile,
  then attack the tower. Requires new multi-action combo planning in `DecisionMaker`/`AIBrain`.
- Dedicated tower HP UI (big bar / low-HP screen warning).
- "Survive N rounds" objective variant.
- Status-effect-on-tower (needs a tower tick hook).
- Multiple towers.

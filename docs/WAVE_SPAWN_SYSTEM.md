# Wave + Spawn-Telegraph System — Implementation Plan

An Into-the-Breach-flavored wave system layered on the tower-defense objective.
Enemies arrive in timed **waves** at authored **spawn cells**. One round before a
spawn, a **marker** appears on the cell and that cell becomes a **temporary wall**
(reserved) — nobody can enter or be pushed onto it — guaranteeing it's empty when
the enemy spawns. Victory = clear all enemies **and** no waves remain.

> Status: **implemented** (not yet run/verified in Godot). Builds on docs/TOWER_DEFENSE_MECHANIC.md.
>
> Files: `GameBoard/WaveEntry.gd`, `GameBoard/WaveManager.gd`, `Units/Enemies/Bear.tscn`,
> spawn-marker rendering in `UnitOverlay.gd`, wiring + reserved-cell guards in `GameBoard.gd`,
> push/pull guard in `CollisionSystem.trace_movement_path` + `MoveEffect.gd`, new EventBus
> signals, and the `WaveManager` node + bear wave authored in `Main.tscn`
> (round 3 spawn at cell (15,30), telegraphed in round 2).

---

## Design summary (resolved)

| Decision | Choice |
|---|---|
| Arrival | Timed waves at authored spawn cells (multiple distinct cells, not one portal) |
| Telegraph | 1 round ahead: a **spawn marker** (generic, not a ghost sprite) on the cell |
| Reserved tile | Telegraphed cell is a **temporary wall**: unwalkable + can't be pushed onto, from marker until spawn. Solves "occupied on spawn" — tile is guaranteed empty. |
| Win | No living enemies **AND** no pending/active waves remaining |
| Lose | Tower destroyed (unchanged) |
| Schedule source | `@export` array on the `WaveManager` node in `Main.tscn` (promote to `.tres` later) |
| Starting units | Hand-placed in `Main.tscn` (gnoll). WaveManager handles only timed spawns (bear onward). |

### Example schedule (the stated scenario)
- Round 1: Gnoll already on board (hand-placed, not a wave entry).
- Round 2: marker appears on the bear's cell; that cell becomes reserved (temp wall).
- Round 3: Bear spawns on that cell; reservation lifts.

---

## Data shape

A wave entry: `{ spawn_round: int, enemy_scene: PackedScene, spawn_cell: Vector2 }`.
- `enemy_scene` — a packed scene that instances an `EnemyUnit` (e.g. a Bear scene), so
  spawned enemies are authored the same way as hand-placed ones.
- Marker shows at the start of round `spawn_round - 1`; spawn fires at the start of `spawn_round`.

Authoring note: Godot exports can't hold an array of arbitrary structs cleanly, so
the v1 schedule is three parallel exported arrays (`wave_rounds: Array[int]`,
`wave_scenes: Array[PackedScene]`, `wave_cells: Array[Vector2]`) OR a small
`WaveEntry` Resource subclass exported as `Array[WaveEntry]`. **Recommendation:
`Array[WaveEntry]`** (a tiny `Resource` with the three fields) — cleaner to author and
matches the data-driven convention. Decide at implementation time.

---

## Implementation steps

### 1. `WaveEntry` resource — `GameBoard/WaveEntry.gd`
- `class_name WaveEntry extends Resource` with `@export var spawn_round: int`,
  `@export var enemy_scene: PackedScene`, `@export var spawn_cell: Vector2`.

### 2. `WaveManager` — `GameBoard/WaveManager.gd`
- `class_name WaveManager extends Node`.
- `@export var waves: Array[WaveEntry]`.
- State: `var reserved_cells: Dictionary` (Vector2 -> WaveEntry being telegraphed).
- API:
  - `has_pending_waves() -> bool` — any wave not yet spawned (telegraphed or future).
  - `is_cell_reserved(cell) -> bool`.
  - `get_reserved_cells() -> Array` — for pathfinding obstacle injection + marker drawing.
  - `on_round_started(round_number, game_board)`:
    - Spawn any wave whose `spawn_round == round_number` (un-reserve its cell, instance
      enemy, place at cell, register in `_units`, insert into turn order).
    - Then telegraph any wave whose `spawn_round == round_number + 1` (reserve cell + show marker).
  - Emits `EventBus` signals for spawn/telegraph (new signals; see step 7).

### 3. Hook WaveManager into the round lifecycle — `GameBoard.gd`
- Instantiate `WaveManager` in `_ready` (like the other managers); add as child;
  read its `waves` (the node lives in `Main.tscn` so the export is authored there).
- Connect `turn_manager.round_completed` (or a round-start signal) so the WaveManager
  runs at the **start of each round**. Note: `TurnManager` emits `round_completed` when a
  round *ends*; the new round begins immediately after. Drive telegraph/spawn off that
  boundary. Round 1 setup (telegraph for round 2) also needs to run at game start —
  call `wave_manager.on_round_started(1, self)` after `_start_game()`.
- Spawning mid-game must insert into the initiative queue via the existing
  `TurnManager.insert_unit(enemy)`, and into `_units[cell]`.

### 4. Reserved cells block movement — three sites
- **`GameBoard.get_walkable_cells`**: append `wave_manager.get_reserved_cells()` to the
  `obstacles` list (alongside occupied cells + unwalkable terrain). Covers player overlay
  AND enemy AI pathing.
- **`GameBoard.move_unit_to_cell`**: refuse a move whose target is reserved (covers forced
  movement — can't push/pull a unit onto a reserved spawn tile).
- **`CollisionSystem.trace_movement_path`**: stop before a reserved cell (push/pull stops
  short, like a wall). WaveManager reference or a reserved-check callback passed in.
- Add a single `GameBoard.is_cell_reserved(cell)` helper that delegates to WaveManager so
  all three sites share one source of truth.

### 5. Spawn marker visual — reuse overlay/intent rendering
- Draw a generic marker on each reserved cell (e.g. a tinted tile on `UnitOverlay`, or a
  Sprite2D like the hover cursor). Generic art — NOT a ghost enemy sprite.
- Marker appears when a cell is reserved, clears when the enemy spawns there.

### 6. Victory condition tweak — `GameBoard._check_end_state`
- Victory now requires BOTH: no living `EnemyUnit` in `_units` **AND**
  `not wave_manager.has_pending_waves()`. (Defeat / tower path unchanged.)
- This prevents winning after clearing round 1 while the bear is still scheduled.

### 7. New EventBus signals (optional but consistent)
- `wave_telegraphed(cell: Vector2, round_number: int)`
- `enemy_spawned(unit: Unit, cell: Vector2)`
- For UI/sound hooks. Not strictly required for the mechanic.

### 8. Place WaveManager + author the schedule in `Main.tscn`
- Add a `WaveManager` node (child of `GameBoard` or Main) with the `waves` array:
  one entry `{ spawn_round = 3, enemy_scene = Bear.tscn, spawn_cell = <cell> }`.
- Requires a **Bear enemy scene** to instance. If the bear currently only exists as a
  hand-placed node configuration (script override + spriteframes in Main.tscn), it must
  be saved as its own `.tscn` to be spawnable. (Check during implementation.)

---

## Edge cases handled
- **Occupied-on-spawn:** impossible — the cell was reserved (temp wall) the whole prior
  round, so nothing can be standing on it. No bump logic needed.
- **Pushing onto a spawn tile:** blocked at move_unit_to_cell + CollisionSystem.
- **Spawn tile cuts off a path:** intended — reserved tiles shape movement for that round
  (a telegraph near the tower can sever a defender's route). This is a feature.
- **Clearing an early wave:** does not win while later waves pend (victory checks waves).

## Deferred
- Ghost-sprite telegraph (showing the actual enemy), spawn-tile damage/denial, dynamic
  (rule-based) spawn cells, endless/survival mode, `.tres` encounter definitions,
  buildable defenses between waves.

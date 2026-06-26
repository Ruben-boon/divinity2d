# Forced Movement System — Developer Guide

Pushing, pulling, teleporting, and charging mechanics. The system centralizes all
position changes through `GameBoard.move_unit_to_cell()` and resolves collisions
via `GameBoard/CollisionSystem.gd`.

> **History:** an older `Actions/` directory (`PushAction`, `PullAction`,
> `TeleportAction`, `ChargeAction`) was removed. All callers now go through
> `move_unit_to_cell()` directly — there are no remaining references to those
> deleted classes.

---

## The centralized move

All forced movement should go through this single method
(`GameBoard/GameBoard.gd`):

```gdscript
func move_unit_to_cell(
    unit: Unit,
    target_cell: Vector2,
    movement_type: String = "walk",   # "walk" | "push" | "pull" | "teleport" | "charge"
    is_forced: bool = false,
    skip_animation: bool = false
) -> bool
```

It:
1. Checks collision via `collision_system.check_collision(unit, target_cell, _units, is_forced)`.
2. Resolves wall/unit collisions (and collision damage) through `CollisionSystem`.
3. Updates the spatial index (`_units`) so internal state never desyncs.
4. Emits movement events on `EventBus`.
5. Animates (unless `skip_animation`).

Returns `true` if the move resolved.

## CollisionSystem (`GameBoard/CollisionSystem.gd`)

Helpers for forced movement, e.g.:
- `get_push_direction(from_cell, to_cell)` — unit direction to push along.
- `check_collision(unit, target_cell, units, is_forced)` — what (if anything) the
  unit would hit and how to resolve it.

`GameBoard/PushPullPreview.gd` (a TileMapLayer) previews where a push/pull lands.

## How an ability performs a push

From a custom `Ability` subclass that has `game_board` (this is the pattern used
by `ShieldBashAbility`, `WhirlwindAbility`, `PushEffect`, etc.):

```gdscript
func execute(actor: Unit, target_cell: Vector2, game_board) -> void:
    var game_state := GameState.new(game_board.get_all_units(), game_board.grid, game_board.turn_manager.round_number)
    var target := game_state.get_unit_at(target_cell)
    if not target:
        return
    var dest := CollisionSystem.calculate_push_destination(actor.cell, target.cell, push_distance)
    await game_board.move_unit_to_cell(target, dest, "push", true, false)
```

`calculate_push_destination()` (static on `CollisionSystem`) gives the push target
cell; `move_unit_to_cell()` resolves collisions/damage and keeps the spatial index
in sync. For pulls use `calculate_pull_destination()` + `"pull"`, and for
self-teleports call `move_unit_to_cell(actor, target_cell, "teleport", false, false)`.

## Forced-movement effects (`Abilities/AbilityEffects/`)

- `PushEffect.gd` — push the target away from the caster via `move_unit_to_cell`.
- `GustPushEffect.gd` — directional gust push (used by `Gust`).
- `MoveEffect.gd` — reposition a unit (push/pull/teleport/swap) via `move_unit_to_cell`,
  with a legacy fallback only when no `game_board` is available.

## Example abilities (`Abilities/`)

Custom `Ability` subclasses intended to use forced movement:
`ShieldBashAbility.gd`, `GrapplingHookAbility.gd`, `BlinkAbility.gd`,
`DashStrikeAbility.gd` (replaces the old ChargeStrike), `WhirlwindAbility.gd`.

## Related docs
- `docs/SCALABILITY_ANALYSIS.md` — original design rationale for centralized movement
- `docs/QUICK_START.md` — adding abilities to units

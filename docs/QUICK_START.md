# Quick Start — Giving a Unit Abilities

How to add an ability to a player unit and try it in-game. Abilities are
data-driven `.tres` resources; a `PlayerUnit` simply holds a list of them.
*(There is no card/deck system — abilities are used directly, gated by action
points and cooldowns.)*

## Add an ability to a unit

1. Open `Main.tscn` in Godot.
2. Select a player unit under `GameBoard` (e.g. **Knight** or **Monk**).
3. In the Inspector, find the **Abilities** array (`PlayerUnit.abilities`).
4. **Add Element** → load an ability `.tres` from `Abilities/Player/...`.
5. Save the scene and run (F5).

In-game the unit's abilities appear in the **AbilityBar** at the bottom. Each is
gated by its **action point cost** and **cooldown**.

## Available player abilities (`Abilities/Player/`)

| Folder | Abilities |
|---|---|
| `Melee/` | Bash, DashStrike, GroundSlam, ShieldBash, Stab |
| `Movement/` | Disengage, GrapplingHook, PushBack, TeleportStrike |
| `Ranged/` | DaggerThrow, PiercingArrow, QuickShot |
| `Support/` | Defend, DefensiveStance, Entangle, Gust, HealingTouch, NaturesWrath, Protect, RegenerationAura, Stealth |

Example — **GrapplingHook** (`Abilities/Player/Movement/GrapplingHook.tres`):
shoots a hook in a line and pulls the first unit hit 2 cells toward the caster
(uses a custom `GrapplingHookAbility` script + `LineProjectilePattern`).

## How an ability is built

An `Ability` (`Abilities/Ability.gd`) is composed of:
- a **TargetingPattern** (which cells it can hit / affects),
- one or more **AbilityEffects** (damage, heal, push, status…),
- optional **AbilityConditions** (when it's usable) and **AbilityModifiers** (relic hooks).

Some abilities use a custom subclass (e.g. `GrapplingHookAbility.gd`,
`ShieldBashAbility.gd`, `WhirlwindAbility.gd`) for behavior that composition alone
can't express; the `.tres` sets `script_class` to that subclass.

To build a new ability, see **`docs/ABILITY_SYSTEM_GUIDE.md`** and
**`docs/ABILITY_SYSTEM_ARCHITECTURE.md`**.

## Forced movement (push / pull / charge)

Movement-based abilities go through `GameBoard.move_unit_to_cell()` and
`GameBoard/CollisionSystem.gd`, which keep the spatial index in sync and handle
wall-slam collision damage. See **`docs/FORCED_MOVEMENT_GUIDE.md`**.

## Related docs
- `docs/ABILITY_SYSTEM_GUIDE.md` — building abilities
- `docs/ABILITY_SYSTEM_ARCHITECTURE.md` — the composition architecture
- `docs/FORCED_MOVEMENT_GUIDE.md` — push/pull/collision
- `docs/COOLDOWN_SYSTEM_EXPLAINED.md` — AP & cooldown gating

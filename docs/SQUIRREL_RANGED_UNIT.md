# Squirrel Ranged Unit — OBSOLETE

> ⚠️ **This document is obsolete and kept only for history.**
>
> The **Squirrel** unit it describes no longer exists in the project, and the
> stat model it uses (`accuracy`, `evasion`, the player-side `attack_range`) was
> removed. Current units use `attack`, `magic_attack`, `crit_chance`, and
> `current_defense` (see `Units/Unit.gd`).
>
> Do not use this as a reference for current behavior.

## What replaced it

- **Ranged combat is now ability-driven**, not a per-unit `attack_range` stat for
  players. Give a unit ranged abilities like `QuickShot`, `DaggerThrow`, or
  `PiercingArrow` (`Abilities/Player/Ranged/`).
- `attack_range` still exists, but only on **`EnemyUnit`** (`Units/EnemyUnit.gd`),
  used by enemy basic attacks / intents.
- The current ranged enemy is the **Gnoll** (`E_R_Projectile` in `Main.tscn`).

See `docs/QUICK_START.md` and `docs/ABILITY_SYSTEM_GUIDE.md` for how ranged
abilities work today, and `docs/ENEMY_SYSTEM.md` for enemy attack ranges.

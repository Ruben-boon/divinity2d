# div22d — Tactical RPG (Godot 4.5)

Grid-based tactical RPG (Fire Emblem / Slay-the-Spire-flavored) in **Godot 4.5**.
Speed-based initiative turns, AP-driven abilities, relics, status effects, and
enemy AI with telegraphed intents.

- **Main scene:** `Main.tscn` (root `Main`, Node2D)
- **Grid:** `GameBoard/Grid.tres` — 24×36 cells, 80×80 px
- **Resolution:** 1920×1080, borderless

> **Note:** This file is the lean entry point. Detailed system docs live in [`docs/`](docs/).
> Keep this file short — link out, don't inline. See **Maintaining this file** at the bottom.

---

## Architecture at a glance

`GameBoard` (`GameBoard/GameBoard.gd`) is the orchestrator. It owns the spatial
unit index and delegates to these managers (all instantiated in GameBoard):

| Manager | Class / File | Role |
|---|---|---|
| Turn order | `TurnManager` (`GameBoard/TurnManager.gd`) | Speed-based initiative queue, rounds |
| Enemy AI | `AIBrain` (`AI/AIBrain.gd`) + `DecisionMaker`, movement patterns | Decides + scores enemy actions |
| Combat | `CombatSystem` (`Combat/CombatSystem.gd`) | Damage/heal resolution |
| Intents | `IntentManager` / `IntentVisualizer` (`GameBoard/`); intent types in `Intents/` | Telegraphs enemy actions |
| Collision/forced move | `CollisionSystem` (`GameBoard/CollisionSystem.gd`) | Push/pull, wall slams |
| Movement overlay | `MovementOverlayManager` | Walkable-cell highlight (terrain-cost weighted) |
| Terrain | `TerrainLayer` (`GameBoard/TerrainLayer.gd`) + `TerrainData` | Per-cell properties: walkable, sight, move cost, elemental surfaces (fire/water/oil). See `docs/TERRAIN_SURFACE_SYSTEM.md` |
| Waves | `WaveManager` (`GameBoard/WaveManager.gd`) + `WaveEntry` | Timed enemy spawns; telegraphs/reserves spawn cells one round ahead |

**Autoloads** (`project.godot` → `[autoload]`):
- `EventBus` (`autoload/EventBus.gd`) — game-wide signal bus (combat, movement, abilities, turns, intents).
- `ModifierSystem` (`autoload/ModifierSystem.gd`) — queryable stat modifiers powering relics (e.g. "+1 range to fire abilities").
- `RelicManager` (`autoload/RelicManager.gd`) — equips/tracks relics per unit.

### Units
- `Unit` (`Units/Unit.gd`) — base: grid position, stats (health, attack, defense, speed), movement, animation.
- `PlayerUnit` (`Units/PlayerUnit.gd`) — adds **action points** + an `abilities` list. Each ability is gated by AP cost and cooldown. *(No card system — removed; abilities are used directly.)*
- `EnemyUnit` (`Units/EnemyUnit.gd`) — AI-controlled, uses intents instead of AP. Has `tower_focus` weighting how strongly it targets the tower. Spawnable enemies live as standalone scenes (e.g. `Units/Enemies/Bear.tscn`).
- `TowerUnit` (`Units/TowerUnit.gd`) — passive friendly structure the player defends. Takes no turn, immovable, status-immune. If it dies → defeat. See `docs/TOWER_DEFENSE_MECHANIC.md`.

### Abilities (data-driven, `Abilities/`)
An `Ability` (`Abilities/Ability.gd`) is a `Resource` composed of:
- **TargetingPattern** (`Abilities/TargetingPatterns/`) — valid + affected cells (single, line, arc, AoE, gust…). Abilities can target **any** in-range tile (empty/friendly/enemy/water); range/min-range/LoS/shape still apply, but unit/team filters are ignored. Self-relocation moves still need an empty destination.
- **AbilityEffect** (`Abilities/AbilityEffects/`) — what it does (damage, heal, push, status…).
- **AbilityCondition** (`Abilities/AbilityConditions/`) — usage gating.
- **AbilityModifier** (`Abilities/AbilityModifiers/`) — relic/buff hooks via `ModifierSystem`.

Concrete abilities are `.tres` resources under `Abilities/Player/…` and `Abilities/Enemy/…`.

### Other systems
- **Waves & objective** — enemies arrive in timed waves (`WaveManager`) at authored cells, telegraphed one round ahead (cell reserved as a temporary wall). Win = clear all enemies with no waves pending; lose = the `TowerUnit` is destroyed. See `docs/WAVE_SPAWN_SYSTEM.md`, `docs/TOWER_DEFENSE_MECHANIC.md`.
- **Status effects** — `StatusEffects/` (poison, haste, stun, regen, stealth, rooted, vulnerable…), processed by `TurnManager` at turn start/end.
- **Relics** — `relics/` (`.gd` + `.tres`), driven by `ModifierSystem` + `RelicManager`.
- **UI** — `UI/` (`AbilityBar`, `TurnOrderUI`, `UnitPortrait`, `UnitHealthBar`, intent tooltips).
- **VFX** — `VFX/` (projectiles, damage numbers, camera shake).

---

## Where things live

```
GameBoard/   board orchestration, turns, grid, pathfinding, collision, cursor
Units/       Unit / PlayerUnit / EnemyUnit + scene + sprites
Abilities/   Ability resource + TargetingPatterns / Effects / Conditions / Modifiers + .tres
AI/          AIBrain, DecisionMaker, movement patterns, logging
Intents/     enemy action telegraphing
StatusEffects/  buffs & debuffs
relics/      relic scripts + resources
Combat/      CombatSystem (damage/heal)
autoload/    EventBus, ModifierSystem, RelicManager
core/ events/ queries/   modifier + event + world-query primitives
UI/          HUD and overlays
VFX/         projectiles, damage numbers, camera
tests/       test scenes/scripts
docs/        detailed system documentation (see index below)
```

---

## Conventions

- Private vars prefixed `_` (`_units`, `_selected_ability`). Exports unprefixed.
- Signals: `snake_case`. Class names: `PascalCase` via `class_name`.
- Constants: `SCREAMING_SNAKE_CASE`. Doc comments use `##`.
- New data-driven content (abilities, relics, status effects) = a new `.gd` subclass + a `.tres` resource; wire it through the existing system rather than hard-coding.
- Cross-system communication goes through `EventBus` signals where possible (loose coupling).

---

## Documentation index (`docs/`)

Detailed, system-specific docs. *(Written incrementally over time — treat as
reference, and verify against code if something looks stale.)*

- **Abilities:** `ABILITY_SYSTEM_ARCHITECTURE.md`, `ABILITY_SYSTEM_GUIDE.md`, `ABILITY_DAMAGE_ANALYSIS.md`, `COOLDOWN_SYSTEM_EXPLAINED.md`, `MULTI_ACTION_SYSTEM.md`
- **AI & enemies:** `AI_SYSTEM_ANALYSIS.md`, `AI_IMPLEMENTATION_PLAN.md`, `AI_LOGGING_GUIDE.md`, `ENEMY_SYSTEM.md`, `HOW_TO_ASSIGN_ENEMY_ABILITIES.md`, `TEST_NEW_AI.md`
- **Intents:** `ABILITY_INTENT_SYSTEM.md`, `INTENT_COLOR_SYSTEM.md`
- **Turns & movement:** `TURN_SYSTEM.md`, `FORCED_MOVEMENT_GUIDE.md`
- **Controls & input:** `CONTROLS.md` (ability hotkeys, camera, auto-targeting toggle)
- **Terrain:** `TERRAIN_SURFACE_SYSTEM.md`
- **Waves & objective:** `WAVE_SPAWN_SYSTEM.md`, `TOWER_DEFENSE_MECHANIC.md`
- **Relics:** `RELIC_SYSTEM_ENHANCEMENTS.md`, `COMBAT_START_RELICS_IMPLEMENTATION.md`, `SLAY_THE_SPIRE_RELIC_ANALYSIS.md`
- **Units:** ~~`SQUIRREL_RANGED_UNIT.md`~~ (obsolete — the Squirrel unit was removed; ranged combat is now ability-driven)
- **Project meta:** `PROJECT_STATUS.md`, `QUICK_START.md`, `LAUNCH_CHECKLIST.md`, `TODO.md`, `SCALABILITY_ANALYSIS.md`
- **Archive:** `ARCHIVE_CLAUDE_OLD.md` — the old (outdated) CLAUDE.md, kept for reference only. Do not trust it; do not link new readers to it.

System-local docs also live next to their code (e.g. `AI/README.md`, `Abilities/Enemy/Attack/README.md`, `Abilities/SkillIcons/README.md`).

---

## Maintaining this file

**Goal: this file stays small, accurate, and current.** When you (an AI agent or
developer) learn something durable or add a verified feature, update CLAUDE.md —
but keep it lean.

**Update CLAUDE.md when:**
1. **A new system/manager is added** — add one row/bullet to the architecture map and, if it has its own doc, a link under the docs index. Don't paste the implementation.
2. **A system is removed or significantly changed** — fix or delete the stale lines immediately (e.g. the card system was removed; this file no longer describes it).
3. **A durable fact changes** — grid size, autoloads, main scene, resolution, core conventions.
4. **A new detailed doc is written** — add it to the docs index instead of inlining its content here.

**Rules to keep it lean:**
- **Link, don't inline.** Anything longer than a few lines belongs in a `docs/<TOPIC>.md`, referenced here.
- **Verify before writing.** Only state things confirmed against the actual code/scene — don't copy assumptions. A feature is "verified" once it runs correctly in-game or under `tests/`.
- **One source of truth.** If a fact lives in a `docs/` file, point to it rather than duplicating it.
- **Prune on sight.** If you notice something here that's now false, fix it in the same change — never leave known-stale lines.
- **No changelog dumps.** This is an orientation map, not a history. Detailed write-ups go in `docs/`.

When adding a new doc, name it `docs/<TOPIC>.md` in SCREAMING_SNAKE_CASE and add a single indexed link above.

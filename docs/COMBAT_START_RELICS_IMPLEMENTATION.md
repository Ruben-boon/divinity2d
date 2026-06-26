# Combat Start / End Relics

How relics hook into combat start and end. Covers the `combat_started` /
`combat_ended` signals and the example combat-start relics.

> **Status (verified against code):**
> - **Combat start: working.** `EventBus.combat_started` is emitted and relics use it.
> - **Combat end: NOT wired up.** `combat_ended`, `player_victory`, and
>   `player_defeat` signals are declared in `EventBus.gd` but are **never emitted
>   or consumed** anywhere. There is no `_check_combat_end()` in GameBoard. Any
>   combat-end relic described below is a *pattern for future work*, not a live feature.

---

## Combat Start (working)

### Signal (`autoload/EventBus.gd`)
```gdscript
signal combat_started()
signal combat_ended(victory: bool)   # declared but currently UNUSED
```

### Emission point
`combat_started` is emitted from **`GameBoard/TurnManager.gd` → `initialize()`**,
after the initiative queue is built (not from GameBoard — the older docs were wrong about this):

```gdscript
# Emit combat_started event for relics that trigger at combat start
EventBus.combat_started.emit()
```

So a relic that connects to `combat_started` fires once, right after units are
set up and before the first turn.

---

## Example combat-start relics (exist in `relics/`)

All three exist as `.gd` + `.tres` and follow the same pattern.

### Vajra — `relics/Vajra.gd`
"At combat start, gain +1 Attack" (flat modifier).
```gdscript
func _on_activate() -> void:
    connect_event(EventBus.combat_started, _on_combat_started)

func _on_combat_started() -> void:
    add_flat_modifier(ModifierQuery.Type.ATTACK, 1.0)
```

### Anchor — `relics/Anchor.gd`
"Start each combat with defense" — applies `DefensiveStanceEffect` (damage reduction)
to the owner at combat start.

### Bag of Marbles — `relics/BagOfMarbles.gd`
"At combat start, apply Vulnerable to all enemies" — finds the GameBoard, iterates
all units, and applies `VulnerableEffect` to units on the opposing team.

### VulnerableEffect — `StatusEffects/VulnerableEffect.gd`
Debuff that increases damage taken (default +50% for 2 turns), applied via a
`ModifierQuery.Type.DAMAGE_TAKEN` modifier.

---

## Patterns for new combat-start relics

### Stat modifier at start
```gdscript
func _on_activate() -> void:
    connect_event(EventBus.combat_started, _on_combat_started)

func _on_combat_started() -> void:
    add_flat_modifier(ModifierQuery.Type.ATTACK, 2.0)
```

### Status effect at start
```gdscript
func _on_combat_started() -> void:
    owner.add_status_effect(HasteEffect.new(2, 3))
```

### Affect all enemies
```gdscript
func _on_combat_started() -> void:
    await owner.get_tree().process_frame   # let combat finish initializing
    for unit in _find_game_board().get_all_units():
        if unit.team != owner.team:
            unit.add_status_effect(VulnerableEffect.new(50, 2))
```

---

## To make combat-END relics work (not yet implemented)

The signals exist but nothing fires them. To enable combat-end relics you'd need to:
1. Add combat-end detection (e.g. a `_check_combat_end()` in `GameBoard`, called
   from `_on_unit_died()`), counting alive players vs enemies.
2. Emit `EventBus.combat_ended(victory)` (and optionally `player_victory` /
   `player_defeat`) from there.
3. Then relics can `connect_event(EventBus.combat_ended, ...)`.

Until that's done, relics like "heal at combat end" cannot trigger.

---

## Related files
- `autoload/EventBus.gd` — combat state signals
- `GameBoard/TurnManager.gd` — emits `combat_started`
- `relics/Vajra.gd`, `relics/Anchor.gd`, `relics/BagOfMarbles.gd` — examples
- `StatusEffects/VulnerableEffect.gd` — damage-amp debuff
- `autoload/RelicManager.gd`, `relics/Relic.gd` — relic base / management
- `test_combat_start_relics.gd` (repo root) — manual test script for the three relics

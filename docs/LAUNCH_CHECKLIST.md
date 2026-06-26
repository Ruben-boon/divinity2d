# Relic ↔ Ability Tag Interaction (Archer's Focus example)

> This file was originally a one-time launch checklist for an old migration branch.
> It has been rewritten to keep only the still-accurate, useful part: how
> tag-based relic modifiers work, using **Archer's Focus** as the example.

## How it works

Relics apply modifiers through `ModifierSystem`, optionally filtered by an
ability's `tags`. **Archer's Focus** (`relics/ArchersFocus.gd` + `.tres`) adds
+1 range to any ability tagged `"ranged"`:

```gdscript
# relics/ArchersFocus.gd
func _on_activate() -> void:
    add_flat_modifier(
        ModifierQuery.Type.ABILITY_RANGE,
        1.0,
        func(ctx): return "ranged" in ctx.get("ability_tags", [])
    )
```

So an ability only benefits if its `.tres` includes the matching tag.

## Gotcha: QuickShot currently has no tags

`Abilities/Player/Ranged/QuickShot.tres` has `range = 6` but **no `tags` array**.
That means Archer's Focus will *not* boost it until you add the `"ranged"` tag:

1. Open `Abilities/Player/Ranged/QuickShot.tres` in the editor.
2. Add to the **Tags** array: `"ranged"` (and e.g. `"physical"`).
3. Save.

With the tag present and Archer's Focus equipped, QuickShot's effective range
becomes 7 (range overlay shows 7 cells).

## Quick test

Equip the relic to a player unit and verify the range:

```gdscript
var unit = get_node_or_null("GameBoard/Knight")   # any player unit
if unit:
    RelicManager.equip_relic(unit, load("res://relics/ArchersFocus.tres"))
```

## Related docs
- `docs/RELIC_SYSTEM_ENHANCEMENTS.md`
- `docs/COMBAT_START_RELICS_IMPLEMENTATION.md`
- `docs/ABILITY_SYSTEM_GUIDE.md` (ability tags)

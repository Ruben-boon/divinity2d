# Skill Icons

Canonical home for player ability icons (the `icon` field on each `Ability`
resource — see `Abilities/Ability.gd`: `@export var icon: Texture`).

## Convention

- **One PNG per ability**, named in `snake_case` after the ability
  (e.g. `shield_throw.png`, `lightning_strike.png`).
- The matching `.tres` references it by `path` + `uid`; the `uid` must match the
  one in the icon's generated `.png.import` file.
- Source art: pixel-art icon packs under `pixel_art/skill-icons/`
  (Batareya "250 WARRIOR ICONS" and "MAGE ICONS BIG PACK"). PNGs are 512×512 and
  scaled down by the UI.

## Adding / changing an ability icon

1. Copy the chosen source PNG here as `<ability_name>.png`.
2. Open the Godot editor once so it imports the texture (generates `.import` +
   the baked `.ctex`), or run a headless import:
   `Godot --headless --path . --import`.
3. In the ability's `.tres`, point its `Texture2D` ext_resource at
   `res://Abilities/SkillIcons/<name>.png` and copy the `uid` from the new
   `.png.import`. Keep the ext_resource `id` so the `icon = ExtResource("…")`
   line still resolves.

## Legacy

`Abilities/ActionBarIcons/` (240 generic PNGs) was the old icon source. As of the
`refactor/card-removal` work, **no resource references it** — all player abilities
were migrated here. It is kept only as a fallback art library; prefer this folder.

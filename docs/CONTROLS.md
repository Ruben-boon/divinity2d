# Controls & Input

Player input during a player unit's turn. Hotkeys are handled in
`UI/AbilityBar.gd` (`_unhandled_input`) and `GameBoard/GameBoard.gd`
(`_unhandled_input`); camera input lives in `GameBoard/GameCamera.gd`.

## Action bar

The action bar (`UI/AbilityBar.tscn` / `.gd`) shows the current unit's abilities,
each with a hotkey hint in the **top-right corner** of the button, plus an
always-present **Movement** button in the last slot.

| Input | Action |
|---|---|
| `1`–`9`, then `0` | Select ability in that slot (10 slots; disabled abilities ignored) |
| `R` | Movement button — cancels ability targeting, returns to movement mode |
| `Space` | End turn |
| `Esc` | Cancel ability targeting / deselect unit |
| Left click | Move to cell, or target the selected ability |

Ability slot hotkeys are assigned in slot order in `AbilityBar.show_abilities()`
(each button's number is set via `AbilityButton.set_hotkey()`); pressing a number
key calls `AbilityButton.trigger()`, which fires the ability unless the button is
disabled. The Movement button is rebuilt as the last slot each turn and emits
`movement_selected`, which `GameBoard._on_movement_selected()` handles by
cancelling any ability targeting **and** re-showing the walkable-cell overlay so
the next click moves.

**Auto-targeting:** when an ability has exactly one valid target it can cast
immediately. Gated by `GameBoard.enable_auto_targeting` (`@export`, default
**off**). Re-enable per-scene in the Inspector or flip the default in code.

## Camera (`GameCamera.gd`)

| Input | Action |
|---|---|
| Mouse wheel / pinch | Zoom in / out |
| Middle-mouse drag, two-finger pan | Pan |
| `+` / `-` | Zoom in / out |
| `0` | Reset zoom |

Godot `Camera2D` convention: **higher zoom value = more zoomed in**. The camera
starts **fully zoomed out** (`min_zoom`) at the **bottom** of the map,
horizontally centered. `min_zoom` is clamped so you can't zoom out past the
background width; position is clamped to the background bounds.

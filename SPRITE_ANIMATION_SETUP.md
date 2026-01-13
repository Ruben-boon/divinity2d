# Sprite Animation Setup Guide

This guide explains how to set up frame-based animations for units using `AnimatedSprite2D` and `SpriteFrames`.

## Overview

Units now use `AnimatedSprite2D` instead of `Sprite2D`, which allows for frame-based animations:
- **idle** - Looping idle animation
- **walk** - Looping walk/run animation
- **attack** - One-shot attack animation (returns to idle when finished)

## Setting Up SpriteFrames

### Step 1: Create a SpriteFrames Resource

1. Open `Unit.tscn` in the Godot editor
2. Select the `Sprite` node (type: AnimatedSprite2D) under `PathFollow2D`
3. In the Inspector, find the **Sprite Frames** property
4. Click **[empty]** and select **New SpriteFrames**
5. Click the newly created SpriteFrames resource to open the **SpriteFrames editor** panel at the bottom

### Step 2: Configure Sprite Sheet Import Settings

Before adding frames, you need to configure your sprite sheets for proper splitting:

1. In the **FileSystem** panel, navigate to your sprite sheet (e.g., `Units/Warrior/Warrior_Idle.png`)
2. Click the sprite sheet file
3. In the **Import** tab (top of the Inspector), configure:
   - **Horizontal**: Number of columns in the sprite sheet
   - **Vertical**: Number of rows in the sprite sheet
4. Click **Reimport**
5. Repeat for all sprite sheets (Idle, Walk/Run, Attack, etc.)

**Example Configuration:**
- `Warrior_Idle.png` - 4 columns × 1 row (4 frames)
- `Warrior_Run.png` - 8 columns × 1 row (8 frames)
- `Warrior_Attack1.png` - 6 columns × 1 row (6 frames)

### Step 3: Add Animation Tracks

In the **SpriteFrames editor** panel:

#### Add "idle" Animation

1. Click **"default"** animation name to rename it
2. Rename to **"idle"**
3. Set **FPS** (frames per second) - typically 8-12 for idle animations
4. Check **Loop** ✓
5. Click **Add frames from sprite sheet** button
6. Select your idle sprite sheet (e.g., `Warrior_Idle.png`)
7. In the dialog that appears:
   - **Horizontal**: Number of columns (e.g., 4)
   - **Vertical**: Number of rows (e.g., 1)
   - Select all frames in the grid
   - Click **Add X Frame(s)**

#### Add "walk" Animation

1. Click the **New Animation** button (➕)
2. Name it **"walk"**
3. Set **FPS** - typically 10-15 for walk/run animations
4. Check **Loop** ✓
5. Click **Add frames from sprite sheet**
6. Select your run/walk sprite sheet (e.g., `Warrior_Run.png`)
7. Configure columns/rows and select all frames
8. Click **Add X Frame(s)**

#### Add "attack" Animation

1. Click the **New Animation** button (➕)
2. Name it **"attack"**
3. Set **FPS** - typically 12-20 for attack animations (faster = snappier)
4. **Uncheck Loop** ☐ (attack should play once and stop)
5. Click **Add frames from sprite sheet**
6. Select your attack sprite sheet (e.g., `Warrior_Attack1.png`)
7. Configure columns/rows and select all frames
8. Click **Add X Frame(s)**

### Step 4: Adjust Animation Settings

For each animation, you can fine-tune:
- **FPS**: Speed of the animation
- **Loop**: Whether the animation repeats
- Frame order: Drag frames to reorder them
- Individual frame duration: Click a frame to adjust its speed multiplier

### Step 5: Save the SpriteFrames as a Resource (Optional but Recommended)

To reuse the same animations across multiple unit instances:

1. In the Inspector, click the **SpriteFrames** resource
2. Click the dropdown arrow (▼) next to the resource
3. Select **Save** or **Save As**
4. Save to `Units/[CharacterName]/[CharacterName]_SpriteFrames.tres`
5. Now you can reuse this resource by dragging it to other units' **Sprite Frames** property

## Using Different Characters

### Method 1: Per-Unit SpriteFrames (Simple)

1. Instantiate a Unit scene (Add Child Node → Unit)
2. Select the `Sprite` node (AnimatedSprite2D)
3. Create/assign a SpriteFrames resource following the steps above
4. Configure animations for that specific character

### Method 2: Reusable SpriteFrames Resources (Recommended)

1. Create a SpriteFrames resource once (e.g., `Warrior_SpriteFrames.tres`)
2. For each Unit instance:
   - In the Inspector, find **Sprite Frames** on the Sprite node
   - Drag the saved `.tres` file into the property
   - OR click **[empty]** → **Load** → Select the `.tres` file

**Benefit**: All Warrior units share the same animations, reducing memory and setup time.

## Current Unit Structure

```
Unit (Path2D) - The base unit class
├── PathFollow2D
│   ├── Shadow (Sprite2D) - Unit shadow
│   └── Sprite (AnimatedSprite2D) ← Configure animations here
└── AnimationPlayer - Handles selection highlight (separate from sprite animation)
```

## Animation Playback in Code

The Unit class automatically handles animation playback:

- **Idle**: Plays when the unit is not moving or attacking
- **Walk**: Plays during movement (started by `walk_along()`, stops when movement completes)
- **Attack**: Triggered by calling `unit.play_attack()` (returns to idle automatically)

### Manual Animation Playback

```gdscript
# Play idle animation
unit.play_idle()

# Play walk animation (usually automatic during movement)
unit.play_walk()

# Play attack animation (automatically returns to idle when finished)
unit.play_attack()
```

## Troubleshooting

### Animation Doesn't Play
- **Check**: Does the SpriteFrames resource have the animation name?
  - "idle", "walk", "attack" (lowercase, exact match)
- **Check**: Did you import the sprite sheet with correct columns/rows?
- **Check**: Is the AnimatedSprite2D's Sprite Frames property assigned?

### Animation Plays Too Fast/Slow
- Adjust the **FPS** value in the SpriteFrames editor
- Lower FPS = slower animation
- Higher FPS = faster animation

### Animation Doesn't Loop
- Check the **Loop** checkbox in the SpriteFrames editor
- Idle and walk should have Loop ✓
- Attack should have Loop ☐

### Frames Are Misaligned
- Re-import the sprite sheet with correct **Horizontal** and **Vertical** values
- Sprite sheets must be evenly divided (all frames same size)

### Unit Appears Too Small/Large
- Select the `Sprite` (AnimatedSprite2D) node
- Adjust the **Scale** property in the Inspector
- Example: `Vector2(0.5, 0.5)` for 50% size

### Attack Animation Doesn't Return to Idle
- Make sure attack animation has **Loop** unchecked
- The `play_attack()` method uses `await animation_finished` to return to idle
- If you call `play_attack()` from a function that doesn't support `await`, the unit may stay in attack pose

## Example: Setting Up a Warrior Unit

1. Create or instance a Unit scene
2. Name it "Warrior"
3. Select `PathFollow2D/Sprite` (AnimatedSprite2D)
4. Create new SpriteFrames resource
5. Add animations:
   - **idle**: `Warrior_Idle.png` (4 frames, 10 FPS, Loop ✓)
   - **walk**: `Warrior_Run.png` (8 frames, 12 FPS, Loop ✓)
   - **attack**: `Warrior_Attack1.png` (6 frames, 15 FPS, Loop ☐)
6. Adjust scale if needed (e.g., `Vector2(0.3, 0.3)`)
7. Save the SpriteFrames as `Units/Warrior/Warrior_SpriteFrames.tres`
8. Use this resource for all Warrior units

## Advanced: Multiple Attack Animations

If you have multiple attack animations (e.g., Attack1, Attack2), you can:

1. Add both to SpriteFrames as "attack1" and "attack2"
2. Modify `play_attack()` to accept an optional parameter:

```gdscript
func play_attack(attack_name: String = "attack") -> void:
	if _sprite and _sprite.sprite_frames and _sprite.sprite_frames.has_animation(attack_name):
		_sprite.play(attack_name)
		await _sprite.animation_finished
		play_idle()
```

3. Call with: `unit.play_attack("attack2")`

## Additional Notes

- The `AnimationPlayer` node is separate from `AnimatedSprite2D` and handles the "selected" highlight effect (color modulation)
- Sprite animations and selection effects work independently
- You can have different sprite animations for player and enemy teams by assigning different SpriteFrames resources

## Next Steps

- Create SpriteFrames resources for each unit type (Warrior, Archer, Lancer, Monk, Pawn)
- Test animations by running the game and moving units
- Integrate `play_attack()` calls into the combat system when attacks are executed
- Add additional animations as needed (hurt, death, special abilities, etc.)

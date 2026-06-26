# How to Assign Abilities to Enemy Units

## Step-by-Step Guide

### 1. Open Your Project in Godot

Launch Godot and open your `div22d` project.

---

### 2. Open the Main Scene

- In the **FileSystem** panel (bottom-left), navigate to `Main.tscn`
- Double-click to open it in the editor

---

### 3. Find an Enemy Unit

In the **Scene** panel (top-left), expand the scene tree:

```
Main (Node2D)
├── Background (Sprite2D)
├── GameCamera (Camera2D)
├── GameBoard (Node2D)
│   ├── TerrainLayer
│   ├── UnitOverlay
│   ├── UnitPath
│   ├── PushPullPreview
│   ├── Knight (PlayerUnit)            ← Player units
│   ├── Monk (PlayerUnit)
│   ├── E_R_Projectile (EnemyUnit)     ← "Gnoll", ranged enemy — click this one!
│   └── E_Melee (EnemyUnit)            ← "Bear", melee enemy — or this one!
├── TurnOrderUI
├── IntentTooltip
└── AbilityBar
```

**Click on an enemy unit** like `E_R_Projectile` (Gnoll) or `E_Melee` (Bear)

---

### 4. Locate the "Special Abilities" Section

With the enemy unit selected, look at the **Inspector** panel (right side).

Scroll down until you see:

```
┌─────────────────────────────────────┐
│ Inspector                           │
├─────────────────────────────────────┤
│ ...                                 │
│                                     │
│ ▼ Attack & Intent                  │
│   Attack Range: 1                   │
│   Attack Type: MELEE                │
│   Attack Damage: 2                  │
│                                     │
│ ▼ Special Abilities        ← FIND THIS
│   Abilities: Array[Ability] (size 0)│
│   Max Ability Slots: 2              │
└─────────────────────────────────────┘
```

---

### 5. Set the Abilities Array Size

Click on **"Abilities: Array[Ability] (size 0)"**

You'll see:
```
Abilities: Array[Ability]
  Size: 0    ← Click the "0" to edit
```

**Change the size** to how many abilities you want (e.g., `2` for 2 abilities)

Press **Enter**

The array will expand:
```
Abilities: Array[Ability]
  Size: 2
  [0]: <empty>
  [1]: <empty>
```

---

### 6. Assign Ability Resources

Now you need to drag the ability files into these slots.

#### Method A: Drag and Drop (Easiest)

1. In the **FileSystem** panel (bottom-left), navigate to:
   ```
   res://Abilities/Enemies/Bear/
   ```

2. You'll see these files:
   - `BearSwipe.tres`
   - `StunningRoar.tres`
   - `IntimidatingCharge.tres`
   - `EnragedStance.tres`

3. **Drag `BearSwipe.tres`** from the FileSystem panel and **drop it** on `[0]: <empty>`

4. **Drag `StunningRoar.tres`** and **drop it** on `[1]: <empty>`

Your Inspector should now show:
```
Abilities: Array[Ability]
  Size: 2
  [0]: BearSwipe (Ability)
  [1]: StunningRoar (Ability)
```

#### Method B: Using the Dropdown (Alternative)

1. Click the **dropdown arrow** next to `[0]: <empty>`
2. Select **"Load"**
3. Navigate to `res://Abilities/Enemies/Bear/`
4. Select `BearSwipe.tres`
5. Click **"Open"**
6. Repeat for `[1]: <empty>` with `StunningRoar.tres`

---

### 7. Save the Scene

Press **Ctrl+S** (or **Cmd+S** on Mac) to save `Main.tscn`

---

### 8. Run the Game!

Click the **"Play" button** (▶️) or press **F5**

---

## What to Expect in Game

### Enemy Behavior

1. **Turn 1-3:** Enemy uses basic attack (abilities on initial cooldown)
2. **Turn 4+:** Enemy evaluates abilities:
   - If **Bear Swipe** can hit 2+ players → Uses it!
   - If **Stunning Roar** can stun 2+ players → Uses it!
   - Otherwise → Moves toward players or uses basic attack
3. **After ability use:** Ability goes on cooldown (3-4 turns)
4. **Cooldown ends:** Enemy can use ability again

### Console Output

You'll see messages like:
```
[AI_Ability] Enemy1 uses Bear Swipe on (10, 8) (score: 105.0)
[AI] Enemy1 uses ability: Bear Swipe
```

---

## Ability Recommendations

### For Testing (2 slots):
- **Slot 0:** `BearSwipe.tres` - Good for hitting multiple units
- **Slot 1:** `StunningRoar.tres` - Powerful AoE stun

### For Boss Enemy (4 slots):
1. `BearSwipe.tres` - Melee AoE damage
2. `StunningRoar.tres` - AoE stun
3. `IntimidatingCharge.tres` - Gap closer + damage
4. `EnragedStance.tres` - Attack buff

### For Grunt Enemy:
- Leave `abilities` array at **size 0** - No special abilities, just basic attacks

---

## Visual Guide (What You'll Click)

```
┌──────────────────────────────────────────────────────────┐
│ Scene Panel          │ Inspector Panel                   │
├──────────────────────┼───────────────────────────────────┤
│                      │                                   │
│ GameBoard            │ ▼ Special Abilities               │
│   ├── Enemy1  ←──────┼── Abilities: Array[Ability]      │
│   │                  │      Size: 2  ← Type this         │
│   │                  │      [0]: BearSwipe ← Drag here   │
│   │                  │      [1]: StunningRoar ← And here │
│   │                  │   Max Ability Slots: 2            │
│   └── Enemy2         │                                   │
└──────────────────────┴───────────────────────────────────┘
           ▲                            ▲
      Select enemy               Assign abilities
```

---

## Available Enemy Abilities (All in `Abilities/Enemies/Bear/`)

| File | Name | Type | Cooldown | Effect |
|------|------|------|----------|--------|
| `BearSwipe.tres` | Bear Swipe | Melee AoE | 3 turns | Hits 3-tile arc, 3 damage |
| `StunningRoar.tres` | Stunning Roar | AoE Stun | 4 turns | Stuns 2-tile radius, 1 turn |
| `IntimidatingCharge.tres` | Intimidating Charge | Gap Closer | 4 turns | Charges 5 tiles, 4 damage |
| `EnragedStance.tres` | Enraged Stance | Self Buff | 5 turns | +2 attack for 3 turns |

---

## Troubleshooting

### "I don't see the Special Abilities section!"

- Make sure you selected an **EnemyUnit** (not a PlayerUnit)
- Try scrolling down in the Inspector panel
- Look for the "Special Abilities" group header

### "The abilities array is grayed out!"

- Make sure the scene is **not running** (stop playback)
- Try clicking on a different node, then back to the enemy

### "I can't find the ability files!"

- In FileSystem panel, navigate to: `res://Abilities/Enemies/Bear/`
- If the folder is missing, check that the files were created successfully
- The files should have a red document icon (`.tres` resource files)

### "The enemy doesn't use abilities in game!"

Check the console output:
- If you see `[AI_Ability]` messages → Abilities are working!
- If not, check:
  - Did you **save the scene** after assigning abilities?
  - Are abilities on **cooldown**? (Initial cooldown = cooldown_turns)
  - Are there **valid targets** in range?

---

## Quick Reference

**To add abilities:**
1. Select enemy unit
2. Find "Special Abilities" in Inspector
3. Set array size (e.g., 2)
4. Drag `.tres` files from `Abilities/Enemies/Bear/`
5. Save scene (Ctrl+S)
6. Play game (F5)

**Files location:**
```
Abilities/
└── Enemies/
    └── Bear/
        ├── BearSwipe.tres
        ├── StunningRoar.tres
        ├── IntimidatingCharge.tres
        └── EnragedStance.tres
```

Done! Your enemy will now use special abilities intelligently!

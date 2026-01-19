# Intent Color System - Visual Guide

## Color-Coded Intent System

Enemy intents now use **smart color coding** based on attack type and range, making it instantly clear what kind of threat is coming!

### 🎨 Color Meanings

| Color | Type | Range | Texture | Examples |
|-------|------|-------|---------|----------|
| 🔴 **RED** | Melee Damage | 0-1 tiles | Red striped pattern | Basic melee attack, Bear Swipe |
| 🟡 **YELLOW** | Ranged Damage | 2+ tiles | Yellow pattern | Ranged attack, Intimidating Charge |
| 🟢 **GREEN** | Self-Buff/Utility | Self (0) | Yellow pattern | Enraged Stance, healing |
| 🟣 **PURPLE** | Special/Healing | Any | Yellow pattern | Heals, unique abilities |

**Visual Distinction**: Melee attacks use a unique red diagonal stripe pattern (`danger_red.png`) to instantly differentiate them from ranged threats.

---

## Enemy Abilities - Color Examples

### Bear Abilities:

#### 🔴 **Bear Swipe** (RED)
- **Why Red?** Melee damage ability (range 1)
- **Range:** 1 tile
- **Effect:** Damages 3 cells in arc
- **Visualization:** **3 RED striped indicators** showing exact tiles hit
- **Player sees:** "Melee AoE attack - 3 tiles in danger!"
- **Opportunity Attack:** If ANY player moves out of the 3 tiles, the swipe triggers immediately!
- **Moves with Caster:** If the bear is pushed/pulled, all 3 indicators move with it (no opportunity attack)

#### 🟡 **Intimidating Charge** (YELLOW)
- **Why Yellow?** Ranged damage ability (range 5)
- **Range:** 5 tiles (line)
- **Effect:** Charges to target + damage
- **Visualization:** YELLOW indicator on target cell
- **Player sees:** "Ranged charge attack incoming!"

#### 🟢 **Enraged Stance** (GREEN)
- **Why Green?** Self-buff, no damage
- **Range:** 0 (self)
- **Effect:** +2 attack for 3 turns
- **Visualization:** GREEN indicator on Bear itself
- **Player sees:** "Enemy buffing - prepare for stronger attacks!"

#### 🟣 **Stunning Roar** (PURPLE)
- **Why Purple?** Special AoE status effect
- **Range:** 0 (self-centered AoE)
- **Effect:** Stuns all in 2-tile radius
- **Visualization:** Multiple PURPLE indicators (if damage) or special color
- **Player sees:** "Special AoE ability - get away!"

---

## Multi-Cell Visualization

### AoE Abilities Show ALL Affected Cells:

**Example: Bear Swipe**
```
     [ ]
[RED][RED][RED]  ← 3-tile arc
     [🐻]
```
All 3 cells get RED danger indicators!

**Example: Stunning Roar (radius 2)**
```
   [P][P][P]
   [P][P][P]  ← All cells in radius
   [P][🐻][P]
   [P][P][P]
   [P][P][P]
```
All cells within 2-tile radius get indicators!

---

## Basic Attack Intents (Unchanged)

| Color | Type | Description |
|-------|------|-------------|
| 🔴 **RED** | Melee | Adjacent tile attack |
| 🟡 **YELLOW** | Ranged Direct | Line-of-sight, ignores units |
| 🟥 **PINK/RED** | Ranged Projectile | Path-based, blocked by units |

---

## How It Works (Technical)

### Color Decision Logic:

```gdscript
func _get_ability_color() -> Color:
    var has_damage = (ability has DamageEffect)

    # Melee damage (range 0-1) = RED
    if has_damage and ability.range <= 1:
        return RED

    # Self-buff (range 0, no damage) = GREEN
    if ability.range == 0 and not has_damage:
        return GREEN

    # Ranged damage (range 2+) = YELLOW
    if has_damage and ability.range > 1:
        return YELLOW

    # Special/healing = PURPLE
    return PURPLE
```

### Texture Selection Logic:

```gdscript
func _get_ability_texture() -> Texture:
    var has_damage = (ability has DamageEffect)

    # Melee abilities use red striped pattern
    if has_damage and ability.range <= 1:
        return load("res://UI Elements/Cursors/danger_red.png")

    # All other abilities use yellow pattern
    return load("res://UI Elements/Cursors/danger_yellow.png")
```

### Multi-Cell Visualization:

```gdscript
func visualize():
    # Get ALL affected cells from targeting pattern
    var affected_cells = ability.targeting_pattern.get_affected_cells(...)

    # Create indicator for EACH cell
    for cell in affected_cells:
        create_indicator(cell, indicator_color)
```

---

## Player Strategy Guide

### 🔴 RED Intent (Melee):
- **Threat:** High damage, close range
- **Counter:** Move away (2+ tiles) - **WARNING: Triggers opportunity attack!**
- **Multiple reds?** AoE melee (like Bear Swipe) - moving from ANY red tile triggers the attack!
- **Strategy:** Consider tanking the hit vs taking opportunity attack damage
- **Forced Movement:** Being pushed/pulled does NOT trigger opportunity attacks

### 🟡 YELLOW Intent (Ranged):
- **Threat:** Long-range damage
- **Counter:** Line-of-sight blocking, tank unit intercept
- **Watch for:** Charges/teleports

### 🟢 GREEN Intent (Buff):
- **Threat:** Enemy getting stronger
- **Counter:** Interrupt if possible, prepare for enhanced attacks
- **Priority:** Focus-fire buffed enemy

### 🟣 PURPLE Intent (Special):
- **Threat:** Unique effects (stun, heal, etc.)
- **Counter:** Depends on ability - check affected cells
- **Multiple purples?** Large AoE - reposition team

---

## Examples in Practice

### Scenario 1: Bear Swipe Warning
```
Turn 1:
  [Knight] [Monk] [Wizard]
       ↓
  [RED] [RED] [RED]  ← Bear Swipe intent!
       [🐻]

Player response:
  - Monk moves away (only 1 unit in arc now)
  - Knight prepares to tank reduced damage
  - Wizard stays safe
```

### Scenario 2: Enraged Stance
```
Turn 1:
  [🐻 - GREEN] ← Self-buff intent

Player response:
  - "Bear will get +2 attack next turn"
  - Focus fire on Bear before buff activates
  - Or prepare defensive abilities
```

### Scenario 3: Stunning Roar
```
Turn 1:
  [P][P][P]
  [P][🐻][P]  ← All cells marked
  [Knight][Monk][P]

Player response:
  - Knight and Monk both move out of radius
  - Avoid getting stunned
  - Reposition for counter-attack
```

---

## Melee Ability Mechanics (Into the Breach Style)

### Opportunity Attacks
Melee abilities (range 0-1) behave like basic melee attacks:
- **Trigger when target moves:** If a player voluntarily moves out of ANY threatened tile, the ability executes immediately
- **Example - Bear Swipe:** Shows 3 red tiles. If ANY player on those tiles moves, the swipe triggers as an opportunity attack
- **AoE Coverage:** The more tiles an ability covers, the harder it is to escape without triggering it

### Intent Movement (When Caster is Pushed/Pulled)
When an enemy with a melee ability intent is forcibly moved:
- **All indicators move with the caster** to maintain relative positions
- **No opportunity attack** - forced movement doesn't trigger abilities
- **Example:** Bear has swipe intent showing tiles (5,6,7). Bear is pushed from (10,10) to (11,10). Swipe indicators move to (6,6,7)

### Voluntary vs Forced Movement
| Movement Type | Triggers Opportunity Attack? | Intent Behavior |
|---------------|------------------------------|-----------------|
| **Voluntary** (player walks) | ✅ YES - Triggers if leaving red tile | Intent stays in place |
| **Forced** (pushed/pulled) | ❌ NO - Does not trigger | Intent moves with caster |

### Strategic Implications
```
Scenario: Bear Swipe showing red on tiles where 2 players stand

Option 1: Stay and tank
- Take full swipe damage on bear's turn
- Both players survive initial hit

Option 2: Move away
- Triggers opportunity attack IMMEDIATELY
- Only affects player who moved
- Other player still threatened next turn

Best Strategy:
- Move tankier units first (absorb opportunity attack)
- Leave fragile units in place to tank original hit
- Or use forced movement abilities to reposition without triggering
```

---

## Benefits

✅ **Instant Recognition** - Color tells you threat type at a glance
✅ **Clear AoE** - See exact tiles in danger
✅ **Strategic Depth** - React differently to melee vs ranged vs buffs
✅ **Fair Play** - Always know what's coming
✅ **Consistent** - Same colors for similar threats

---

## Summary

| Intent Color | What It Means | What To Do |
|--------------|---------------|------------|
| 🔴 RED | Melee damage incoming | Move away |
| 🟡 YELLOW | Ranged damage incoming | Block line of sight |
| 🟢 GREEN | Enemy buffing | Interrupt or prepare |
| 🟣 PURPLE | Special ability | Check affected area |

**Multiple indicators = AoE attack - spread out!**

Now you can react appropriately to every enemy threat! 🛡️

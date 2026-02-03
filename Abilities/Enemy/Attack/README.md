# Telegraphed Enemy Attacks

## Overview

These abilities use the **Intent System** with **Opportunity Attacks**. They telegraph what the enemy will do next turn, giving players a chance to react.

---

## Key Features

✅ **Telegraphed** - Shows red intent indicator at end of enemy turn
✅ **Opportunity Attacks** - Triggers if player moves out of threatened tile
✅ **High Priority** - AI prefers these over basic attacks
✅ **Cooldown-based** - Prevents spam

---

## Available Abilities

### 📍 Melee Abilities (Adjacent Range)

### 1. **Heavy Strike** (`HeavyStrike.tres`)
- **Damage**: 1.5x attack (15 base + scaling)
- **Range**: Melee (1 cell)
- **Cooldown**: 2 turns
- **AI Priority**: 70 (High)
- **Use Case**: Single-target burst damage

### 2. **Cleave** (`Cleave.tres`)
- **Damage**: 1.2x attack (12 base + scaling)
- **Range**: Melee (1 cell)
- **AoE**: 1 cell radius (hits adjacent targets)
- **Cooldown**: 3 turns
- **AI Priority**: 80 (Very High)
- **Use Case**: Multi-target damage when players cluster

### 3. **Stunning Blow** (`StunningBlow.tres`)
- **Damage**: 1.0x attack (10 base + scaling)
- **Range**: Melee (1 cell)
- **Effect**: Stun for 1 turn
- **Cooldown**: 4 turns
- **AI Priority**: 85 (Highest)
- **Use Case**: Control/disable dangerous targets

### 🏹 Ranged Projectile Abilities (Line of Fire)

### 4. **Power Shot** (`PowerShot.tres`)
- **Damage**: 1.8x attack (18 base + scaling)
- **Range**: 2-6 cells
- **Cooldown**: 3 turns
- **AI Priority**: 75 (High)
- **Projectile**: Piercing arrow
- **Use Case**: Medium-range burst damage

### 5. **Sniper Shot** (`SniperShot.tres`)
- **Damage**: 2.0x attack (25 base + scaling)
- **Range**: 3-8 cells (requires distance!)
- **Cooldown**: 4 turns
- **AI Priority**: 80 (Very High)
- **Projectile**: High-velocity arrow
- **Use Case**: Long-range devastating damage

### 6. **Pinning Shot** (`PinningShot.tres`)
- **Damage**: 1.2x attack (12 base + scaling)
- **Range**: 2-5 cells
- **Effect**: Root for 2 turns
- **Cooldown**: 5 turns
- **AI Priority**: 85 (Highest)
- **Projectile**: Pinning arrow
- **Use Case**: Control/lockdown dangerous targets

---

## How Opportunity Attacks Work

### Trigger Conditions:

**For Melee Intents (Heavy Strike, Cleave, Stunning Blow):**
- ✅ Triggers when player **moves OUT of the targeted cell**
- ✅ Works even if player moves to another adjacent cell
- ❌ Does NOT trigger if player is stealthed

**For Ranged Projectile Intents (Power Shot, Sniper Shot, Pinning Shot):**
- ✅ Triggers when player **moves THROUGH any cell in the projectile path**
- ✅ Shows projectile path as red line on the ground
- ✅ Even moving parallel through the line triggers it
- ❌ Does NOT trigger if player is stealthed

### Example Flow (Melee):
```
Turn 1 (Enemy):
  - Enemy ends turn next to player at (5, 5)
  - Creates intent: "Heavy Strike at (5, 5)"
  - Red indicator appears

Turn 2 (Player):
  - Player at (5, 5) decides to move away
  - Player moves from (5, 5) → (5, 6)
  - ⚡ OPPORTUNITY ATTACK TRIGGERS!
  - Enemy immediately attacks (5, 5) before movement completes
  - Intent is marked as executed
  - Player takes damage, then finishes movement

Turn 2 (Enemy):
  - Intent already executed (via opportunity attack)
  - Enemy skips intent execution
  - Uses new AI to decide next action
```

### Example Flow (Ranged Projectile):
```
Turn 1 (Enemy Archer at 10, 5):
  - Archer ends turn with line of sight to player at (5, 5)
  - Creates intent: "Power Shot at (5, 5)"
  - Red projectile path appears: (9,5) → (8,5) → (7,5) → (6,5) → (5,5)
  - Shows damage indicator at target

Turn 2 (Player at 3, 5):
  - Player decides to move from (3, 5) → (3, 6)
  - Movement path crosses (7, 5) - the projectile path!
  - ⚡ OPPORTUNITY ATTACK TRIGGERS!
  - Archer fires arrow immediately at (5, 5)
  - First unit in path takes damage
  - Intent is marked as executed
  - Player completes movement

Turn 2 (Enemy Archer):
  - Intent already executed (via opportunity attack)
  - Archer skips intent execution
  - Uses new AI to decide next action
```

**Visual Difference:**
- **Melee Intent**: Red circle/indicator on single tile
- **Projectile Intent**: Red line showing entire projectile path
- **Danger Tiles**: During player movement preview, threatened tiles show warning

---

## How to Assign to Enemies

### Method 1: In Editor (Inspector)

1. Select an `EnemyUnit` node
2. In Inspector → **Special Abilities**
3. Increase **Abilities** array size
4. Assign one of these `.tres` files
5. Done! Enemy will use it automatically

### Method 2: In Code (Enemy Script)

```gdscript
extends EnemyUnit

func _ready():
    super._ready()

    # Add telegraphed ability
    var heavy_strike = load("res://Abilities/Enemy/Attack/HeavyStrike.tres")
    abilities.append(heavy_strike)

    # Set high priority (will prefer over basic attack)
    set_ability_priority(0, 70)

    # Add condition: only use if cooldown ready
    var cooldown_check = CooldownReadyCondition.new()
    cooldown_check.ability_index = 0
    add_ability_condition(0, cooldown_check)
```

### Method 3: Full Configuration

```gdscript
extends EnemyUnit

func _ready():
    super._ready()

    # Configure movement pattern
    movement_pattern = load("res://AI/MovementPatterns/ChasePattern.tres")

    # Add multiple abilities
    abilities = [
        load("res://Abilities/Enemy/Attack/HeavyStrike.tres"),
        load("res://Abilities/Enemy/Attack/Cleave.tres")
    ]

    # Re-initialize configs after changing abilities
    _initialize_ability_configs()

    # Set priorities
    set_ability_priority(0, 70)  # Heavy Strike
    set_ability_priority(1, 80)  # Cleave

    # Cleave condition: only use if can hit 2+ targets
    var multi_target = TargetCountCondition.new()
    multi_target.min_targets = 2
    add_ability_condition(1, multi_target)

    # Basic attack priority (fallback)
    set_basic_attack_priority(50)
```

---

## AI Decision Flow

With a telegraphed ability assigned:

```
PRIORITY ORDER (high → low):
1. Stunning Blow (85) - if off cooldown
2. Cleave (80) - if off cooldown AND can hit 2+ targets
3. Heavy Strike (70) - if off cooldown
4. Basic Attack (50) - always available

TURN EXECUTION:
1. Check Stunning Blow
   - Is it off cooldown? YES
   - Is target in range? NO
   - Can reach with movement? NO
   → Skip, try next

2. Check Heavy Strike
   - Is it off cooldown? YES
   - Is target in range? NO
   - Can reach with movement? YES
   → Move + Use Heavy Strike (costs 2 actions)

3. Turn ends
   → Create intent for next turn (Heavy Strike will be on cooldown)
   → Show red indicator
```

---

## Visual Feedback

### Intent Indicators:

- **Red Arrow** - Points at targeted cell
- **Damage Number** - Shows estimated damage
- **AoE Highlight** - Shows affected cells (for Cleave)

### Opportunity Attack Feedback:

- **Danger Tiles** - Yellow/orange warning on threatened cells during movement preview
- **Interrupt Animation** - Enemy plays attack animation immediately
- **Damage Numbers** - Shows damage before movement completes

---

## Balancing Tips

### Damage Values:
- **Basic Attack**: 1.0x multiplier (always available)
- **Heavy Strike**: 1.5x multiplier (high damage, telegraphed)
- **Cleave**: 1.2x multiplier (AoE, telegraphed)
- **Stunning Blow**: 1.0x multiplier (CC is the power)

### Cooldowns:
- **2 turns** - Frequent use (Heavy Strike)
- **3 turns** - Moderate use (Cleave)
- **4+ turns** - Rare/powerful (Stunning Blow)

### AI Priorities:
- **50-60** - Basic/common abilities
- **70-80** - Strong abilities
- **85-90** - Elite/boss abilities
- **95+** - Emergency/desperation moves

---

## Creating Custom Telegraphed Abilities

To create your own telegraphed melee ability:

1. **Copy an existing `.tres` file** (e.g., HeavyStrike.tres)
2. **Rename it** (e.g., `VenomStrike.tres`)
3. **Edit in Godot Inspector**:
   - Change `ability_name`
   - Change `description`
   - Adjust `base_damage` in DamageEffect
   - Add status effects (optional)
   - Set `execution_type = 1` (MOVEMENT_REPLACEMENT) ← **CRITICAL!**
4. **Set AI priority** (70-90)
5. **Assign to enemy** in editor

**Key Requirements:**
- ✅ `execution_type = 1` (MOVEMENT_REPLACEMENT)
- ✅ `range = 1` (melee)
- ✅ `ai_priority >= 70` (higher than basic attack)
- ✅ `cooldown_turns >= 2` (prevent spam)

---

## Testing

1. **Add ability to enemy** in Main.tscn
2. **Run game**
3. **Check console output**:
   ```
   [NewAI] Gnoll shows intent at (5, 5)
   [IntentManager] Registered intent for Gnoll targeting (5, 5)
   ```
4. **See red indicator** on target tile
5. **Move player out of tile** → Should trigger opportunity attack
6. **Enemy turn starts** → Should skip intent execution (already done)

---

## Troubleshooting

**Intent doesn't show?**
- Check `execution_type = 1` (not 0!)
- Check cooldown is ready
- Check enemy has target in range

**Opportunity attack doesn't trigger?**
- Check player is moving OUT of targeted cell
- Check player is not stealthed
- Check intent is still active

**Enemy uses basic attack instead?**
- Check AI priority (should be > 50)
- Check cooldown ready
- Check conditions pass

---

## Examples in Action

### Melee Bruiser (Heavy Hitter)
```gdscript
# Gnoll.gd
extends EnemyUnit

func _ready():
    super._ready()
    movement_pattern = load("res://AI/MovementPatterns/ChasePattern.tres")
    abilities = [load("res://Abilities/Enemy/Attack/HeavyStrike.tres")]
    _initialize_ability_configs()
    set_ability_priority(0, 75)
    set_basic_attack_priority(50)
```

### Elite Tank (Control + AoE)
```gdscript
# TrollChampion.gd
extends EnemyUnit

func _ready():
    super._ready()
    movement_pattern = load("res://AI/MovementPatterns/ChasePattern.tres")
    abilities = [
        load("res://Abilities/Enemy/Attack/StunningBlow.tres"),
        load("res://Abilities/Enemy/Attack/Cleave.tres")
    ]
    _initialize_ability_configs()
    set_ability_priority(0, 90)  # Stun is top priority
    set_ability_priority(1, 75)  # Cleave is secondary
    set_basic_attack_priority(50)

    # Cleave condition: only if 2+ targets
    var multi = TargetCountCondition.new()
    multi.min_targets = 2
    add_ability_condition(1, multi)
```

---

### Ranged Sniper (Long Distance Control)
```gdscript
# SkeletonArcher.gd
extends EnemyUnit

func _ready():
    super._ready()

    # Ranged projectile pattern: Medium range, avoid melee
    movement_pattern = load("res://AI/MovementPatterns/MediumProjectilePattern.tres")

    # Telegraphed abilities
    abilities = [
        load("res://Abilities/Enemy/Attack/SniperShot.tres"),
        load("res://Abilities/Enemy/Attack/PinningShot.tres")
    ]
    _initialize_ability_configs()

    # Priorities
    set_ability_priority(0, 80)  # Sniper Shot
    set_ability_priority(1, 85)  # Pinning Shot (higher)

    # Pinning condition: only if target HP > 50%
    var hp_check = HealthThresholdCondition.new()
    hp_check.health_percent = 0.5
    hp_check.below_threshold = false
    add_ability_condition(1, hp_check)

    # Basic attack priority (instant, no telegraph)
    set_basic_attack_priority(50)
```

### Balanced Archer (Mixed Tactics)
```gdscript
# Gnoll.gd (ranged variant)
extends EnemyUnit

func _ready():
    super._ready()
    movement_pattern = load("res://AI/MovementPatterns/MediumProjectilePattern.tres")
    abilities = [load("res://Abilities/Enemy/Attack/PowerShot.tres")]
    _initialize_ability_configs()
    set_ability_priority(0, 75)
    set_basic_attack_priority(50)

    # Action budget: 2 (can move + power shot, or basic attack twice)
    action_budget = 2
```

---

## Summary

✅ **6 telegraphed abilities created** (3 melee + 3 ranged)
✅ **Integrated with Intent System**
✅ **Opportunity attacks work automatically**
✅ **AI prioritizes them over basic attacks**
✅ **Fully compatible with new AI system**
✅ **Two different opportunity attack mechanics:**
   - Melee: Triggers when leaving targeted tile
   - Ranged: Triggers when crossing projectile path

**Ready to use!** Just assign to enemies in the editor. 🎮

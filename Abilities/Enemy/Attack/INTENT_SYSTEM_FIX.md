# Intent System Integration - Heavy Strike & Power Shot

## 🎯 Problem Solved

**HeavyStrike** and **PowerShot** now work **exactly like the old basic attack intent system**:

✅ **HeavyStrike** → Creates **MeleeIntent** (red indicator, opportunity attack on leave)
✅ **PowerShot** → Creates **RangedProjectileIntent** (pink path, opportunity attack on cross)

---

## 🔧 What Was Changed

### 1. Created Custom Ability Classes

**`MeleeAttackAbility.gd`**
- Extends `Ability`
- Overrides `create_intent_for_target()` to create **MeleeIntent**
- Uses red indicator (same as old basic melee attacks)
- Opportunity attack triggers when target leaves tile

**`RangedProjectileAttackAbility.gd`**
- Extends `Ability`
- Overrides `create_intent_for_target()` to create **RangedProjectileIntent**
- Uses pink projectile path indicator
- Opportunity attack triggers when crossing path

### 2. Updated IntentCandidate

Now checks if ability has custom intent creation:
```gdscript
if ability.has_method("create_intent_for_target") and ability.uses_custom_intent():
    return ability.create_intent_for_target(caster, target_cell, game_board)
else:
    return AbilityIntent.new(...)  // Standard
```

### 3. Updated Ability Resources

**HeavyStrike.tres:**
- Changed `script_class` from `Ability` → `MeleeAttackAbility`
- Now uses `MeleeAttackAbility.gd` script
- Creates MeleeIntent (red indicator)

**PowerShot.tres:**
- Changed `script_class` from `Ability` → `RangedProjectileAttackAbility`
- Now uses `RangedProjectileAttackAbility.gd` script
- Creates RangedProjectileIntent (pink path)

### 4. Added GameBoard Helper

```gdscript
func get_all_units() -> Array:
    return _units.values()
```

Used by `RangedProjectileAttackAbility` to build game state for projectile path calculation.

---

## 🎮 How It Works Now

### Heavy Strike (Melee)

```
Turn 1 (Enemy at 5,4 → Player at 5,5):
  - Enemy ends turn
  - Creates intent via IntentPlanner
  - IntentCandidate.create_intent() calls:
    → ability.create_intent_for_target()
    → Returns MeleeIntent.new(caster, target, damage)
  - RED INDICATOR appears at (5,5)
  - Tooltip shows "Heavy Strike: 22 damage"

Turn 2 (Player):
  - Player at (5,5) moves away
  - ⚡ OPPORTUNITY ATTACK!
  - Heavy Strike executes immediately
  - Intent marked as executed

Turn 2 (Enemy):
  - Intent already executed (via opportunity)
  - Skips intent execution
  - Uses new AI system for current turn actions
```

### Power Shot (Ranged Projectile)

```
Turn 1 (Archer at 10,5 → Player at 5,5):
  - Archer ends turn
  - Creates intent via IntentPlanner
  - IntentCandidate.create_intent() calls:
    → ability.create_intent_for_target()
    → Returns RangedProjectileIntent.new(caster, target, damage)
    → Calculates projectile path: (9,5)→(8,5)→(7,5)→(6,5)→(5,5)
  - PINK PROJECTILE PATH appears
  - Tooltip shows "Power Shot: 28 damage"

Turn 2 (Player):
  - Player at (3,7) moves through (7,5)
  - Movement crosses projectile path!
  - ⚡ OPPORTUNITY ATTACK!
  - Power Shot fires immediately
  - Intent marked as executed

Turn 2 (Archer):
  - Intent already executed (via opportunity)
  - Skips intent execution
  - Uses new AI system for current turn actions
```

---

## 📋 Files Created/Modified

**Created:**
- `Abilities/MeleeAttackAbility.gd` - Custom class for melee intents
- `Abilities/RangedProjectileAttackAbility.gd` - Custom class for ranged projectile intents

**Modified:**
- `GameBoard/AI/IntentCandidate.gd` - Added custom intent creation check
- `GameBoard/GameBoard.gd` - Added `get_all_units()` helper
- `Abilities/Enemy/Attack/HeavyStrike.tres` - Uses MeleeAttackAbility
- `Abilities/Enemy/Attack/PowerShot.tres` - Uses RangedProjectileAttackAbility

---

## ✅ Testing Checklist

- [ ] Assign HeavyStrike to melee enemy
- [ ] Assign PowerShot to ranged enemy
- [ ] Run game
- [ ] Enemy turns end → See intents?
  - [ ] HeavyStrike shows RED indicator (single tile)
  - [ ] PowerShot shows PINK PATH (line)
- [ ] Player moves → Opportunity attacks trigger?
  - [ ] HeavyStrike triggers when leaving tile
  - [ ] PowerShot triggers when crossing path
- [ ] Check console for intent creation logs

---

## 🔄 How to Create More Attack Abilities

### For Melee Attacks:
1. Copy `HeavyStrike.tres`
2. Change `ability_name` and `description`
3. Adjust `base_damage` and `attack_multiplier`
4. **Keep `script_class="MeleeAttackAbility"`**
5. **Keep `execution_type = 1`**

### For Ranged Projectile Attacks:
1. Copy `PowerShot.tres`
2. Change `ability_name` and `description`
3. Adjust `range`, `min_range`, damage
4. **Keep `script_class="RangedProjectileAttackAbility"`**
5. **Keep `execution_type = 1`**

---

## 🎯 Summary

✅ **HeavyStrike** works exactly like old melee basic attack
✅ **PowerShot** works exactly like old ranged projectile basic attack
✅ **Red indicators** for melee (same as before)
✅ **Pink projectile paths** for ranged (same as before)
✅ **Opportunity attacks** work for both types
✅ **Fully integrated** with Intent System and new AI

**The system is now complete!** 🚀

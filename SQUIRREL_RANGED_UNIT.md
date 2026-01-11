# Squirrel - Ranged Attacker

**Date**: January 11, 2026
**Status**: ✅ COMPLETE

---

## Summary

Squirrel is now a **ranged attacker** with 4-tile attack range, making him the first ranged unit in the game!

---

## Changes Made

### File: `Main.tscn`

**Before (Melee)**:
```gdscript
[node name="Squirrel"]
unit_name = "Squirrel"
speed = 3
max_health = 60
attack = 6
defense = 3
accuracy = 88
evasion = 15
crit_chance = 18
# attack_range = 1 (default, melee)
move_range = 5
```

**After (Ranged)**:
```gdscript
[node name="Squirrel"]
unit_name = "Squirrel"
speed = 3
max_health = 60
attack = 8          ← Increased from 6
defense = 3
accuracy = 95       ← Increased from 88
evasion = 15
crit_chance = 25    ← Increased from 18
attack_range = 4    ← NEW! Ranged attacker
move_range = 5
```

---

## Stat Changes Explained

### Attack Range: 1 → 4
- **Before**: Melee (adjacent tiles only)
- **After**: Can attack up to 4 tiles away
- **Impact**: Squirrel can now attack from safety!

### Attack: 6 → 8
- **Reason**: Ranged units typically have better aim/positioning
- **Damage**: Now deals `(8 × 2) - enemy_defense`
- **Example**: vs Enemy (10 def) = `16 - 10 = 6 damage` (was 2 damage)

### Accuracy: 88% → 95%
- **Reason**: Ranged attackers need better aim
- **Impact**: Almost never misses (when hit/miss system is re-enabled)
- **Thematic**: Squirrels are precise and nimble

### Crit Chance: 18% → 25%
- **Reason**: Ranged headshots/weak spots
- **Impact**: 1 in 4 attacks will crit
- **Synergy**: High crit chance compensates for low HP

---

## Unit Role & Strategy

### Squirrel's Role: **Ranged DPS**

**Strengths**:
- ✅ Attack from safety (4 tile range)
- ✅ High mobility (5 move range)
- ✅ High crit chance (25%)
- ✅ High accuracy (95%)
- ✅ Can kite enemies

**Weaknesses**:
- ❌ Low HP (60)
- ❌ Low defense (3)
- ❌ Dies quickly in melee
- ❌ Low speed (3) - acts late in turn order

**Playstyle**:
- Stay at max range (4 tiles away from enemies)
- Use movement to maintain distance
- Target low-HP enemies for finishers
- Position behind melee allies (Cat/Bear)

---

## Tactical Comparison

### Unit Archetypes

| Unit | Role | Range | HP | Attack | Defense | Mobility |
|------|------|-------|----|----|---------|----------|
| **Squirrel** | **Ranged DPS** | **4** | 60 | 8 | 3 | 5 |
| Cat | Melee Assassin | 1 | 80 | 8 | 4 | 8 |
| Bear | Tank | 1 | 120 | 12 | 8 | 3 |
| Enemy1 | Melee Bruiser | 1 | 150 | 14 | 10 | 4 |
| Enemy2 | Melee Bruiser | 1 | 150 | 14 | 10 | 4 |

**Team Composition**:
- **Frontline**: Bear (tank) + Cat (assassin)
- **Backline**: Squirrel (ranged DPS)

---

## Gameplay Example

### Before (Melee Squirrel)

```
Round 1:
Squirrel's turn → Move closer to enemy
Round 2:
Squirrel's turn → Move adjacent to enemy
Round 3:
Squirrel's turn → Attack enemy (melee)
Enemy's turn → Counter-attack Squirrel (dies quickly)
```

**Problem**: Squirrel is too fragile for melee combat.

---

### After (Ranged Squirrel)

```
Round 1:
Squirrel's turn → Move to safe position (4 tiles from enemy)
Squirrel attacks → Deals 6 damage from range!
Enemy's turn → Can't reach Squirrel (out of range)

Round 2:
Enemy moves closer
Squirrel's turn → Kite backwards, attack again!
Squirrel attacks → Critical hit! 9 damage!

Round 3:
Enemy finally reaches Squirrel
Cat/Bear intercept → Protect Squirrel
Squirrel's turn → Move behind allies, keep attacking
```

**Success**: Squirrel provides sustained ranged DPS while staying safe.

---

## Range Visualization

### Squirrel's Attack Range

```
. . . . . . .
. . E . . . .    E = Enemy
. . 4 . . . .    S = Squirrel (position)
. 4 3 4 . . .    4 = Can attack from here
. . 4 . . . .    3 = Preferred position
. . . S . . .    (3 tiles = safer)
. . . . . . .
```

**Strategy**: Position Squirrel 3-4 tiles away from enemies to attack safely while staying out of melee range.

---

## Combat Formulas

### Damage Output

**vs Enemy (10 defense)**:
- Normal hit: `(8 × 2) - 10 = 6 damage`
- Critical hit: `6 × 1.5 = 9 damage`
- Crit rate: 25% (every 4th attack on average)

**Average Damage per Attack**:
- `(6 × 0.75) + (9 × 0.25) = 4.5 + 2.25 = 6.75 damage`

**Comparison to Melee Squirrel (old)**:
- Normal hit: `(6 × 2) - 10 = 2 damage`
- Critical hit: `2 × 1.5 = 3 damage`
- Avg damage: `2.25 damage`

**Improvement**: 3x more damage output!

---

## Synergies

### With Cat (Fast Melee)
- Cat engages enemies → Squirrel attacks from behind
- Cat flanks → Squirrel provides covering fire
- High mobility team → Kiting tactics

### With Bear (Tank)
- Bear holds frontline → Squirrel attacks over Bear
- Bear takes aggro → Squirrel free to attack
- Bear protects Squirrel → Squirrel stays alive longer

---

## AI Behavior

### Enemy AI vs Ranged Units

Currently, enemies will:
1. Check if Squirrel is in range (1 tile for melee enemies)
2. If not → Move toward Squirrel
3. If yes → Attack Squirrel

**Result**: Enemies will chase Squirrel, but he can kite them.

**Future Enhancement**: Could add AI priority for ranged units (target them first).

---

## Testing

### Test Scenarios

1. **Range Check**
   - Position Squirrel 4 tiles from enemy
   - Squirrel's turn → Should see "Can attack: Enemy1"
   - Click enemy → Attack executes from range ✓

2. **Out of Range**
   - Position Squirrel 5 tiles from enemy
   - Squirrel's turn → "Out of attack range!" ✓

3. **Kiting**
   - Enemy moves toward Squirrel
   - Squirrel moves backwards + attacks
   - Maintains distance ✓

4. **Damage Output**
   - Squirrel attacks Enemy (10 def)
   - Deals 6 damage (normal) or 9 damage (crit) ✓

---

## Future Enhancements

### Visual Indicators

**Range Circle**:
Show Squirrel's 4-tile attack range as a circle/diamond overlay.

**Line of Sight**:
Add line-of-sight checking (can't shoot through walls).

**Projectile Animation**:
Show arrow/projectile traveling from Squirrel to target.

---

### Balance Considerations

**If Squirrel feels too weak**:
- Increase attack: 8 → 10
- Increase HP: 60 → 70
- Increase crit: 25% → 30%

**If Squirrel feels too strong**:
- Decrease range: 4 → 3
- Decrease crit: 25% → 20%
- Decrease accuracy: 95% → 90%

---

### Additional Ranged Units

Consider adding more ranged archetypes:
- **Archer**: Long range (5 tiles), low damage
- **Mage**: Medium range (3 tiles), AoE attacks
- **Gunner**: Short range (2 tiles), high damage

---

## Files Modified

- **Main.tscn**: Updated Squirrel's combat stats and added `attack_range = 4`

---

## Summary

**Squirrel is now the party's ranged DPS!**

**Key Stats**:
- 🎯 Attack Range: **4 tiles** (longest in party)
- ⚡ Crit Chance: **25%** (highest in party)
- 🎯 Accuracy: **95%** (most accurate in party)
- 💨 Movement: **5 tiles** (high mobility)

**Playstyle**: Position safely at range, attack from distance, kite enemies, rely on allies to protect frontline.

---

**Status**: ✅ Complete
**Tested**: Ready for testing
**Balance**: Good starting point (can adjust if needed)
**Impact**: Adds tactical depth - ranged vs melee positioning

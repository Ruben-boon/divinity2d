# Telegraphed Abilities - Quick Start

## 🎯 What You Got

**6 new telegraphed abilities** with opportunity attacks:

### 📍 Melee (Adjacent)
1. **Heavy Strike** - 1.5x damage, cooldown 2
2. **Cleave** - 1.2x AoE damage, cooldown 3
3. **Stunning Blow** - Stun + damage, cooldown 4

### 🏹 Ranged Projectile (2-8 cells)
4. **Power Shot** - 1.8x damage, range 2-6, cooldown 3
5. **Sniper Shot** - 2.0x damage, range 3-8, cooldown 4
6. **Pinning Shot** - Root + damage, range 2-5, cooldown 5

---

## ⚡ Quick Setup (1 Minute)

### Melee Enemy (e.g., Gnoll)
```gdscript
# In Godot Editor:
1. Select Gnoll node
2. Inspector → Special Abilities → Add Element
3. Assign: HeavyStrike.tres
4. Done!

# Enemy will now:
- Use Heavy Strike when off cooldown (priority 70)
- Fall back to basic attack (priority 50)
- Show red intent indicator
- Trigger opportunity attack if player leaves
```

### Ranged Enemy (e.g., Skeleton Archer)
```gdscript
# In Godot Editor:
1. Select Archer node
2. Set Attack Type → RANGED_PROJECTILE
3. Inspector → Special Abilities → Add Element
4. Assign: PowerShot.tres
5. Done!

# Enemy will now:
- Auto-assign MediumProjectilePattern (keeps distance)
- Use Power Shot when off cooldown (priority 75)
- Fall back to basic attack (priority 50)
- Show red projectile path
- Trigger opportunity attack if player crosses path
```

---

## 🎮 How It Works In-Game

### Turn Flow:
```
1. Enemy Turn Ends
   → Creates intent (red indicator)
   → Telegraphs attack for next turn

2. Player Turn
   → Sees red indicator/path
   → Can react:
      - Move away (trigger opportunity attack NOW)
      - Stay and tank the hit
      - Use abilities to counter

3. Enemy Turn Starts
   → Executes intent (if not triggered)
   → Damage resolves
   → Creates new intent for next turn
```

### Opportunity Attack:
**Melee**: Move OUT of targeted cell → ⚡ Attack!
**Ranged**: Move THROUGH projectile path → ⚡ Attack!

---

## 🔧 Customization

### Change Damage:
1. Open `.tres` file in Godot
2. Find `DamageEffect` sub-resource
3. Edit `base_damage` and `attack_multiplier`

### Change Cooldown:
1. Open `.tres` file
2. Edit `cooldown_turns` value

### Change AI Priority:
1. Open `.tres` file
2. Edit `ai_priority` value (50-90)
   - Higher = AI prefers this ability

---

## 📋 Files Created

```
Abilities/Enemy/Attack/
├── HeavyStrike.tres       # Melee burst
├── Cleave.tres            # Melee AoE
├── StunningBlow.tres      # Melee CC
├── PowerShot.tres         # Ranged burst
├── SniperShot.tres        # Long-range burst
├── PinningShot.tres       # Ranged CC
├── README.md              # Full documentation
└── QUICK_START.md         # This file
```

---

## ✅ Checklist

After assigning abilities:
- [ ] Run game
- [ ] Enemy turn ends → See red indicator?
- [ ] Player moves → Opportunity attack triggers?
- [ ] Enemy turn starts → Intent executes?
- [ ] Check console logs for AI decisions

---

## 🐛 Troubleshooting

**No intent shows?**
- Check `execution_type = 1` in `.tres` file
- Check cooldown is ready

**Opportunity attack doesn't trigger?**
- Melee: Must move OUT of targeted cell
- Ranged: Must cross projectile path

**AI doesn't use ability?**
- Check `ai_priority > 50` (basic attack)
- Check target is in range

---

## 🚀 Next Steps

1. **Test with current enemies** (assign in editor)
2. **Adjust damage/cooldowns** to your liking
3. **Create custom abilities** (copy & edit `.tres` files)
4. **Mix and match** on different enemy types

**Need help?** See `README.md` for full documentation!

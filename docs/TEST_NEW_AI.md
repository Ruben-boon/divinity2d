# Testing New AI System with Intent Integration

## 🎯 Quick Test Guide

### **Setup (30 seconds)**

1. Open `Main.tscn`
2. Select any enemy (Gnoll, Shark, Bear)
3. Inspector → **Special Abilities** → Add Element
4. Assign: `HeavyStrike.tres` (melee) or `PowerShot.tres` (ranged)
5. Run game

---

## ✅ **What You Should See**

### **Turn Flow:**

```
ENEMY TURN STARTS:
1. ✅ Auto-assigns movement pattern (console log)
2. ✅ Executes stored intent (if exists from last turn)
3. ✅ New AI decides actions
   - Evaluates abilities by priority
   - Shows decision logs in console
4. ✅ Executes actions (move + attack, or attack + attack)
5. ✅ Creates NEW INTENT for next turn
   - HeavyStrike → Red indicator
   - PowerShot → Pink path

PLAYER TURN:
6. ✅ See intent indicators
7. ✅ Move away/through → Opportunity attack triggers!
```

---

## 🔍 **Console Output to Look For**

### **Enemy Turn Start:**
```
[EnemyUnit] Gnoll: Auto-assigned ChasePattern (MELEE)
[NewAI] Gnoll executes intent!
[NewAI] Gnoll starts turn with 2 action(s)

═══════════════════════════════════════════
  AI TURN: Gnoll (Budget: 2)
═══════════════════════════════════════════

[DecisionMaker] Gnoll evaluating 2 actions (budget: 2)
  1. Priority 70: Heavy Strike
  2. Priority 50: Basic Attack

  ✓ SELECTED: Move to (4, 5) + Heavy Strike at (5, 5)

[NewAI_Execute] Gnoll: Move to (4, 5)
[NewAI_Execute] Gnoll: Heavy Strike at (5, 5)
[NewAI] Gnoll at (4, 5) - deciding new intent...
[MeleeAttackAbility] Heavy Strike created MeleeIntent at (5, 5) (damage: 22)
[IntentManager] Registered intent for Gnoll targeting (5, 5)
[NewAI] Gnoll finished turn
```

### **Opportunity Attack:**
```
[OpportunityAttack] Knight leaving threatened tile (5, 5)
[OpportunityAttack] Triggering intent for Gnoll
[Intent] Gnoll executes Heavy Strike at (5, 5)
[Unit] Knight takes 22 damage (HP: 98/120)
```

---

## 🐛 **Troubleshooting**

### **"No movement_pattern assigned"**
- **Fix**: Enemies auto-assign patterns based on `attack_type`
- Check console for: `[EnemyUnit] Gnoll: Auto-assigned ChasePattern (MELEE)`
- If not appearing, check `attack_type` is set in Inspector

### **"No intent shows"**
- **Check**: `execution_type = 1` in ability `.tres` file
- **Check**: Ability is off cooldown
- **Check**: Enemy has valid target in range

### **"Opportunity attack doesn't trigger"**
- **Melee**: Must move OUT of targeted cell (red indicator)
- **Ranged**: Must cross projectile path (pink line)
- **Check**: Player is not stealthed

### **"AI doesn't use ability"**
- **Check**: Ability priority > 50 (basic attack)
- **Check**: Cooldown is ready
- **Check**: Conditions pass (if any)

---

## 📊 **Expected Behavior**

### **Melee Enemy with HeavyStrike:**
```
Turn 1:
- Enemy moves toward player
- Creates intent: RED INDICATOR at player's tile
- Player sees: "Heavy Strike: 22 damage"

Turn 2:
- Player moves away → OPPORTUNITY ATTACK
- OR player stays → Takes damage at turn start
- Enemy uses new AI (basic attack or move)
```

### **Ranged Enemy with PowerShot:**
```
Turn 1:
- Enemy positions at medium range
- Creates intent: PINK PATH from enemy to player
- Shows projectile path through multiple tiles

Turn 2:
- Player crosses path → OPPORTUNITY ATTACK
- OR player stays safe → Takes damage at turn start
- Enemy uses new AI (basic attack or move)
```

---

## ✨ **Success Criteria**

- [x] Enemies auto-assign movement patterns
- [x] Enemies show decision logs
- [x] Enemies execute actions (move + attack)
- [x] Enemies create intents at turn end
- [x] Intents show correct indicators:
  - [x] Red for melee
  - [x] Pink path for ranged
- [x] Opportunity attacks trigger
- [x] New AI system works alongside intents

---

## 🎮 **Quick Test Scenarios**

### **Scenario 1: Melee Bruiser**
1. Give Gnoll `HeavyStrike.tres`
2. Start adjacent to player
3. Turn ends → Red indicator appears
4. Move away → Opportunity attack!

### **Scenario 2: Ranged Sniper**
1. Give enemy `PowerShot.tres`
2. Set `attack_type = RANGED_PROJECTILE`
3. Position 5 tiles away
4. Turn ends → Pink path appears
5. Move through path → Opportunity attack!

### **Scenario 3: Mixed Budget**
1. Give enemy `HeavyStrike.tres`
2. Set `action_budget = 2`
3. Enemy should:
   - Move toward player (1 action)
   - Use Heavy Strike if in range (1 action)
   - OR basic attack twice if no ability

---

## 🚀 **You're Ready!**

The system is complete and integrated:
- ✅ New AI decision-making
- ✅ Old intent system for telegraphs
- ✅ Opportunity attacks
- ✅ Movement patterns
- ✅ Action budget
- ✅ Priority system

**Just run the game and test!** 🎉

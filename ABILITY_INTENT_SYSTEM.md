# Enemy Ability Intent System

## What Changed

Enemy abilities now use the **intent system** - they telegraph what they'll do next turn, giving players a chance to react!

### Before (Wrong):
```
Enemy Turn
├─> Move
├─> Use ability IMMEDIATELY ← No warning!
└─> Show basic attack intent
```

### After (Correct):
```
Turn 1:
├─> Move into position
└─> Show ABILITY INTENT ← Player can see it coming!

Turn 2:
├─> Execute ability (from intent)
├─> Move again
└─> Show next intent
```

## How It Works

### Turn Flow with Abilities

**Round 1 - Enemy Bear:**
1. Execute previous intent (if any)
2. Move toward player
3. Check if ability will be ready next turn
4. Create **AbilityIntent** (purple indicator)
   - Shows "Enraged Stance" will be used
   - Displays where it targets

**Round 2 - Enemy Bear:**
1. **Execute AbilityIntent** (uses Enraged Stance)
2. Move again
3. Create new intent (ability or basic attack)

### Player Benefits

✅ **See abilities coming** - Purple indicators show ability intents
✅ **React strategically** - Move out of AoE, prepare defenses
✅ **Plan counters** - Know when Bear will buff/attack
✅ **Fair gameplay** - Same telegraphing as basic attacks

## New Classes

### AbilityIntent (Actions/Intents/AbilityIntent.gd)

```gdscript
class_name AbilityIntent extends Intent

var ability: Ability
var ability_index: int
var indicator_color = Purple/Magenta  # Different from attack intents

func execute():
    # Execute the ability
    # Set cooldown
    # Emit events
```

**Features:**
- Stores which ability will be used
- Calculates affected units for preview
- Executes ability on next turn
- Sets cooldown after execution
- Purple/magenta color to differentiate from attacks

## Visual Indicators

### Intent Colors:
- **Red** - Basic melee attack
- **Yellow** - Ranged direct attack
- **Pink** - Ranged projectile attack
- **Purple/Magenta** - **ABILITY!** ← NEW!

### What Players See:

```
Enemy Bear
  ↓
[Purple indicator] ← Ability intent!
  ↓
Target cell(s)
```

For AoE abilities (like Bear Swipe or Stunning Roar), multiple cells will be highlighted.

## Example Timeline

### Bear with Enraged Stance:

```
Round 1:
├─ Bear at (7, 25)
├─ Moves to (7, 23)
└─ Intent: [PURPLE] "Enraged Stance" at (7, 23) ← Self-target
    Player sees: "Bear will buff itself next turn!"

Round 2:
├─ Execute intent: Bear uses Enraged Stance (+2 attack for 3 turns)
├─ Moves to (7, 21)
└─ Intent: [RED] Basic melee attack at (7, 20)
    Player sees: "Bear will attack with +2 damage!"
```

### Bear with Bear Swipe:

```
Round 1:
├─ Bear at (10, 10)
├─ Moves to (8, 10) ← Moving to get players in arc
└─ Intent: [PURPLE] "Bear Swipe" targeting (7, 10)
    Affected cells: (7, 9), (7, 10), (7, 11) ← 3-tile arc!
    Player sees: "Bear will swipe 3 tiles next turn - move away!"

Round 2:
├─ Execute intent: Bear Swipe hits 3 cells
├─ 2 players hit for 3 damage each!
├─ Bear moves again
└─ Intent: Basic attack (ability on cooldown for 3 turns)
```

### Bear with Stunning Roar:

```
Round 1:
├─ Bear at (15, 15)
├─ Moves to (12, 14) ← Getting close to players
└─ Intent: [PURPLE] "Stunning Roar" at (12, 14)
    Affected cells: All within 2-tile radius!
    Player sees: "AoE stun coming - spread out!"

Round 2:
├─ Execute intent: Stunning Roar stuns all in radius
├─ Multiple players stunned!
├─ Bear moves
└─ Intent: Basic attack (ability on cooldown)
```

## Cooldown System Integration

**Important:** Abilities show intent when they'll be **ready next turn**.

```
Round 1: Ability on cooldown (2 turns) → Show basic attack intent
Round 2: Ability on cooldown (1 turn)  → Show basic attack intent
Round 3: Ability ready (0 turns left) → Show ABILITY intent!
Round 4: Execute ability → Set cooldown again
```

## AI Decision Making

### Priority System:

1. **Check abilities** - Is any ability ready next turn?
2. **Evaluate targets** - Score each ability + target combo
3. **Best ability?** - Create AbilityIntent
4. **No ability?** - Fall back to basic attack intent

### Scoring Favors:
- Abilities that hit multiple players
- Abilities with high damage potential
- Abilities at closer range
- Beneficial abilities (buffs) for allies

## Console Output

### Creating Intent:
```
[AI_Intent] Bear deciding intent (attack_type=MELEE)
[AI_AbilityIntent] Bear will use Bear Swipe next turn on (7, 10) (score: 105.0)
[AI_Intent] Creating ability intent: Bear Swipe
[AI] Bear shows intent at (7, 10)
```

### Executing Intent:
```
[AI] Bear executes intent!
[AbilityIntent] Bear executes ability: Bear Swipe
[Ability] Bear used Bear Swipe on 3 cells, hit 2 units
[AbilityIntent] Ability hit 2 unit(s)
```

## Key Files Modified

1. **Actions/Intents/AbilityIntent.gd** (NEW)
   - Intent class for abilities
   - Purple visualization
   - Ability execution

2. **GameBoard/AIController.gd**
   - `decide_intent()` - Now checks abilities first
   - `_try_create_ability_intent()` - Creates ability intents
   - Predicts cooldowns for next turn

3. **GameBoard/GameBoard.gd**
   - Removed immediate ability execution
   - Abilities now execute via intent system
   - Pass game_board to decide_intent()

## Benefits Summary

| Feature | Before | After |
|---------|--------|-------|
| **Player Warning** | ❌ No | ✅ Yes (intent) |
| **Counterplay** | ❌ Instant damage | ✅ Can react |
| **Visual Feedback** | ❌ None | ✅ Purple indicator |
| **Tactical Depth** | ❌ Low | ✅ High |
| **Fair Gameplay** | ❌ Unfair surprise | ✅ Telegraphed |

## Testing Checklist

- [ ] Enemy shows purple intent for abilities
- [ ] Intent displays correct target cell(s)
- [ ] AoE abilities highlight multiple cells
- [ ] Ability executes next turn (not immediately)
- [ ] Cooldown set after ability executes
- [ ] Falls back to basic attack when ability on cooldown
- [ ] Player can move out of ability range
- [ ] Console shows ability name in intent messages

Try the game now - enemies will telegraph their abilities one turn in advance!

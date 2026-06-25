# Cooldown System for Enemy vs Player Abilities

## The Problem

**You're absolutely right** - enemies don't have action points! The cooldown system needed to be designed differently for enemies vs players.

## How It Works Now

### **PlayerUnit** (Has Action Points)
- ✅ Uses `action_point_cost` to limit ability usage
- ✅ Cooldowns stored on the **Ability resource** itself (`current_cooldown`)
- ✅ When player uses ability:
  1. Spends action points
  2. Sets `ability.current_cooldown = ability.cooldown_turns`
  3. Each turn, `current_cooldown` decrements

### **EnemyUnit** (No Action Points)
- ✅ Ignores `action_point_cost` (always set to 0 for enemy abilities)
- ✅ Cooldowns stored in **EnemyUnit instance** (`ability_cooldowns` dictionary)
- ✅ When enemy uses ability:
  1. No action points spent
  2. Sets `enemy.ability_cooldowns[ability_index] = ability.cooldown_turns`
  3. Each turn start, `enemy.tick_ability_cooldowns()` decrements all

## Why This Design?

### Problem with Shared Cooldowns
If we stored cooldowns on the Ability resource for enemies:
```
Enemy1 uses BearSwipe.tres → ability.current_cooldown = 3
Enemy2 also has BearSwipe.tres → Enemy2 can't use it either!
```
**Multiple enemies would share cooldowns** because they share the same `.tres` file!

### Solution: Per-Enemy Cooldown Tracking
```
Enemy1.ability_cooldowns[0] = 3  → Only Enemy1's cooldown
Enemy2.ability_cooldowns[0] = 0  → Enemy2 can still use it!
```

## Implementation Details

### EnemyUnit.gd
```gdscript
# Dictionary maps ability index -> remaining cooldown turns
var ability_cooldowns: Dictionary = {}

func tick_ability_cooldowns() -> void:
    for ability_index in ability_cooldowns.keys():
        if ability_cooldowns[ability_index] > 0:
            ability_cooldowns[ability_index] -= 1

func is_ability_ready(ability_index: int) -> bool:
    return ability_cooldowns.get(ability_index, 0) == 0

func set_ability_cooldown(ability_index: int) -> void:
    ability_cooldowns[ability_index] = abilities[ability_index].cooldown_turns
```

### GameBoard.gd
```gdscript
func _on_turn_started(unit: Unit) -> void:
    # Tick enemy ability cooldowns at turn start
    if unit is EnemyUnit:
        unit.tick_ability_cooldowns()
    # ... rest of turn logic

func _execute_ai_turn(enemy: EnemyUnit) -> void:
    # ... AI decides to use ability ...
    match action.type:
        "ABILITY":
            await ability.execute(enemy, target_cell, self)
            enemy.set_ability_cooldown(ability_index)  # Set cooldown HERE
```

### Ability.gd
```gdscript
func can_use(actor: Unit, game_state: GameState) -> bool:
    # For PlayerUnit: check ability's current_cooldown
    if actor.has_method("can_afford"):  # PlayerUnit
        if current_cooldown > 0:
            return false
    # For EnemyUnit: cooldown already checked in AIController

    # Action points only for PlayerUnit
    if actor.has_method("can_afford"):
        if not actor.can_afford(action_point_cost):
            return false
    # ... rest of checks

func execute(actor: Unit, target_cell: Vector2, game_board) -> void:
    # Action points only for PlayerUnit
    if actor.has_method("spend_action_points"):
        actor.spend_action_points(action_point_cost)

    # Cooldown only set for PlayerUnit (EnemyUnit handled by GameBoard)
    if actor.has_method("spend_action_points"):  # PlayerUnit
        current_cooldown = cooldown_turns
    # ... rest of execution
```

### AIController.gd
```gdscript
func _try_use_ability(enemy: EnemyUnit, ...) -> Dictionary:
    for i in range(enemy.abilities.size()):
        var ability = enemy.abilities[i]

        # Check if on cooldown (per-enemy tracking!)
        if not enemy.is_ability_ready(i):
            continue

        # Check if ability can be used
        if not ability.can_use(enemy, game_state):
            continue

        # ... evaluate and return best ability
```

## Flow Comparison

### PlayerUnit Turn:
```
1. Turn starts
2. Player selects ability
3. Ability checks:
   - ability.current_cooldown == 0? ✓
   - player.can_afford(action_point_cost)? ✓
4. Execute:
   - player.spend_action_points(action_point_cost)
   - ability.current_cooldown = cooldown_turns
5. Next turn: ability.current_cooldown decrements
```

### EnemyUnit Turn:
```
1. Turn starts → enemy.tick_ability_cooldowns()
2. AI evaluates abilities:
   - enemy.is_ability_ready(0)? ✓
   - ability.can_use(enemy, game_state)? ✓
3. Execute:
   - No action points spent
   - ability.current_cooldown NOT set
   - enemy.set_ability_cooldown(0) ← Sets in dictionary
4. Next turn: enemy.tick_ability_cooldowns() decrements
```

## Example Timeline

```
=== TURN 1: Enemy1 ===
enemy.ability_cooldowns = {0: 0, 1: 0}  ← All ready
AI: Uses BearSwipe (index 0)
enemy.set_ability_cooldown(0)
enemy.ability_cooldowns = {0: 3, 1: 0}  ← BearSwipe on cooldown

=== TURN 2: Enemy1 ===
enemy.tick_ability_cooldowns()
enemy.ability_cooldowns = {0: 2, 1: 0}  ← Ticked down
AI: BearSwipe not ready, uses basic attack

=== TURN 3: Enemy1 ===
enemy.tick_ability_cooldowns()
enemy.ability_cooldowns = {0: 1, 1: 0}
AI: Still on cooldown

=== TURN 4: Enemy1 ===
enemy.tick_ability_cooldowns()
enemy.ability_cooldowns = {0: 0, 1: 0}  ← Ready again!
AI: Can use BearSwipe again
```

## Why Action Point Cost is 0 for Enemy Abilities

All enemy abilities have:
```gdscript
action_point_cost = 0
```

This is intentional because:
1. **Enemies don't have action points** - No `current_action_points` property
2. **Action point checks are skipped** - `has_method("can_afford")` returns false
3. **Setting to 0 is defensive coding** - Even if the check ran, cost is 0

## Summary

| Feature | PlayerUnit | EnemyUnit |
|---------|-----------|-----------|
| Action Points | ✅ Yes (`current_action_points`) | ❌ No |
| AP Cost | ✅ Checked & spent | ❌ Always 0, ignored |
| Cooldown Storage | Ability resource (`current_cooldown`) | Per-unit dictionary (`ability_cooldowns`) |
| Cooldown Ticking | Automatic in TurnManager | Manual in `_on_turn_started()` |
| Cooldown Setting | In `Ability.execute()` | In `GameBoard._execute_ai_turn()` |

**Result:** Same ability system works for both, but with different resource management!

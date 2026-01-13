# Action Point System - Implementation Complete

## Overview
Successfully migrated from energy-based system to action point (AP) system. Units now have a pool of action points that are spent on movement (per cell) and abilities.

## Core Changes

### 1. Unit Class (`Units/Unit.gd`)
- ✅ Removed: `max_energy`, `current_energy`
- ✅ Added: `max_action_points` (default: 10), `current_action_points`
- ✅ Methods: `spend_action_points(cost)`, `restore_action_points()`, `has_action_points(cost)`
- ✅ EventBus integration for AP changes

### 2. Ability System (`Abilities/Ability.gd`)
- ✅ Removed: `energy_cost` property
- ✅ Added: `action_point_cost` property
- ✅ Updated `can_use()` to check `actor.has_action_points(action_point_cost)`
- ✅ Updated `use()` to call `actor.spend_action_points(action_point_cost)`

### 3. GameBoard (`GameBoard/GameBoard.gd`)
- ✅ Removed: `_can_move_flag`, `_can_attack_flag`
- ✅ Updated: Movement now costs 1 AP per cell traveled
- ✅ Updated: `_execute_move()` spends AP based on path length
- ✅ Integration: AP-based ability validation and execution
- ✅ **One Move Per Turn**: Units can only move ONCE per turn (traditional tactical RPG)

### 4. TurnManager (`GameBoard/TurnManager.gd`)
- ✅ `_on_turn_started()`: Restores current unit's AP to max at turn start
- ✅ EventBus emission: `action_points_restored` signal

### 5. UI Updates

#### AbilityBar (`UI/AbilityBar.gd`)
- ✅ Shows AP cost on ability buttons (e.g., "3 AP")
- ✅ Disables buttons when insufficient AP
- ✅ Real-time updates via `EventBus.action_points_changed`

#### UnitPortrait (`UI/UnitPortrait.gd`)
- ✅ Displays "AP: X/Y" instead of energy
- ✅ Updates in real-time via `EventBus.action_points_changed`

## Ability AP Costs

### Low-cost (2 AP)
- Quick Shot - Basic ranged attack
- Magic Missile - Spammable magic damage

### Medium-cost (3 AP)
- Healing Touch - Basic heal
- Shield Bash - Melee attack + stun
- Defensive Stance - Defense buff
- Nature's Wrath - Line damage

### Medium-high cost (4 AP)
- Piercing Arrow - Multi-target piercing
- Ground Slam - AoE around caster
- Multi-Shot - AoE ranged
- Haste - Speed buff

### High-cost (5 AP)
- Dash Strike - Movement + damage
- Fireball - Large AoE + DoT
- Teleport Strike - Teleport + damage

### Ultimate (6 AP)
- Regeneration Aura - Team-wide HoT

## Unit Loadouts

### Bear (Tank)
- Max AP: 10
- Abilities: Shield Bash (3), Defensive Stance (3), Ground Slam (4)
- Strategy: Melee control and defense

### Cat (Archer)
- Max AP: 10
- Abilities: Quick Shot (2), Piercing Arrow (4), Dash Strike (5), Multi-Shot (4)
- Strategy: Flexible ranged damage dealer

### Squirrel (Support)
- Max AP: 10
- Abilities: Healing Touch (3), Regeneration Aura (6), Haste (4), Nature's Wrath (3)
- Strategy: Team support with damage option

## Basic Attacks

### System
- Basic attacks use **AttackAction** class (not ability system)
- Uses unit stats: `attack`, `attack_range`, `attack_damage`, `attack_type`
- Integrated with **CombatSystem** for damage calculation
- No AP cost specified (may need to add this)

### Current Setup
- **Player units**: Have abilities + can use basic attacks
- **Enemy units**: No abilities, use basic AttackAction with stats

## Balance Considerations

### Movement Rules
- **Cost**: 1 AP per cell moved
- **Limit**: Can only move ONCE per turn (traditional tactical RPG rule)
- **Range**: Limited by both `move_range` stat AND remaining AP
  - Cat (move_range=8): Can move up to 8 cells in one movement
  - Bear (move_range=3): Can move up to 3 cells in one movement
  - Example: Cat with 5 AP can move max 5 cells (AP limit), not 8

### Typical Turn Scenarios

#### Scenario 1: Move First, Then Abilities
- Move 3 cells (3 AP spent) → 7 AP remaining, **movement locked** ❌
- Use medium ability (3 AP spent) → 4 AP remaining
- Use low-cost ability (2 AP spent) → 2 AP remaining
- End turn or use another 2 AP ability

#### Scenario 2: Abilities First, Then Move
- Use 2 AP ability → 8 AP remaining, **can still move** ✅
- Use 3 AP ability → 5 AP remaining, overlay shows 5 cells walkable
- Move 4 cells → 1 AP remaining, **movement locked** ❌
- Cannot move again, turn ends or wait

#### Scenario 3: No Movement (Ability Focus)
- Use 5 AP ability → 5 AP remaining
- Use 3 AP ability → 2 AP remaining
- Use 2 AP ability → 0 AP remaining
- Never moved, turn ends

#### Scenario 4: Move Only (Repositioning Turn)
- Move 6 cells → 4 AP remaining, **movement locked** ❌
- Cannot use 5+ AP abilities, can use 2-4 AP abilities
- Or press Space to end turn early

### Strategic Depth
- **Action Order**: Move first (aggressive) vs abilities first (flexible positioning)
- **One Move Commitment**: Must carefully plan movement destination
- **AP Conservation**: Save AP for abilities after moving short distance
- **Ability vs Movement**: Deep movement leaves less AP for abilities
- **Movement Range Planning**: Units with low move_range need to plan multi-turn positioning

## Implementation Status

✅ **Phase 1**: Core AP system implemented
✅ **Phase 2**: All abilities updated with AP costs
✅ **Phase 3**: UI updated to show AP instead of energy
✅ **Phase 4**: Movement integrated with AP costs
⏳ **Phase 5**: Testing and balance tuning needed

## Next Steps

### Immediate
1. **Test the system in-game**:
   - Verify AP restoration at turn start
   - Check movement AP costs
   - Test ability AP costs
   - Validate UI updates

2. **Consider basic attack AP cost**:
   - Should basic AttackAction cost AP?
   - Suggested: 2-3 AP for basic attacks
   - Update AttackAction.execute() if needed

### Future Enhancements
1. **AP Regeneration**: Passive AP regen per turn (e.g., +2 AP per turn, up to max)
2. **AP Overflow**: Allow AP > max with diminishing returns
3. **AP Cost Modifiers**: Status effects that reduce ability costs
4. **Free Actions**: Certain abilities cost 0 AP (e.g., "Dodge", "Parry")
5. **AP-based Reactions**: Spend AP to counter enemy actions
6. **Variable Movement Costs**: Terrain affects AP cost per cell
7. **AP Steal**: Abilities that drain enemy AP
8. **Bonus Actions**: Certain abilities grant extra AP on use

## Testing Checklist

### Basic Functionality
- [ ] Unit starts turn with full AP (10/10)
- [ ] Movement spends 1 AP per cell
- [ ] Abilities spend correct AP amount
- [ ] AP updates shown in UI
- [ ] Buttons disable when insufficient AP
- [ ] Turn ends when user chooses (not automatic when AP = 0)
- [ ] Next turn restores AP to full

### Edge Cases
- [ ] Moving with insufficient AP (should prevent movement)
- [ ] Using ability with insufficient AP (should disable button)
- [ ] Moving 0 cells (should cost 0 AP)
- [ ] AP display with status effect modifiers
- [ ] AP cost tooltips show correct values

### Balance Testing
- [ ] Can units perform reasonable actions per turn?
- [ ] Is movement vs ability trade-off interesting?
- [ ] Are high-cost abilities worth their cost?
- [ ] Can low-cost abilities be spammed effectively?
- [ ] Do tanks/damage/support have distinct AP usage patterns?

## Files Modified

### Core Systems
- `Units/Unit.gd` - AP properties and methods
- `Abilities/Ability.gd` - AP cost property and checks
- `GameBoard/GameBoard.gd` - Movement AP costs
- `GameBoard/TurnManager.gd` - AP restoration
- `autoload/EventBus.gd` - AP signals (already had them)

### UI
- `UI/AbilityBar.gd` - AP cost display and validation
- `UI/AbilityButton.gd` - AP cost label
- `UI/UnitPortrait.gd` - AP display instead of energy

### Abilities (all 14 abilities updated)
- `Abilities/Cat/*.tres` (4 abilities)
- `Abilities/Bear/*.tres` (3 abilities)
- `Abilities/Squirrel/*.tres` (4 abilities)
- `Abilities/Examples/*.tres` (3 abilities)

## Notes

- System is backward compatible - old abilities with `energy_cost` would need manual conversion
- Current design allows flexible per-unit max AP (could give boss units 15-20 AP)
- EventBus signals provide foundation for future AP-based mechanics
- UI responsively updates to AP changes without polling

---

**Status**: ✅ Implementation Complete - Ready for Testing
**Date**: January 2026

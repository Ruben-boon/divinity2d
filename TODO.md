# TODO - New Architecture Migration

## ✅ Done
- Core systems (ModifierSystem, EventBus, RelicManager)
- DamageEffect uses ModifierSystem
- Ability.gd has tags system
- QuickShot ready for tags
- Archer's Focus relic exists
- Game runs without errors
- Code cleanup complete
- Folder structure reorganized

---

## 🔄 Next Steps

### High Priority
- [ ] Add tags to QuickShot.tres in editor: `["ranged", "physical"]`
- [ ] Test Archer's Focus relic in-game
- [ ] Add tags to remaining 19 abilities

### Medium Priority
- [ ] Create 2-3 more relics (Fire Mastery, Pack Tactics, etc.)
- [ ] Build basic relic equip UI

### Low Priority
- [ ] Migrate StatusEffects to use ModifierSystem
- [ ] Create more relics (10+ total)
- [ ] Update CLAUDE.md with new architecture

---

## How to Add Tags to Abilities

1. Open Godot
2. Navigate to ability .tres file in FileSystem
3. Click to open in Inspector
4. Find "Tags" field (new)
5. Add appropriate tags:
   - Melee: `["melee", "physical"]`
   - Ranged: `["ranged", "physical"]`
   - Fire: `["fire", "magical"]`
   - Support: `["support", "healing"]`
6. Save (Ctrl+S)

---

## Abilities Needing Tags (20 total)

**Player/Melee/** (3)
- [ ] GroundSlam.tres
- [ ] ShieldBash.tres
- [ ] DashStrike.tres

**Player/Ranged/** (2)
- [ ] QuickShot.tres ← Start here!
- [ ] PiercingArrow.tres

**Player/Movement/** (3)
- [ ] ChargeStrike.tres
- [ ] GrapplingHook.tres
- [ ] PushBack.tres

**Player/Support/** (3)
- [ ] HealingTouch.tres
- [ ] RegenerationAura.tres
- [ ] NaturesWrath.tres

**Enemy/Melee/** (3)
- [ ] BearSwipe.tres
- [ ] StunningRoar.tres
- [ ] SwipeAbility.tres

**Enemy/Buff/** (2)
- [ ] EnragedStance.tres
- [ ] EnrageAbility.tres

**_Examples/** (4)
- Skip these (examples only)

---

## Test Plan

1. Add tags to QuickShot
2. Open game, equip Knight with QuickShot
3. Add temp code to equip Archer's Focus relic
4. Use QuickShot - should have range 7 instead of 6
5. If works: add tags to rest of abilities

---

## Notes

- Game is fully functional with or without tags
- Tags only enable relic interactions
- Can add tags incrementally (no rush)
- No code changes needed for tags (just .tres edits)

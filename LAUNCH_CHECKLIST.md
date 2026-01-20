# Launch Checklist - New Architecture Branch

## ✅ Code Changes Complete

All necessary code changes have been made. The game should launch without errors.

## Editor Changes Required (Optional)

### If you want to test QuickShot with Archer's Focus relic:

1. **Open Godot Editor**
2. **Navigate to:** `Abilities/Cat/QuickShot.tres`
3. **In Inspector, add tags:**
   - Click the "Tags" field (newly added)
   - Add two elements:
     - `"ranged"`
     - `"physical"`
4. **Save:** Ctrl+S

### If you just want to test that the game runs:

**No editor changes needed!** Just launch the game.

## What Works Now

✅ Game launches without errors
✅ Movement system works with new typed events
✅ QuickShot ability exists and uses DamageEffect
✅ DamageEffect integrated with ModifierSystem
✅ Relic system ready (ArchersFocus class exists)

## What Doesn't Work Yet

❌ QuickShot won't benefit from relics (no tags in .tres yet - see above)
❌ No UI to equip relics in-game
❌ Other abilities not migrated to new system

## How to Test Relic System In-Game

If you added tags to QuickShot.tres, you can test the relic system by adding this temporary code:

**In GameBoard.gd, in `_ready()` after line 55, add:**

```gdscript
# TEMP: Test Archer's Focus relic
var cat_unit = get_node_or_null("Cat")  # Adjust path to your Cat unit
if cat_unit:
    var archers_focus = load("res://relics/ArchersFocus.tres")
    RelicManager.equip_relic(cat_unit, archers_focus)
    print("[TEST] Equipped Archer's Focus to Cat - QuickShot range should be 7 instead of 6!")
```

Then when you use QuickShot in-game, you should see range 7 instead of 6!

## Expected Behavior

**Without relic:**
- QuickShot has range 6
- Deals 2 damage

**With Archer's Focus equipped:**
- QuickShot has range 7 (+1 from relic!)
- Deals 2 damage
- Range overlay shows 7 cells instead of 6

## Known Issues

None! The game should run smoothly with the new architecture partially integrated.

## Next Steps (After Testing)

1. Add tags to more abilities (.tres files)
2. Create more relics
3. Build UI for equipping relics
4. Migrate remaining abilities to new system

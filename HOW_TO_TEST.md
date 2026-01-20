# How to Test the New Architecture

## Quick Test (In-Game)

The easiest way to test the new systems is to run the game!

### Steps:

1. **Open the project in Godot**
   ```bash
   godot project.godot
   ```

2. **Run the game** (Press F5 or click Play)

3. **Check the console output**

   You should see:
   ```
   ============================================================
   TESTING NEW ARCHITECTURE SYSTEMS
   ============================================================

   📊 TEST 1: Modifier System
   ----------------------------------------

     Test 1a: Simple flat modifier
       Base damage: 10
       After +5 modifier: 15
       ✅ PASS

     Test 1b: Multiple modifiers (pipeline)
       Base: 10
       +5 flat = 15
       +20% of base (10*0.2=2) = 17
       x2 multiply = 34
       Final damage: 34
       ✅ PASS

     Test 1c: Conditional modifier (fire only)
       Physical damage: 20 (no modifier)
       Fire damage: 30 (with +10 modifier)
       ✅ PASS

     Test 1d: Range modifier (relic simulation)
       Base range: 6
       With relic: 7
       ✅ PASS - This is how relics will work!

   ✅ Modifier System: ALL TESTS PASSED

   📡 TEST 2: Event System
   ----------------------------------------

     Test 2a: Create typed events
       Created DamageEvent: 25 damage
       ✅ PASS

     Test 2b: Modify events
       Base: 25, Modified: 30
       After x2 multiplier: 60
       ✅ PASS

     Test 2c: Event cancellation
       Event cancelled? false
       After cancel(): true
       ✅ PASS

     Test 2d: Event listener simulation
       🔔 Listener triggered! Damage: 50
       🔔 Listener added +10 damage! New: 60
       ✅ PASS - This is how relics will react to events!

   ✅ Event System: ALL TESTS PASSED

   🎮 TEST 3: Realistic Game Scenario
   ----------------------------------------

     Scenario: Archer with 'Fire Mastery' relic
     - Base damage: 20
     - Relic: +5 damage to fire abilities
     - Relic: Fire abilities apply burn

     Testing physical arrow:
       Damage: 20 (base, no relic bonus)

     Testing fire arrow:
       Damage: 25 (base + relic bonus!)
       🔥 +5 fire damage from relic!

     Testing burn-on-hit trigger:
       🔥 Burn applied! (Relic triggered)

     Testing range modifier:
       Base range: 6
       Fire arrow range: 8
       🎯 +2 range from relic!

   ✅ Realistic Scenario: ALL TESTS PASSED
       This demonstrates how relics will work in the real game!

   ============================================================
   ✅ ALL TESTS PASSED!
   ============================================================
   ```

4. **✅ Success!**
   If you see all tests pass, the core systems are working perfectly!

---

## What's Being Tested

### Test 1: Modifier System
- ✅ Creating modifiers
- ✅ Adding modifiers to units
- ✅ Querying values through ModifierSystem
- ✅ Pipeline execution (flat → percent → multiply → override)
- ✅ Conditional modifiers (only apply to fire abilities)
- ✅ Range modifiers (how relics will increase ability range)

### Test 2: Event System
- ✅ Creating typed events (DamageEvent, AbilityEvent, MovementEvent)
- ✅ Modifying event data
- ✅ Event cancellation
- ✅ Event listeners (how relics will react to events)

### Test 3: Realistic Scenario
- ✅ Simulates an archer with "Fire Mastery" relic
- ✅ Physical vs fire damage modifiers
- ✅ Event-based triggers (burn on hit)
- ✅ Range modifiers for specific ability types

---

## Removing the Test Code

After validation, remove the test from GameBoard:

```gdscript
# In GameBoard.gd _ready():
# Delete these lines:
	# ===== TEST NEW ARCHITECTURE SYSTEMS =====
	# TODO: Remove after validation
	_test_new_systems()
	# ==========================================

# And delete the test functions at the bottom of the file
```

Or just run:
```bash
git checkout GameBoard/GameBoard.gd  # Revert test changes
```

---

## Manual Testing (Optional)

You can also test individual components:

### Test ModifierSystem Directly
```gdscript
# In any script
func test_modifier():
    var unit = $SomeUnit

    var mod = Modifier.new()
    mod.query_type = ModifierQuery.Type.DAMAGE
    mod.modifier_type = Modifier.ModifierType.FLAT_ADD
    mod.value = 10

    ModifierSystem.add_modifier(unit, mod)

    var damage = ModifierSystem.query_value(
        ModifierQuery.Type.DAMAGE,
        base_value = 20,
        context = {"owner": unit}
    )

    print("Damage: ", damage)  # Should be 30
```

### Test Events Directly
```gdscript
func test_events():
    var unit = $SomeUnit

    # Connect listener
    EventBus.before_damage_applied.connect(func(event):
        print("Damage event! ", event.final_damage)
        event.modify_damage(5)  # Add 5 damage
    )

    # Emit event
    var event = DamageEvent.new(null, unit, 10, 0)
    EventBus.before_damage_applied.emit(event)

    print("Final damage: ", event.final_damage)  # Should be 15
```

---

## Debug Mode

Enable debug logging:

```gdscript
# In any _ready() function:
ModifierSystem.debug_queries = true
```

This will print detailed pipeline execution:
```
[ModifierSystem] Query: Damage, Base: 20, Modifiers: 3
  [FLAT_ADD] +5 Damage (from TestUnit) → 25
  [PERCENT_ADD] +20% Damage (from TestUnit) → 27
  [MULTIPLY] ×2 Damage (from TestUnit) → 54
[ModifierSystem] Final value: 54
```

---

## Next Steps After Validation

Once all tests pass:

1. ✅ **Week 1 Day 1 Complete** - Core systems validated
2. 📅 **Week 1 Day 2** - Create Query system (WorldQuery, RelationQuery)
3. 📅 **Week 1 Day 3-4** - Add tag system to abilities
4. 📅 **Week 1 Day 5** - Create Relic base classes
5. 📅 **Week 2** - Create 3 working relics and test in actual gameplay!

---

## Troubleshooting

### "Class 'Modifier' not found"
- Make sure `ModifierSystem` is registered in project.godot autoload
- Restart Godot editor

### "No tests output"
- Check Output panel (bottom of Godot)
- Make sure game is actually running
- Check for errors in Debugger panel

### Tests fail
- Check console for assertion errors
- Look for red error messages
- Open an issue with the error message

---

## Questions?

The test output shows you exactly how the new architecture works:
- **Modifiers** change values dynamically
- **Events** let relics react to actions
- **Conditions** make modifiers context-aware

This is the foundation for unlimited relic scaling! 🚀

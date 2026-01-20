## In-game test for new systems - Add this to GameBoard temporarily
## Copy this code into GameBoard._ready() to test the new systems
extends Node

func test_new_systems():
	print("\n" + "="*60)
	print("TESTING NEW ARCHITECTURE SYSTEMS")
	print("="*60 + "\n")

	test_modifier_system()
	test_event_system()
	test_realistic_scenario()
	test_relic_integration()
	test_ability_with_relic()

	print("\n" + "="*60)
	print("✅ ALL TESTS PASSED!")
	print("="*60 + "\n")


func test_modifier_system():
	print("📊 TEST 1: Modifier System")
	print("-" * 40)

	# Create a fake unit
	var unit = Node.new()
	unit.name = "TestArcher"

	# Test 1: Simple +5 damage
	print("\n  Test 1a: Simple flat modifier")
	var mod1 = Modifier.new()
	mod1.query_type = ModifierQuery.Type.DAMAGE
	mod1.modifier_type = Modifier.ModifierType.FLAT_ADD
	mod1.value = 5
	mod1.description = "+5 damage"

	ModifierSystem.add_modifier(unit, mod1)

	var damage = ModifierSystem.query_value(
		ModifierQuery.Type.DAMAGE,
		base_value = 10.0,
		context = {"owner": unit}
	)
	print("    Base damage: 10")
	print("    After +5 modifier: %d" % damage)
	assert(damage == 15, "Should be 15!")
	print("    ✅ PASS")

	# Test 2: Multiple modifiers (pipeline)
	print("\n  Test 1b: Multiple modifiers (pipeline)")
	var mod2 = Modifier.new()
	mod2.query_type = ModifierQuery.Type.DAMAGE
	mod2.modifier_type = Modifier.ModifierType.PERCENT_ADD
	mod2.value = 20
	mod2.description = "+20% damage"
	ModifierSystem.add_modifier(unit, mod2)

	var mod3 = Modifier.new()
	mod3.query_type = ModifierQuery.Type.DAMAGE
	mod3.modifier_type = Modifier.ModifierType.FLAT_MULTIPLY
	mod3.value = 2.0
	mod3.description = "x2 damage"
	ModifierSystem.add_modifier(unit, mod3)

	damage = ModifierSystem.query_value(
		ModifierQuery.Type.DAMAGE,
		base_value = 10.0,
		context = {"owner": unit}
	)
	# Pipeline: 10 + 5 = 15, 15 + (10*0.2) = 17, 17 * 2 = 34
	print("    Base: 10")
	print("    +5 flat = 15")
	print("    +20%% of base (10*0.2=2) = 17")
	print("    x2 multiply = 34")
	print("    Final damage: %d" % damage)
	assert(damage == 34, "Should be 34!")
	print("    ✅ PASS")

	# Test 3: Conditional modifier (fire damage only)
	print("\n  Test 1c: Conditional modifier (fire only)")
	ModifierSystem.clear_modifiers(unit)

	var fire_mod = Modifier.new()
	fire_mod.query_type = ModifierQuery.Type.DAMAGE
	fire_mod.modifier_type = Modifier.ModifierType.FLAT_ADD
	fire_mod.value = 10
	fire_mod.description = "+10 damage to fire"
	fire_mod.condition = func(ctx):
		return ctx.get("element", "") == "fire"

	ModifierSystem.add_modifier(unit, fire_mod)

	# Physical damage - modifier doesn't apply
	var physical_dmg = ModifierSystem.query_value(
		ModifierQuery.Type.DAMAGE,
		base_value = 20.0,
		context = {"owner": unit, "element": "physical"}
	)
	print("    Physical damage: %d (no modifier)" % physical_dmg)
	assert(physical_dmg == 20, "Physical should be 20")

	# Fire damage - modifier applies!
	var fire_dmg = ModifierSystem.query_value(
		ModifierQuery.Type.DAMAGE,
		base_value = 20.0,
		context = {"owner": unit, "element": "fire"}
	)
	print("    Fire damage: %d (with +10 modifier)" % fire_dmg)
	assert(fire_dmg == 30, "Fire should be 30")
	print("    ✅ PASS")

	# Test 4: Range modifier (like a relic would do!)
	print("\n  Test 1d: Range modifier (relic simulation)")
	ModifierSystem.clear_modifiers(unit)

	var range_mod = Modifier.new()
	range_mod.query_type = ModifierQuery.Type.ABILITY_RANGE
	range_mod.modifier_type = Modifier.ModifierType.FLAT_ADD
	range_mod.value = 1
	range_mod.description = "+1 range to all abilities"
	ModifierSystem.add_modifier(unit, range_mod)

	var base_range = 6
	var effective_range = ModifierSystem.query_value(
		ModifierQuery.Type.ABILITY_RANGE,
		base_value = float(base_range),
		context = {"owner": unit}
	)
	print("    Base range: %d" % base_range)
	print("    With relic: %d" % effective_range)
	assert(effective_range == 7, "Range should be 7")
	print("    ✅ PASS - This is how relics will work!")

	ModifierSystem.clear_modifiers(unit)
	unit.queue_free()

	print("\n✅ Modifier System: ALL TESTS PASSED\n")


func test_event_system():
	print("📡 TEST 2: Event System")
	print("-" * 40)

	# Test typed events
	print("\n  Test 2a: Create typed events")
	var unit = Node.new()
	unit.name = "TestUnit"

	var damage_event = DamageEvent.new(null, unit, 25, 0)
	print("    Created DamageEvent: %d damage" % damage_event.base_damage)
	assert(damage_event.base_damage == 25)
	print("    ✅ PASS")

	# Test event modification
	print("\n  Test 2b: Modify events")
	damage_event.modify_damage(5)
	print("    Base: 25, Modified: %d" % damage_event.final_damage)
	assert(damage_event.final_damage == 30)
	damage_event.multiply_damage(2.0)
	print("    After x2 multiplier: %d" % damage_event.final_damage)
	assert(damage_event.final_damage == 60)
	print("    ✅ PASS")

	# Test event cancellation
	print("\n  Test 2c: Event cancellation")
	var ability_event = AbilityEvent.new(unit, null, Vector2(5, 5))
	print("    Event cancelled? %s" % ability_event.is_cancelled())
	assert(not ability_event.is_cancelled())
	ability_event.cancel()
	print("    After cancel(): %s" % ability_event.is_cancelled())
	assert(ability_event.is_cancelled())
	print("    ✅ PASS")

	# Test event listener (simulation)
	print("\n  Test 2d: Event listener simulation")
	var listener_triggered = false

	EventBus.before_damage_applied.connect(func(event):
		listener_triggered = true
		print("    🔔 Listener triggered! Damage: %d" % event.final_damage)
		# In a real relic, we'd modify the event here
		event.modify_damage(10)
		print("    🔔 Listener added +10 damage! New: %d" % event.final_damage)
	)

	var test_event = DamageEvent.new(null, unit, 50, 0)
	EventBus.before_damage_applied.emit(test_event)

	assert(listener_triggered, "Listener should have been triggered")
	assert(test_event.final_damage == 60, "Listener should have added 10")
	print("    ✅ PASS - This is how relics will react to events!")

	unit.queue_free()

	print("\n✅ Event System: ALL TESTS PASSED\n")


func test_realistic_scenario():
	print("🎮 TEST 3: Realistic Game Scenario")
	print("-" * 40)
	print("\n  Scenario: Archer with 'Fire Mastery' relic")
	print("  - Base damage: 20")
	print("  - Relic: +5 damage to fire abilities")
	print("  - Relic: Fire abilities apply burn")

	var archer = Node.new()
	archer.name = "FireArcher"

	# Relic 1: +5 damage to fire abilities
	var fire_bonus = Modifier.new()
	fire_bonus.query_type = ModifierQuery.Type.DAMAGE
	fire_bonus.modifier_type = Modifier.ModifierType.FLAT_ADD
	fire_bonus.value = 5
	fire_bonus.description = "Fire Mastery: +5 fire damage"
	fire_bonus.condition = func(ctx):
		var tags = ctx.get("ability_tags", [])
		return "fire" in tags
	ModifierSystem.add_modifier(archer, fire_bonus)

	# Test physical arrow (no modifier)
	print("\n  Testing physical arrow:")
	var physical_dmg = ModifierSystem.query_value(
		ModifierQuery.Type.DAMAGE,
		base_value = 20.0,
		context = {"owner": archer, "ability_tags": ["ranged", "physical"]}
	)
	print("    Damage: %d (base, no relic bonus)" % physical_dmg)
	assert(physical_dmg == 20)

	# Test fire arrow (with modifier!)
	print("\n  Testing fire arrow:")
	var fire_dmg = ModifierSystem.query_value(
		ModifierQuery.Type.DAMAGE,
		base_value = 20.0,
		context = {"owner": archer, "ability_tags": ["ranged", "fire"]}
	)
	print("    Damage: %d (base + relic bonus!)" % fire_dmg)
	assert(fire_dmg == 25)
	print("    🔥 +5 fire damage from relic!")

	# Relic 2: Fire abilities apply burn (via event listener)
	print("\n  Testing burn-on-hit trigger:")
	var burn_triggered = false

	EventBus.after_damage_applied.connect(func(event):
		var tags = event.context.get("ability_tags", [])
		if "fire" in tags:
			burn_triggered = true
			print("    🔥 Burn applied! (Relic triggered)")
	)

	var fire_event = DamageEvent.new(archer, null, 25, 0)
	fire_event.context["ability_tags"] = ["ranged", "fire"]
	EventBus.after_damage_applied.emit(fire_event)

	assert(burn_triggered, "Burn should have been triggered")

	# Test range modifier
	print("\n  Testing range modifier:")
	var range_bonus = Modifier.new()
	range_bonus.query_type = ModifierQuery.Type.ABILITY_RANGE
	range_bonus.modifier_type = Modifier.ModifierType.FLAT_ADD
	range_bonus.value = 2
	range_bonus.description = "+2 range to fire abilities"
	range_bonus.condition = func(ctx):
		var tags = ctx.get("ability_tags", [])
		return "fire" in tags
	ModifierSystem.add_modifier(archer, range_bonus)

	var fire_arrow_range = ModifierSystem.query_value(
		ModifierQuery.Type.ABILITY_RANGE,
		base_value = 6.0,
		context = {"owner": archer, "ability_tags": ["fire"]}
	)
	print("    Base range: 6")
	print("    Fire arrow range: %d" % fire_arrow_range)
	assert(fire_arrow_range == 8)
	print("    🎯 +2 range from relic!")

	ModifierSystem.clear_modifiers(archer)
	archer.queue_free()

	print("\n✅ Realistic Scenario: ALL TESTS PASSED")
	print("    This demonstrates how relics will work in the real game!")
	print("\n")


func test_relic_integration():
	print("💎 TEST 4: Relic System Integration")
	print("-" * 40)

	var archer = Node.new()
	archer.name = "TestArcher"

	# Create a real relic
	print("\n  Creating 'Archer's Focus' relic...")
	var archers_focus = Relic.new()
	archers_focus.relic_name = "Archer's Focus"
	archers_focus.description = "+1 range to all abilities"
	archers_focus.rarity = Relic.Rarity.UNCOMMON
	archers_focus.tags = ["ranged", "utility"]

	print("    Name: %s" % archers_focus.relic_name)
	print("    Rarity: %s" % Relic.Rarity.keys()[archers_focus.rarity])
	print("    Tags: %s" % str(archers_focus.tags))

	# Equip relic
	print("\n  Equipping relic to archer...")
	RelicManager.equip_relic(archer, archers_focus)
	assert(archers_focus.is_active, "Relic should be active")
	assert(archers_focus.owner == archer, "Owner should be archer")
	print("    ✅ Relic equipped")

	# Add modifier through relic's helper method
	print("\n  Relic adds +1 range modifier...")
	archers_focus.add_flat_modifier(ModifierQuery.Type.ABILITY_RANGE, 1.0)
	print("    ✅ Modifier added")

	# Query range with relic active
	var base_range = 6.0
	var effective_range = ModifierSystem.query_value(
		ModifierQuery.Type.ABILITY_RANGE,
		base_range,
		archer,
		{}
	)
	print("\n  Testing range calculation:")
	print("    Base range: %d" % base_range)
	print("    With 'Archer's Focus': %d" % effective_range)
	assert(effective_range == 7.0, "Range should be 7")
	print("    ✅ PASS - Relic modifier works!")

	# Test relic queries
	print("\n  Testing RelicManager queries:")
	assert(RelicManager.get_relic_count(archer) == 1, "Should have 1 relic")
	assert(RelicManager.has_relic(archer, archers_focus), "Should have relic")
	assert(RelicManager.has_relic_with_tag(archer, "ranged"), "Should have ranged tag")
	print("    ✅ Query functions work")

	# Add second relic with event listener
	print("\n  Creating 'Fire Mastery' relic with event listener...")
	var fire_mastery = Relic.new()
	fire_mastery.relic_name = "Fire Mastery"
	fire_mastery.description = "+5 fire damage, burns on fire hits"
	fire_mastery.rarity = Relic.Rarity.RARE
	fire_mastery.tags = ["fire", "damage"]

	RelicManager.equip_relic(archer, fire_mastery)

	# Add conditional modifier
	var fire_damage_mod = Modifier.new()
	fire_damage_mod.query_type = ModifierQuery.Type.DAMAGE
	fire_damage_mod.modifier_type = Modifier.ModifierType.FLAT_ADD
	fire_damage_mod.value = 5.0
	fire_damage_mod.condition = func(ctx):
		return "fire" in ctx.get("ability_tags", [])
	fire_mastery.add_modifier(fire_damage_mod)

	# Add event listener
	var burn_applied = false
	fire_mastery.connect_event(EventBus.after_damage_applied, func(event):
		if "fire" in event.context.get("ability_tags", []):
			burn_applied = true
			print("    🔥 Burn applied by relic event listener!")
	)

	print("    ✅ Fire Mastery equipped with modifier + event")

	# Test fire damage
	print("\n  Testing fire ability with both relics:")
	var fire_dmg = ModifierSystem.query_value(
		ModifierQuery.Type.DAMAGE,
		20.0,
		archer,
		{"ability_tags": ["ranged", "fire"]}
	)
	print("    Base damage: 20")
	print("    With Fire Mastery: %d" % fire_dmg)
	assert(fire_dmg == 25.0, "Should have +5 fire damage")

	# Test range still works with multiple relics
	var range_with_both = ModifierSystem.query_value(
		ModifierQuery.Type.ABILITY_RANGE,
		6.0,
		archer,
		{"ability_tags": ["fire"]}
	)
	print("    Range: %d (still +1 from Archer's Focus)" % range_with_both)
	assert(range_with_both == 7.0, "Range should still be 7")

	# Trigger event to test listener
	print("\n  Triggering damage event to test burn listener...")
	var dmg_event = DamageEvent.new(archer, null, 25, 0)
	dmg_event.context["ability_tags"] = ["fire"]
	EventBus.after_damage_applied.emit(dmg_event)
	assert(burn_applied, "Burn should have been applied")
	print("    ✅ Event listener triggered")

	# Test unequip cleanup
	print("\n  Testing unequip cleanup...")
	RelicManager.unequip_relic(archer, fire_mastery)

	var dmg_after_unequip = ModifierSystem.query_value(
		ModifierQuery.Type.DAMAGE,
		20.0,
		archer,
		{"ability_tags": ["fire"]}
	)
	print("    Damage after unequip: %d (should be 20)" % dmg_after_unequip)
	assert(dmg_after_unequip == 20.0, "Fire modifier should be removed")
	assert(not fire_mastery.is_active, "Relic should be inactive")
	print("    ✅ Modifiers cleaned up")

	# Cleanup
	RelicManager.clear_all()
	archer.queue_free()

	print("\n✅ Relic Integration: ALL TESTS PASSED")
	print("    Relics work end-to-end!")
	print("    - Equip/unequip lifecycle ✓")
	print("    - Modifiers ✓")
	print("    - Event listeners ✓")
	print("    - Tag queries ✓")
	print("    - Multiple relics ✓")
	print("    - Automatic cleanup ✓")
	print("\n")


func test_ability_with_relic():
	print("🎯 TEST 5: Real Ability Integration")
	print("-" * 40)

	var archer = Node.new()
	archer.name = "TestArcher"

	# Create QuickShot ability
	print("\n  Creating QuickShot ability...")
	var quick_shot = Ability.new()
	quick_shot.ability_name = "Quick Shot"
	quick_shot.description = "Fire a quick arrow for 2 damage"
	quick_shot.range = 6
	quick_shot.tags = ["ranged", "physical"]
	print("    Name: %s" % quick_shot.ability_name)
	print("    Base range: %d" % quick_shot.range)
	print("    Tags: %s" % str(quick_shot.tags))

	# Test base range
	print("\n  Testing base range (no relic)...")
	var base_range = quick_shot._get_effective_range(archer)
	print("    Effective range: %d" % base_range)
	assert(base_range == 6, "Base range should be 6")
	print("    ✅ PASS")

	# Equip Archer's Focus relic
	print("\n  Equipping Archer's Focus relic...")
	var archers_focus = ArchersFocus.new()
	archers_focus.relic_name = "Archer's Focus"
	archers_focus.description = "+1 range to ranged abilities"
	archers_focus.rarity = Relic.Rarity.UNCOMMON
	archers_focus.tags = ["ranged", "utility"]

	RelicManager.equip_relic(archer, archers_focus)
	print("    Relic equipped: %s" % archers_focus.relic_name)

	# Test modified range
	print("\n  Testing modified range (with relic)...")
	var modified_range = quick_shot._get_effective_range(archer)
	print("    Base range: %d" % quick_shot.range)
	print("    Effective range: %d" % modified_range)
	assert(modified_range == 7, "Range should be 7 with relic")
	print("    ✅ PASS - Relic added +1 range!")

	# Test that non-ranged abilities are not affected
	print("\n  Testing conditional modifier (melee unaffected)...")
	var melee_strike = Ability.new()
	melee_strike.ability_name = "Melee Strike"
	melee_strike.range = 1
	melee_strike.tags = ["melee", "physical"]

	var melee_range = melee_strike._get_effective_range(archer)
	print("    Melee Strike base: %d" % melee_strike.range)
	print("    Melee Strike effective: %d" % melee_range)
	assert(melee_range == 1, "Melee abilities should not get range bonus")
	print("    ✅ PASS - Conditional modifier works!")

	# Cleanup
	RelicManager.clear_all()
	archer.free()

	print("\n✅ Ability Integration: ALL TESTS PASSED")
	print("    This is the real integration!")
	print("    - Ability tags ✓")
	print("    - Range modification ✓")
	print("    - Conditional logic (ranged only) ✓")
	print("    - QuickShot: 6 → 7 range with relic!")
	print("\n")

## Test script to demonstrate all new relic modifier types.
## Attach this to a test scene to verify all modifiers work correctly.
extends Node


func _ready() -> void:
	print("\n=== RELIC MODIFIER SYSTEM TEST ===\n")

	# Wait a frame for autoloads to initialize
	await get_tree().process_frame

	test_cost_reduction()
	test_cooldown_reduction()
	test_healing_boost()
	test_defensive_modifier()
	test_duration_modifier()
	test_aoe_expansion()

	print("\n=== ALL TESTS COMPLETE ===\n")


func test_cost_reduction() -> void:
	print("--- TEST 1: Cost Reduction (Efficient Caster) ---")

	# Load relic
	var relic = load("res://relics/EfficientCaster.tres")
	var test_unit = create_test_unit()

	# Equip relic
	RelicManager.equip_relic(test_unit, relic)

	# Test with ability that costs 3 AP
	var context = {
		"owner": test_unit,
		"ability_tags": ["melee"]
	}

	var base_cost = 3.0
	var effective_cost = ModifierSystem.query_value(
		ModifierQuery.Type.ABILITY_COST,
		base_cost,
		context
	)

	print("  Base cost: %d" % base_cost)
	print("  Effective cost: %d" % effective_cost)
	print("  Expected: 2 (3 - 1)")
	print("  Result: %s\n" % ("✅ PASS" if effective_cost == 2.0 else "❌ FAIL"))

	# Cleanup
	RelicManager.unequip_all_relics(test_unit)


func test_cooldown_reduction() -> void:
	print("--- TEST 2: Cooldown Reduction (Quick Recharge) ---")

	# Load relic
	var relic = load("res://relics/QuickRecharge.tres")
	var test_unit = create_test_unit()

	# Equip relic
	RelicManager.equip_relic(test_unit, relic)

	# Test with ability that has 3 turn cooldown
	var context = {
		"owner": test_unit,
		"ability_tags": ["ranged"]
	}

	var base_cooldown = 3.0
	var effective_cooldown = ModifierSystem.query_value(
		ModifierQuery.Type.ABILITY_COOLDOWN,
		base_cooldown,
		context
	)

	print("  Base cooldown: %d turns" % base_cooldown)
	print("  Effective cooldown: %d turns" % effective_cooldown)
	print("  Expected: 2 (3 - 1)")
	print("  Result: %s\n" % ("✅ PASS" if effective_cooldown == 2.0 else "❌ FAIL"))

	# Cleanup
	RelicManager.unequip_all_relics(test_unit)


func test_healing_boost() -> void:
	print("--- TEST 3: Healing Boost (Healer's Pendant) ---")

	# Load relic
	var relic = load("res://relics/HealersPendant.tres")
	var test_unit = create_test_unit()

	# Equip relic
	RelicManager.equip_relic(test_unit, relic)

	# Test with healing ability
	var context = {
		"owner": test_unit,
		"ability_tags": ["support", "healing"]
	}

	var base_healing = 10.0
	var effective_healing = ModifierSystem.query_value(
		ModifierQuery.Type.HEALING,
		base_healing,
		context
	)

	print("  Base healing: %d" % base_healing)
	print("  Effective healing: %d" % effective_healing)
	print("  Expected: 13 (10 + 30%%)")
	print("  Result: %s\n" % ("✅ PASS" if effective_healing == 13.0 else "❌ FAIL"))

	# Cleanup
	RelicManager.unequip_all_relics(test_unit)


func test_defensive_modifier() -> void:
	print("--- TEST 4: Defensive Modifier (Iron Skin) ---")

	# Load relic
	var relic = load("res://relics/IronSkin.tres")
	var test_unit = create_test_unit()

	# Equip relic
	RelicManager.equip_relic(test_unit, relic)

	# Test with incoming damage (from target's perspective!)
	var context = {
		"owner": test_unit,  # Target is owner for defensive modifiers
		"damage_type": "physical"
	}

	var base_damage = 100.0
	var damage_after_defense = ModifierSystem.query_value(
		ModifierQuery.Type.DAMAGE_TAKEN,
		base_damage,
		context
	)

	print("  Base damage: %d" % base_damage)
	print("  Damage after defense: %d" % damage_after_defense)
	print("  Expected: 80 (100 - 20%%)")
	print("  Result: %s\n" % ("✅ PASS" if damage_after_defense == 80.0 else "❌ FAIL"))

	# Cleanup
	RelicManager.unequip_all_relics(test_unit)


func test_duration_modifier() -> void:
	print("--- TEST 5: Status Duration Modifier (Eternal Vigor) ---")

	# Load relic
	var relic = load("res://relics/EternalVigor.tres")
	var test_unit = create_test_unit()

	# Equip relic
	RelicManager.equip_relic(test_unit, relic)

	# Test with buff effect (should apply)
	var buff_context = {
		"owner": test_unit,
		"status_effect_tags": ["buff"]
	}

	var base_duration = 3.0
	var buff_duration = ModifierSystem.query_value(
		ModifierQuery.Type.STATUS_EFFECT_DURATION,
		base_duration,
		buff_context
	)

	print("  BUFF Effect:")
	print("    Base duration: %d turns" % base_duration)
	print("    Effective duration: %d turns" % buff_duration)
	print("    Expected: 4 (3 + 1)")
	print("    Result: %s" % ("✅ PASS" if buff_duration == 4.0 else "❌ FAIL"))

	# Test with debuff effect (should NOT apply - condition filters it out)
	var debuff_context = {
		"owner": test_unit,
		"status_effect_tags": ["debuff"]
	}

	var debuff_duration = ModifierSystem.query_value(
		ModifierQuery.Type.STATUS_EFFECT_DURATION,
		base_duration,
		debuff_context
	)

	print("\n  DEBUFF Effect:")
	print("    Base duration: %d turns" % base_duration)
	print("    Effective duration: %d turns" % debuff_duration)
	print("    Expected: 3 (unchanged - not a buff)")
	print("    Result: %s\n" % ("✅ PASS" if debuff_duration == 3.0 else "❌ FAIL"))

	# Cleanup
	RelicManager.unequip_all_relics(test_unit)


func test_aoe_expansion() -> void:
	print("--- TEST 6: AoE Expansion (Arcane Amplifier) ---")

	# Load relic
	var relic = load("res://relics/ArcaneAmplifier.tres")
	var test_unit = create_test_unit()

	# Equip relic
	RelicManager.equip_relic(test_unit, relic)

	# Test with AoE ability (should apply)
	var aoe_context = {
		"owner": test_unit,
		"ability_tags": ["aoe", "magic"]
	}

	var base_radius = 1.0
	var aoe_radius = ModifierSystem.query_value(
		ModifierQuery.Type.ABILITY_AOE_SIZE,
		base_radius,
		aoe_context
	)

	print("  AoE Ability:")
	print("    Base radius: %d" % base_radius)
	print("    Effective radius: %d" % aoe_radius)
	print("    Expected: 2 (1 + 1)")
	print("    Result: %s" % ("✅ PASS" if aoe_radius == 2.0 else "❌ FAIL"))

	# Test with non-AoE ability (should NOT apply - condition filters it out)
	var single_context = {
		"owner": test_unit,
		"ability_tags": ["ranged"]  # No "aoe" tag
	}

	var single_radius = ModifierSystem.query_value(
		ModifierQuery.Type.ABILITY_AOE_SIZE,
		base_radius,
		single_context
	)

	print("\n  Non-AoE Ability:")
	print("    Base radius: %d" % base_radius)
	print("    Effective radius: %d" % single_radius)
	print("    Expected: 1 (unchanged - not AoE)")
	print("    Result: %s\n" % ("✅ PASS" if single_radius == 1.0 else "❌ FAIL"))

	# Cleanup
	RelicManager.unequip_all_relics(test_unit)


func create_test_unit() -> Node:
	# Create a minimal mock unit for testing
	var unit = Node.new()
	unit.name = "TestUnit"
	return unit

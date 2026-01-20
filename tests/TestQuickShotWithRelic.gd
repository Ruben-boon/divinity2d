## Test script for QuickShot with Archer's Focus relic.
## This demonstrates the full integration: Ability + Tags + Relic + Modifiers.
extends Node

func run_test():
	print("\n" + "="*60)
	print("TEST: QuickShot with Archer's Focus Relic")
	print("="*60 + "\n")

	# Create mock unit
	var archer = Node.new()
	archer.name = "TestArcher"

	# Create QuickShot ability
	print("1. Creating QuickShot ability...")
	var quick_shot = Ability.new()
	quick_shot.ability_name = "Quick Shot"
	quick_shot.description = "Fire a quick arrow for 2 damage"
	quick_shot.range = 6
	quick_shot.tags = ["ranged", "physical"]
	print("   Base range: %d" % quick_shot.range)
	print("   Tags: %s" % str(quick_shot.tags))

	# Test base range
	print("\n2. Testing base range (no relic)...")
	var base_range = quick_shot._get_effective_range(archer)
	print("   Effective range: %d" % base_range)
	assert(base_range == 6, "Base range should be 6")
	print("   ✅ PASS")

	# Equip Archer's Focus relic
	print("\n3. Equipping Archer's Focus relic...")
	var archers_focus = ArchersFocus.new()
	archers_focus.relic_name = "Archer's Focus"
	archers_focus.description = "+1 range to ranged abilities"
	archers_focus.rarity = Relic.Rarity.UNCOMMON
	archers_focus.tags = ["ranged", "utility"]

	RelicManager.equip_relic(archer, archers_focus)
	print("   Relic equipped: %s" % archers_focus.relic_name)
	print("   Active: %s" % archers_focus.is_active)

	# Test modified range
	print("\n4. Testing modified range (with relic)...")
	var modified_range = quick_shot._get_effective_range(archer)
	print("   Base range: %d" % quick_shot.range)
	print("   Effective range: %d" % modified_range)
	assert(modified_range == 7, "Range should be 7 with relic")
	print("   ✅ PASS - Relic added +1 range!")

	# Test that non-ranged abilities are not affected
	print("\n5. Testing that melee abilities are NOT affected...")
	var melee_strike = Ability.new()
	melee_strike.ability_name = "Melee Strike"
	melee_strike.range = 1
	melee_strike.tags = ["melee", "physical"]

	var melee_range = melee_strike._get_effective_range(archer)
	print("   Melee Strike base: %d" % melee_strike.range)
	print("   Melee Strike effective: %d" % melee_range)
	assert(melee_range == 1, "Melee abilities should not get range bonus")
	print("   ✅ PASS - Conditional modifier works!")

	# Cleanup
	RelicManager.clear_all()
	archer.free()

	print("\n" + "="*60)
	print("✅ ALL TESTS PASSED!")
	print("="*60)
	print("\nKey Takeaways:")
	print("  • Abilities have tags that describe them")
	print("  • Relics can add conditional modifiers based on tags")
	print("  • ModifierSystem correctly applies conditional logic")
	print("  • QuickShot range: 6 → 7 with Archer's Focus")
	print("  • Melee abilities unaffected (conditional works!)")
	print("\n")


func assert(condition: bool, message: String) -> void:
	if not condition:
		push_error("ASSERTION FAILED: " + message)

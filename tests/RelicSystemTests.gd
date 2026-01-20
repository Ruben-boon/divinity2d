## Tests for WorldQuery, Relic, and RelicManager integration.
extends Node

func run_all_tests() -> void:
	print("\n=== RELIC SYSTEM TESTS ===\n")

	test_relic_equip_unequip()
	test_relic_modifiers()
	test_relic_event_connections()
	test_relic_queries()
	test_world_query_spatial()

	print("\n=== ALL RELIC TESTS COMPLETE ===\n")


func test_relic_equip_unequip() -> void:
	print("[TEST] Relic equip/unequip...")

	# Create mock unit
	var unit = Node.new()
	unit.name = "TestUnit"

	# Create test relic
	var relic = Relic.new()
	relic.relic_name = "Test Relic"
	relic.description = "A test relic"
	relic.rarity = Relic.Rarity.COMMON

	# Equip relic
	RelicManager.equip_relic(unit, relic)
	assert(RelicManager.has_relic(unit, relic), "Unit should have relic after equipping")
	assert(relic.is_active, "Relic should be active after equipping")
	assert(relic.owner == unit, "Relic owner should be unit")

	# Unequip relic
	RelicManager.unequip_relic(unit, relic)
	assert(not RelicManager.has_relic(unit, relic), "Unit should not have relic after unequipping")
	assert(not relic.is_active, "Relic should be inactive after unequipping")
	assert(relic.owner == null, "Relic owner should be null after unequipping")

	unit.free()
	print("  ✓ Equip/unequip works correctly")


func test_relic_modifiers() -> void:
	print("[TEST] Relic modifier integration...")

	var unit = Node.new()
	unit.name = "TestUnit"

	# Create relic that adds +10 damage
	var relic = Relic.new()
	relic.relic_name = "Power Relic"

	# Equip relic
	RelicManager.equip_relic(unit, relic)

	# Add modifier through relic
	relic.add_flat_modifier(ModifierQuery.Type.DAMAGE, 10.0)

	# Query damage with modifier
	var base_damage = 50.0
	var modified_damage = ModifierSystem.query_value(ModifierQuery.Type.DAMAGE, base_damage, unit, {})

	assert(modified_damage == 60.0, "Damage should be increased by relic modifier")
	print("    Base: %.0f → Modified: %.0f" % [base_damage, modified_damage])

	# Unequip and check modifier is removed
	RelicManager.unequip_relic(unit, relic)
	var damage_after_unequip = ModifierSystem.query_value(ModifierQuery.Type.DAMAGE, base_damage, unit, {})
	assert(damage_after_unequip == 50.0, "Damage should return to base after unequipping")

	unit.free()
	print("  ✓ Relic modifiers apply and clean up correctly")


func test_relic_event_connections() -> void:
	print("[TEST] Relic event connections...")

	var unit = Node.new()
	unit.name = "TestUnit"

	var event_triggered = false

	# Create relic that connects to damage event
	var relic = Relic.new()
	relic.relic_name = "Event Relic"

	RelicManager.equip_relic(unit, relic)

	# Connect to event through relic
	var test_callable = func(_event): event_triggered = true
	relic.connect_event(EventBus.after_damage_applied, test_callable)

	assert(relic.event_connections.size() == 1, "Relic should track event connection")
	assert(EventBus.after_damage_applied.is_connected(test_callable), "Event should be connected")

	# Emit event to test
	var damage_event = DamageEvent.new()
	EventBus.after_damage_applied.emit(damage_event)
	assert(event_triggered, "Event should have triggered callable")

	# Unequip and check cleanup
	RelicManager.unequip_relic(unit, relic)
	assert(relic.event_connections.size() == 0, "Event connections should be cleared on unequip")
	assert(not EventBus.after_damage_applied.is_connected(test_callable), "Event should be disconnected")

	unit.free()
	print("  ✓ Event connections work and clean up correctly")


func test_relic_queries() -> void:
	print("[TEST] RelicManager queries...")

	var unit1 = Node.new()
	unit1.name = "Unit1"
	var unit2 = Node.new()
	unit2.name = "Unit2"

	# Create relics with tags
	var fire_relic = Relic.new()
	fire_relic.relic_name = "Flame Ring"
	fire_relic.tags = ["fire", "damage"]

	var ice_relic = Relic.new()
	ice_relic.relic_name = "Frost Amulet"
	ice_relic.tags = ["ice", "control"]

	# Equip relics
	RelicManager.equip_relic(unit1, fire_relic)
	RelicManager.equip_relic(unit1, ice_relic)
	RelicManager.equip_relic(unit2, fire_relic.duplicate())

	# Test queries
	assert(RelicManager.get_relic_count(unit1) == 2, "Unit1 should have 2 relics")
	assert(RelicManager.get_relic_count(unit2) == 1, "Unit2 should have 1 relic")

	assert(RelicManager.has_relic_with_tag(unit1, "fire"), "Unit1 should have fire relic")
	assert(RelicManager.has_relic_with_tag(unit1, "ice"), "Unit1 should have ice relic")
	assert(not RelicManager.has_relic_with_tag(unit1, "lightning"), "Unit1 should not have lightning relic")

	var fire_relics = RelicManager.get_relics_with_tag(unit1, "fire")
	assert(fire_relics.size() == 1, "Unit1 should have 1 fire-tagged relic")

	# Test unequip all
	RelicManager.unequip_all_relics(unit1)
	assert(RelicManager.get_relic_count(unit1) == 0, "Unit1 should have no relics after unequip_all")

	RelicManager.clear_all()
	unit1.free()
	unit2.free()
	print("  ✓ RelicManager queries work correctly")


func test_world_query_spatial() -> void:
	print("[TEST] WorldQuery spatial functions...")

	# Test distance calculation
	var pos1 = Vector2(0, 0)
	var pos2 = Vector2(3, 4)
	var distance = WorldQuery.get_distance(pos1, pos2)
	assert(distance == 7, "Manhattan distance should be 7 (3+4)")

	# Test cell occupation (without real world - just logic check)
	assert(WorldQuery.world == null, "World should not be set in unit tests")
	assert(WorldQuery.get_unit_at(Vector2.ZERO) == null, "Should return null when world not set")

	print("  ✓ WorldQuery spatial functions work correctly")


## Helper assertion
func assert(condition: bool, message: String) -> void:
	if not condition:
		push_error("ASSERTION FAILED: " + message)
	else:
		# Silent pass
		pass

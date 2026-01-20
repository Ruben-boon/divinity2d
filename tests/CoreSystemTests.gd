## Test suite for core systems (Week 1 Day 1 validation).
## Run this scene to validate modifier system and events.
extends Node

func _ready():
	print("=== Core Systems Test Suite ===\n")

	test_modifier_creation()
	test_modifier_query_enum()
	test_modifier_system_basic()
	test_modifier_system_pipeline()
	test_conditional_modifiers()
	test_event_creation()
	test_event_cancellation()

	print("\n✅ All core systems tests PASSED!")
	print("Week 1 Day 1 validation complete.\n")


func test_modifier_creation():
	print("[TEST] Modifier creation...")

	var mod = Modifier.new()
	mod.query_type = ModifierQuery.Type.DAMAGE
	mod.modifier_type = Modifier.ModifierType.FLAT_ADD
	mod.value = 5

	assert(mod.value == 5, "Modifier value should be 5")
	assert(mod.query_type == ModifierQuery.Type.DAMAGE, "Query type should be DAMAGE")

	print("  ✓ Can create modifiers")


func test_modifier_query_enum():
	print("[TEST] ModifierQuery enum...")

	var query = ModifierQuery.Type.ABILITY_RANGE
	var name = ModifierQuery.get_query_name(query)

	assert(name == "Ability Range", "Query name should be 'Ability Range'")
	assert(ModifierQuery.Type.DAMAGE == 0, "DAMAGE should be first enum")

	print("  ✓ Query enum works")


func test_modifier_system_basic():
	print("[TEST] ModifierSystem basic...")

	# Create a fake owner
	var owner = Node.new()
	owner.name = "TestUnit"

	# Add a modifier
	var mod = Modifier.new()
	mod.query_type = ModifierQuery.Type.DAMAGE
	mod.modifier_type = Modifier.ModifierType.FLAT_ADD
	mod.value = 10

	ModifierSystem.add_modifier(owner, mod)

	# Query value
	var result = ModifierSystem.query_value(
		ModifierQuery.Type.DAMAGE,
		base_value = 20.0,
		context = {"owner": owner}
	)

	assert(result == 30.0, "20 + 10 should = 30")

	# Clean up
	ModifierSystem.clear_modifiers(owner)
	owner.queue_free()

	print("  ✓ Can add modifiers and query values")


func test_modifier_system_pipeline():
	print("[TEST] ModifierSystem pipeline (4 phases)...")

	var owner = Node.new()
	owner.name = "TestUnit"

	# Phase 1: Flat add (+5)
	var mod1 = Modifier.new()
	mod1.query_type = ModifierQuery.Type.DAMAGE
	mod1.modifier_type = Modifier.ModifierType.FLAT_ADD
	mod1.value = 5
	ModifierSystem.add_modifier(owner, mod1)

	# Phase 2: Percent add (+20% of base)
	var mod2 = Modifier.new()
	mod2.query_type = ModifierQuery.Type.DAMAGE
	mod2.modifier_type = Modifier.ModifierType.PERCENT_ADD
	mod2.value = 20
	ModifierSystem.add_modifier(owner, mod2)

	# Phase 3: Multiply (*2)
	var mod3 = Modifier.new()
	mod3.query_type = ModifierQuery.Type.DAMAGE
	mod3.modifier_type = Modifier.ModifierType.FLAT_MULTIPLY
	mod3.value = 2.0
	ModifierSystem.add_modifier(owner, mod3)

	# Base: 10
	# Phase 1 (flat): 10 + 5 = 15
	# Phase 2 (percent): 15 + (10 * 0.2) = 15 + 2 = 17
	# Phase 3 (multiply): 17 * 2 = 34

	var result = ModifierSystem.query_value(
		ModifierQuery.Type.DAMAGE,
		base_value = 10.0,
		context = {"owner": owner}
	)

	assert(result == 34.0, "Pipeline should calculate: (10 + 5 + 2) * 2 = 34")

	ModifierSystem.clear_modifiers(owner)
	owner.queue_free()

	print("  ✓ Pipeline executes in correct order")


func test_conditional_modifiers():
	print("[TEST] Conditional modifiers...")

	var owner = Node.new()
	owner.name = "TestUnit"

	# Create a conditional modifier (only applies if "fire" tag present)
	var mod = Modifier.new()
	mod.query_type = ModifierQuery.Type.DAMAGE
	mod.modifier_type = Modifier.ModifierType.FLAT_ADD
	mod.value = 10
	mod.condition = func(ctx):
		var tags = ctx.get("tags", [])
		return "fire" in tags

	ModifierSystem.add_modifier(owner, mod)

	# Test WITHOUT fire tag
	var result1 = ModifierSystem.query_value(
		ModifierQuery.Type.DAMAGE,
		base_value = 20.0,
		context = {"owner": owner, "tags": []}
	)
	assert(result1 == 20.0, "Modifier should NOT apply without fire tag")

	# Test WITH fire tag
	var result2 = ModifierSystem.query_value(
		ModifierQuery.Type.DAMAGE,
		base_value = 20.0,
		context = {"owner": owner, "tags": ["fire"]}
	)
	assert(result2 == 30.0, "Modifier SHOULD apply with fire tag")

	ModifierSystem.clear_modifiers(owner)
	owner.queue_free()

	print("  ✓ Conditional modifiers work")


func test_event_creation():
	print("[TEST] Event creation...")

	var fake_unit = Node.new()
	fake_unit.name = "TestUnit"

	# Create typed events
	var damage_event = DamageEvent.new(null, fake_unit, 10, 0)
	assert(damage_event.base_damage == 10, "Damage event should have base_damage = 10")
	assert(damage_event.final_damage == 10, "Damage event should start with final = base")

	var ability_event = AbilityEvent.new(fake_unit, null, Vector2(5, 5))
	assert(ability_event.caster == fake_unit, "Ability event should have caster")
	assert(ability_event.target_cell == Vector2(5, 5), "Ability event should have target")

	var movement_event = MovementEvent.new(fake_unit, Vector2(0, 0), Vector2(3, 4), 0)
	assert(movement_event.get_distance() == 7, "Movement distance should be Manhattan (3+4)")

	fake_unit.queue_free()

	print("  ✓ Can create typed events")


func test_event_cancellation():
	print("[TEST] Event cancellation...")

	var event = GameEvent.new()
	assert(not event.is_cancelled(), "Event should not be cancelled by default")

	event.cancel()
	assert(event.is_cancelled(), "Event should be cancelled after cancel()")

	print("  ✓ Event cancellation works")

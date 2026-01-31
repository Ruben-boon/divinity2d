## Quick test script for Iron Skin relic
extends Node

func _ready():
	await get_tree().create_timer(0.5).timeout

	print("\n=== TESTING IRON SKIN RELIC ===\n")

	# Get the Knight from the scene
	var game_board = get_node_or_null("/root/Main/GameBoard")
	if not game_board:
		print("ERROR: GameBoard not found!")
		return

	var knight = game_board.get_node_or_null("Knight")
	if not knight:
		print("ERROR: Knight not found!")
		return

	print("Knight found: ", knight.unit_name)
	print("Knight relics: ", knight.get_relics())

	# Check if relics are equipped
	var relics = RelicManager.get_relics(knight)
	print("RelicManager reports ", relics.size(), " relics on Knight")
	for relic in relics:
		print("  - ", relic.relic_name, " (active: ", relic.is_active, ")")

	# Check modifiers
	print("\nChecking ModifierSystem...")
	ModifierSystem.debug_print_modifiers_for(knight)

	# Test damage query
	print("\nTesting damage reduction...")
	var base_damage = 100.0
	var target_context = {
		"owner": knight,
		"caster": null,
		"target": knight,
		"damage_type": "physical",
		"element": "physical"
	}

	var modified_damage = ModifierSystem.query_value(
		ModifierQuery.Type.DAMAGE_TAKEN,
		base_damage,
		target_context
	)

	print("Base damage: ", base_damage)
	print("Modified damage: ", modified_damage)
	print("Expected: 80 (20% reduction)")

	if abs(modified_damage - 80.0) < 0.1:
		print("✓ Iron Skin is working!")
	else:
		print("✗ Iron Skin is NOT working!")

	print("\n=== TEST COMPLETE ===\n")

	# Clean up
	queue_free()

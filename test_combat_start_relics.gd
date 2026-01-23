
## Test script for combat start relics (Vajra, Anchor, Bag of Marbles).
## Add this script to the GameBoard node to test relics automatically at game start.
extends Node


func _ready() -> void:
	print("\n=== COMBAT START RELICS TEST ===\n")

	# Wait for combat to fully initialize
	await get_tree().process_frame
	await get_tree().process_frame

	# Find GameBoard
	var game_board = _find_game_board()
	if not game_board:
		push_error("[Test] Could not find GameBoard!")
		return

	# Get all units
	var all_units = game_board.get_all_units()
	var player_units: Array[Unit] = []
	var enemy_units: Array[Unit] = []

	for unit in all_units:
		if unit.team == Unit.Team.PLAYER:
			player_units.append(unit)
		else:
			enemy_units.append(unit)

	if player_units.is_empty():
		push_error("[Test] No player units found!")
		return

	# Test 1: Equip Vajra to first player
	print("--- TEST 1: Vajra (Start with +1 Attack) ---")
	var player1 = player_units[0]
	var vajra = load("res://relics/Vajra.tres")
	RelicManager.equip_relic(player1, vajra)
	print("  Equipped Vajra to %s" % player1.unit_name)
	print("  Base attack: %d" % player1.attack)
	print("  Effective attack: %d (should be +1 at next combat)" % player1.get_effective_attack())

	# Test 2: Equip Anchor to second player (if exists)
	if player_units.size() > 1:
		print("\n--- TEST 2: Anchor (Start with defense buff) ---")
		var player2 = player_units[1]
		var anchor = load("res://relics/Anchor.tres")
		RelicManager.equip_relic(player2, anchor)
		print("  Equipped Anchor to %s" % player2.unit_name)
		print("  Will gain 30%% damage reduction at next combat start")

	# Test 3: Equip Bag of Marbles to third player (if exists)
	if player_units.size() > 2:
		print("\n--- TEST 3: Bag of Marbles (Vulnerable to all enemies) ---")
		var player3 = player_units[2]
		var bag = load("res://relics/BagOfMarbles.tres")
		RelicManager.equip_relic(player3, bag)
		print("  Equipped Bag of Marbles to %s" % player3.unit_name)
		print("  Will apply Vulnerable to %d enemies at next combat" % enemy_units.size())

	print("\n=== TEST SETUP COMPLETE ===")
	print("Relics will activate when combat starts!")
	print("Watch for debug messages when combat_started signal fires.\n")


## Helper function to find GameBoard in scene tree.
func _find_game_board() -> Node:
	var root = get_tree().root
	return _find_node_recursive(root, "GameBoard")


## Recursively search for a node by name.
func _find_node_recursive(node: Node, node_name: String) -> Node:
	if node.name == node_name:
		return node

	for child in node.get_children():
		var result = _find_node_recursive(child, node_name)
		if result:
			return result

	return null

## Bag of Marbles - At the start of each combat, apply 1 Vulnerable to ALL enemies.
## Classic StS relic demonstrating combat start debuff application.
class_name BagOfMarbles
extends Relic


func _on_activate() -> void:
	connect_event(EventBus.combat_started, _on_combat_started)


func _on_combat_started() -> void:
	# Need to wait a frame for combat to fully initialize
	await owner.get_tree().process_frame

	# Find GameBoard to get all enemy units
	var game_board = _find_game_board()
	if not game_board:
		push_error("[BagOfMarbles] Could not find GameBoard!")
		return

	# Get all units and filter for enemies
	var all_units = game_board.get_all_units()
	var enemies: Array[Unit] = []

	for unit in all_units:
		if unit.team != owner.team:
			enemies.append(unit)

	# Apply Vulnerable to all enemies
	for enemy in enemies:
		var vulnerable = VulnerableEffect.new(50, 2)
		enemy.add_status_effect(vulnerable)

		if OS.is_debug_build():
			print("[BagOfMarbles] Applied Vulnerable to %s" % enemy.unit_name)

	if OS.is_debug_build():
		print("[BagOfMarbles] Applied Vulnerable to %d enemies" % enemies.size())


## Helper function to find GameBoard in scene tree.
func _find_game_board() -> Node:
	# Start from owner and traverse up to find GameBoard
	var current = owner
	while current:
		if current.name == "GameBoard" or current.has_method("get_all_units"):
			return current
		current = current.get_parent()

	# If not found in parent chain, search from root
	var root = owner.get_tree().root
	return _find_node_by_type(root, "GameBoard")


## Recursively search for a node by name.
func _find_node_by_type(node: Node, node_name: String) -> Node:
	if node.name == node_name or node.has_method("get_all_units"):
		return node

	for child in node.get_children():
		var result = _find_node_by_type(child, node_name)
		if result:
			return result

	return null

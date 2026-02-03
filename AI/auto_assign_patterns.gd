@tool
extends EditorScript

## Auto-assigns default movement patterns to enemies in Main.tscn
## Run this from: Editor → Tools → Run Script

func _run():
	print("\n=== Auto-Assigning Movement Patterns ===\n")

	# Load pattern resources
	var chase_pattern = load("res://AI/MovementPatterns/ChasePattern.tres")
	var max_range_pattern = load("res://AI/MovementPatterns/MaxRangePattern.tres")
	var medium_projectile_pattern = load("res://AI/MovementPatterns/MediumProjectilePattern.tres")

	if not chase_pattern or not max_range_pattern or not medium_projectile_pattern:
		print("❌ ERROR: Could not load movement pattern resources!")
		print("   Make sure .tres files exist in AI/MovementPatterns/")
		return

	# Load Main scene
	var main_scene = load("res://Main.tscn")
	if not main_scene:
		print("❌ ERROR: Could not load Main.tscn!")
		return

	var root = main_scene.instantiate()
	var game_board = root.get_node_or_null("GameBoard")

	if not game_board:
		print("❌ ERROR: Could not find GameBoard in Main.tscn!")
		return

	var assigned_count = 0

	# Iterate through all children of GameBoard
	for child in game_board.get_children():
		if child is EnemyUnit:
			var enemy = child as EnemyUnit

			# Auto-assign based on attack_type
			var pattern = null
			var pattern_name = ""

			match enemy.attack_type:
				EnemyUnit.AttackType.MELEE:
					pattern = chase_pattern
					pattern_name = "ChasePattern"
				EnemyUnit.AttackType.RANGED_DIRECT:
					pattern = max_range_pattern
					pattern_name = "MaxRangePattern"
				EnemyUnit.AttackType.RANGED_PROJECTILE:
					pattern = medium_projectile_pattern
					pattern_name = "MediumProjectilePattern"

			if pattern:
				enemy.movement_pattern = pattern
				assigned_count += 1
				print("✅ %s → %s (attack_type: %d)" % [enemy.unit_name, pattern_name, enemy.attack_type])

	# Save the modified scene
	var packed_scene = PackedScene.new()
	packed_scene.pack(root)
	ResourceSaver.save(packed_scene, "res://Main.tscn")

	print("\n✅ Done! Assigned movement patterns to %d enemies" % assigned_count)
	print("   Saved changes to Main.tscn")
	print("\n=== Auto-Assignment Complete ===\n")

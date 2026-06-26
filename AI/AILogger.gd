## Comprehensive AI logging utility for battlefield visualization and decision analysis.
## Provides detailed context about enemy positions, obstacles, walkable cells, and AI reasoning.
class_name AILogger
extends RefCounted


## Helper: Pad string to specific length with spaces
static func _pad(text: String, length: int) -> String:
	var result = text.substr(0, length)  # Truncate if too long
	while result.length() < length:
		result += " "
	return result


## Print a battlefield map showing all units, obstacles, and walkable cells
static func log_battlefield_state(
	actor: Unit,
	game_state: GameState,
	walkable_cells: Array,
	title: String = "BATTLEFIELD STATE"
) -> void:
	if not OS.is_debug_build():
		return

	print("\n┌─────────────────────────────────────────────────────────────┐")
	print("│ %s" % _pad(title, 59))
	print("├─────────────────────────────────────────────────────────────┤")

	# Actor info
	print("│ ACTOR: %s at %s" % [_pad(actor.unit_name, 20), actor.cell])
	print("│   HP: %d/%d | Team: %s" % [
		actor.current_health,
		actor.max_health,
		"ENEMY" if actor.team == Unit.Team.ENEMY else "PLAYER"
	])

	if actor is EnemyUnit:
		var enemy_actor = actor as EnemyUnit
		print("│   Movement Pattern: %s" % (enemy_actor.movement_pattern.get_class() if enemy_actor.movement_pattern else "NONE"))
		print("│   Attack Type: %s | Range: %d" % [
			_get_attack_type_name(enemy_actor.attack_type),
			enemy_actor.attack_range
		])

	print("├─────────────────────────────────────────────────────────────┤")

	# Enemy units
	var enemies = game_state.player_units if actor.team == Unit.Team.ENEMY else game_state.enemy_units
	print("│ TARGETS (%d):" % enemies.size())
	for i in range(enemies.size()):
		var enemy = enemies[i]
		var distance = game_state.get_distance(actor.cell, enemy.cell)
		var status = " [DEAD]" if not enemy.is_alive() else ""
		var stealth = " [STEALTH]" if enemy.is_stealthed() else ""
		print("│   %d. %s at %s (dist: %d) HP: %d/%d%s%s" % [
			i + 1,
			_pad(enemy.unit_name, 15),
			enemy.cell,
			distance,
			enemy.current_health,
			enemy.max_health,
			status,
			stealth
		])

	print("├─────────────────────────────────────────────────────────────┤")

	# Allies
	var allies = game_state.enemy_units if actor.team == Unit.Team.ENEMY else game_state.player_units
	if allies.size() > 1:  # Exclude self
		print("│ ALLIES (%d):" % (allies.size() - 1))
		for ally in allies:
			if ally == actor:
				continue
			var distance = game_state.get_distance(actor.cell, ally.cell)
			print("│   - %s at %s (dist: %d) HP: %d/%d" % [
				_pad(ally.unit_name, 15),
				ally.cell,
				distance,
				ally.current_health,
				ally.max_health
			])

	print("├─────────────────────────────────────────────────────────────┤")
	print("│ MOVEMENT: %d walkable cells" % walkable_cells.size())

	# Show walkable cells in compact format
	if walkable_cells.size() <= 20:
		var cells_str = ""
		for cell in walkable_cells:
			cells_str += str(cell) + " "
		print("│   %s" % cells_str)
	else:
		print("│   (too many to display, showing bounds)")
		var min_x = INF
		var max_x = -INF
		var min_y = INF
		var max_y = -INF
		for cell in walkable_cells:
			min_x = min(min_x, cell.x)
			max_x = max(max_x, cell.x)
			min_y = min(min_y, cell.y)
			max_y = max(max_y, cell.y)
		print("│   Range: X[%.0f-%.0f] Y[%.0f-%.0f]" % [min_x, max_x, min_y, max_y])

	print("└─────────────────────────────────────────────────────────────┘\n")


## Log movement pattern decision with detailed reasoning
static func log_movement_decision(
	actor: Unit,
	target: Unit,
	actor_cell: Vector2,
	target_cell: Vector2,
	ideal_cell: Vector2,
	walkable_cells: Array,
	game_state: GameState,
	pattern_name: String
) -> void:
	if not OS.is_debug_build():
		return

	print("\n┌─────────────────────────────────────────────────────────────┐")
	print("│ MOVEMENT PATTERN: %s" % _pad(pattern_name, 42))
	print("├─────────────────────────────────────────────────────────────┤")
	print("│ Current Position: %s" % actor_cell)
	print("│ Target Position:  %s (%s)" % [target_cell, target.unit_name])
	print("│ Current Distance: %d cells" % game_state.get_distance(actor_cell, target_cell))
	print("├─────────────────────────────────────────────────────────────┤")
	print("│ IDEAL POSITION: %s" % ideal_cell)

	if ideal_cell == actor_cell:
		print("│   → Already at ideal position, staying put")
	elif ideal_cell == Vector2.INF:
		print("│   → No ideal position found")
	else:
		var new_distance = game_state.get_distance(ideal_cell, target_cell)
		print("│   → Move %d cells to reach ideal position" % game_state.get_distance(actor_cell, ideal_cell))
		print("│   → New distance to target: %d cells" % new_distance)

	print("└─────────────────────────────────────────────────────────────┘")


## Log action evaluation with reasons for success/failure
static func log_action_evaluation(
	action_name: String,
	priority: int,
	result: String,
	reason: String = ""
) -> void:
	if not OS.is_debug_build():
		return

	var symbol = "✓" if result == "SELECTED" else "✗"
	var color_code = "[SUCCESS]" if result == "SELECTED" else "[FAILED]"

	if reason.is_empty():
		print("  %s [P:%d] %s - %s" % [symbol, priority, action_name, result])
	else:
		print("  %s [P:%d] %s - %s: %s" % [symbol, priority, action_name, result, reason])


## Log tactical pathfinder scoring
static func log_tactical_scoring(
	cell: Vector2,
	can_attack: bool,
	distance_to_target: int,
	distance_to_ideal: int,
	score: float,
	reason: String = ""
) -> void:
	if not OS.is_debug_build():
		return

	var status = "✓" if can_attack else "✗"
	print("    %s %s | D_target:%d D_ideal:%d | Score:%.1f | %s" % [
		status, cell, distance_to_target, distance_to_ideal, score, reason
	])


## Log projectile path validation
static func log_projectile_validation(
	from_cell: Vector2,
	to_cell: Vector2,
	will_hit: bool,
	blocked_by: String = "",
	friendly_fire: bool = false
) -> void:
	if not OS.is_debug_build():
		return

	print("    [PROJECTILE] %s → %s" % [from_cell, to_cell])
	if will_hit and not friendly_fire:
		print("      ✓ Clear path, will hit target")
	elif blocked_by:
		print("      ✗ Blocked by %s" % blocked_by)
	elif friendly_fire:
		print("      ✗ Friendly unit in path")
	else:
		print("      ✗ Will miss target")


## Log ability condition checks
static func log_condition_check(
	condition_name: String,
	passed: bool,
	details: String = ""
) -> void:
	if not OS.is_debug_build():
		return

	var symbol = "✓" if passed else "✗"
	if details.is_empty():
		print("    %s Condition: %s" % [symbol, condition_name])
	else:
		print("    %s Condition: %s (%s)" % [symbol, condition_name, details])


## Log final action selection summary
static func log_action_summary(
	selected_actions: Array[AIAction],
	budget_used: int,
	budget_total: int
) -> void:
	if not OS.is_debug_build():
		return

	print("\n┌─────────────────────────────────────────────────────────────┐")
	print("│ ACTION SUMMARY: %d actions selected (Budget: %d/%d)" % [
		selected_actions.size(), budget_used, budget_total
	])
	print("├─────────────────────────────────────────────────────────────┤")

	for i in range(selected_actions.size()):
		var action = selected_actions[i]
		print("│ %d. [Cost:%d] %s" % [i + 1, action.cost, action.get_description()])

		if action.move_to_cell != Vector2.INF:
			print("│    → Move to: %s" % action.move_to_cell)
		if action.target_cell != Vector2.INF:
			print("│    → Target: %s" % action.target_cell)

	if selected_actions.is_empty():
		print("│ (No actions selected - unable to find valid moves)")

	print("└─────────────────────────────────────────────────────────────┘\n")


## Helper: Get attack type name
static func _get_attack_type_name(attack_type) -> String:
	match attack_type:
		0: return "MELEE"
		1: return "RANGED_DIRECT"
		2: return "RANGED_PROJECTILE"
	return "UNKNOWN"

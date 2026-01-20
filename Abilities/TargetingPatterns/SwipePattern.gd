## Targeting pattern for Swipe ability.
## Finds positions where the caster can hit 2 player units that are:
## - Adjacent to each other, OR
## - Adjacent with 1 space between them (3 cells in a line)
##
## This pattern is POSITION-BASED, meaning:
## - get_valid_targets() returns cells where the caster should MOVE TO
## - get_affected_cells() returns the 2 enemy cells that will be hit from that position
##
## ✅ SELF-CONTAINED: All Swipe logic is in this single component.
## - Targeting geometry (which pairs of players can be swiped)
## - Position calculation (where to stand to hit a pair)
## - Movement detection (returns_positions = true)
## - Affected cell calculation (who gets hit)
class_name SwipePattern
extends TargetingPattern


## ✅ EXPLICIT INTERFACE: Declare this is a position-based pattern.
## This eliminates the need for heuristics elsewhere in the codebase.
func returns_positions() -> bool:
	return true  # This pattern returns movement positions, not targets


## Returns all cells within movement range where the caster can hit 2 player units.
## This is unique: instead of returning target cells, it returns POSITION cells for the caster.
func get_valid_targets(caster_cell: Vector2, caster: Unit, game_state: GameState, max_range: int) -> Array[Vector2]:
	print("========================================")
	print("SWIPE PATTERN GET VALID TARGETS CALLED!")
	print("========================================")
	print("[SwipePattern] === get_valid_targets called ===")
	print("  Caster: %s at %s" % [caster.unit_name, caster_cell])

	var valid_positions: Array[Vector2] = []

	# Use caster's movement range (not ability range)
	var movement_range = caster.get_effective_move_range()
	print("  Movement range: %d" % movement_range)

	# Find all pairs of player units
	var player_pairs = _find_player_pairs(game_state)
	print("  Found %d player pairs" % player_pairs.size())

	# For each pair, find positions where we can hit both
	for i in range(player_pairs.size()):
		var pair = player_pairs[i]
		var player1_cell = pair[0]
		var player2_cell = pair[1]
		print("  Pair %d: %s and %s" % [i, player1_cell, player2_cell])

		# Get cells where we can stand to hit both targets
		var attack_positions = _find_attack_positions_for_pair(player1_cell, player2_cell, game_state)
		print("    Found %d attack positions for this pair" % attack_positions.size())

		# Filter positions by movement range from caster
		for pos in attack_positions:
			var distance = is_within_range(caster_cell, pos, movement_range)
			print("      Position %s: distance check = %s" % [pos, distance])
			if distance:
				if not valid_positions.has(pos):
					valid_positions.append(pos)
					print("        ✅ Added to valid positions!")

	print("  Total valid positions: %d" % valid_positions.size())
	return valid_positions


## Returns the 2 enemy cells that will be hit when using Swipe.
## For Swipe, target_cell is the POSITION where the caster will stand to attack.
## During visualization (before movement), caster_cell != target_cell.
## During execution (after movement), caster_cell == target_cell.
## We ALWAYS use target_cell as the attack position (where the ability will execute from).
func get_affected_cells(target_cell: Vector2, caster_cell: Vector2, game_state: GameState) -> Array[Vector2]:
	print("========================================")
	print("SWIPE PATTERN GET AFFECTED CELLS CALLED!")
	print("========================================")
	print("[SwipePattern] === get_affected_cells called ===")
	print("  target_cell: %s" % target_cell)
	print("  caster_cell: %s" % caster_cell)

	var affected: Array[Vector2] = []

	# Use target_cell (where the unit will stand when ability executes)
	# This is critical for visualization - we show what WILL happen after movement
	var attack_position = target_cell
	print("  attack_position: %s" % attack_position)

	# Find which pair of enemies can be hit from this position
	var player_pairs = _find_player_pairs(game_state)
	print("  Found %d player pairs" % player_pairs.size())

	for pair in player_pairs:
		var player1_cell = pair[0]
		var player2_cell = pair[1]
		print("  Testing pair: %s and %s" % [player1_cell, player2_cell])

		# Check if both enemies are within swipe range from attack position
		if _can_hit_both_from_position(attack_position, player1_cell, player2_cell):
			print("    ✅ Can hit both!")
			affected.append(player1_cell)
			affected.append(player2_cell)
			break  # Only hit one pair
		else:
			print("    ❌ Cannot hit both")

	print("  Total affected cells: %d" % affected.size())
	return affected


## Finds all pairs of player units that are valid swipe targets.
## Pairs must be adjacent or adjacent-with-1-gap.
func _find_player_pairs(game_state: GameState) -> Array:
	var pairs = []
	var players = game_state.player_units
	print("    [_find_player_pairs] Checking %d player units" % players.size())

	# Check all pairs
	for i in range(players.size()):
		for j in range(i + 1, players.size()):
			var p1 = players[i].cell
			var p2 = players[j].cell
			print("      Checking pair: %s at %s, %s at %s" % [players[i].unit_name, p1, players[j].unit_name, p2])

			# Check if they form a valid swipe pattern
			if _is_valid_swipe_pair(p1, p2):
				print("        ✅ Valid swipe pair!")
				pairs.append([p1, p2])
			else:
				print("        ❌ Not a valid swipe pair")

	return pairs


## Checks if two cells are valid for a swipe (adjacent or 1-gap adjacent).
func _is_valid_swipe_pair(cell1: Vector2, cell2: Vector2) -> bool:
	var dx = abs(cell2.x - cell1.x)
	var dy = abs(cell2.y - cell1.y)
	print("          dx=%d, dy=%d" % [dx, dy])

	# Must be in a line (horizontal, vertical, or diagonal)
	var is_horizontal = (dy == 0 and dx <= 2)
	var is_vertical = (dx == 0 and dy <= 2)
	var is_diagonal = (dx == dy and dx <= 2)

	print("          horizontal=%s, vertical=%s, diagonal=%s" % [is_horizontal, is_vertical, is_diagonal])

	return is_horizontal or is_vertical or is_diagonal


## Finds all cells where the caster can stand to hit both targets with a swipe.
func _find_attack_positions_for_pair(target1: Vector2, target2: Vector2, game_state: GameState) -> Array[Vector2]:
	print("      [_find_attack_positions_for_pair] Finding positions to hit %s and %s" % [target1, target2])
	var positions: Array[Vector2] = []

	# Calculate the direction vector between targets
	var dir = (target2 - target1).normalized()
	print("        Direction vector: %s" % [dir])

	# Get perpendicular directions (swipe from the sides)
	var perpendicular_dirs = _get_perpendicular_directions(target1, target2)
	print("        Perpendicular directions: %s" % [perpendicular_dirs])

	# Check positions perpendicular to the line between targets
	for perp_dir in perpendicular_dirs:
		# Check cells adjacent to target1 in perpendicular direction
		var pos1 = target1 + perp_dir
		print("        Testing perp pos1: %s" % pos1)
		if game_state.grid.is_within_bounds(pos1):
			if _can_hit_both_from_position(pos1, target1, target2):
				print("          ✅ Can hit both from %s" % pos1)
				positions.append(pos1)
			else:
				print("          ❌ Cannot hit both from %s" % pos1)

		# Check cells adjacent to target2 in perpendicular direction
		var pos2 = target2 + perp_dir
		print("        Testing perp pos2: %s" % pos2)
		if game_state.grid.is_within_bounds(pos2):
			if _can_hit_both_from_position(pos2, target1, target2):
				if not positions.has(pos2):
					print("          ✅ Can hit both from %s" % pos2)
					positions.append(pos2)

	# Also check positions along the line (before target1 and after target2)
	var line_dir = (target2 - target1).normalized()
	var pos_before = target1 - line_dir
	var pos_after = target2 + line_dir

	print("        Testing inline pos_before: %s" % pos_before)
	if game_state.grid.is_within_bounds(pos_before):
		if _can_hit_both_from_position(pos_before, target1, target2):
			if not positions.has(pos_before):
				print("          ✅ Can hit both from %s" % pos_before)
				positions.append(pos_before)

	print("        Testing inline pos_after: %s" % pos_after)
	if game_state.grid.is_within_bounds(pos_after):
		if _can_hit_both_from_position(pos_after, target1, target2):
			if not positions.has(pos_after):
				print("          ✅ Can hit both from %s" % pos_after)
				positions.append(pos_after)

	print("        Total attack positions found: %d" % positions.size())
	return positions


## Gets perpendicular direction vectors based on the line between two cells.
func _get_perpendicular_directions(cell1: Vector2, cell2: Vector2) -> Array[Vector2]:
	var dirs: Array[Vector2] = []

	var dx = cell2.x - cell1.x
	var dy = cell2.y - cell1.y

	if dx == 0:  # Vertical line
		dirs.append(Vector2.LEFT)
		dirs.append(Vector2.RIGHT)
	elif dy == 0:  # Horizontal line
		dirs.append(Vector2.UP)
		dirs.append(Vector2.DOWN)
	else:  # Diagonal line
		# For diagonal, perpendicular is the other diagonal
		if dx * dy > 0:  # Positive slope
			dirs.append(Vector2(-1, 1))  # Down-left
			dirs.append(Vector2(1, -1))  # Up-right
		else:  # Negative slope
			dirs.append(Vector2(1, 1))   # Down-right
			dirs.append(Vector2(-1, -1)) # Up-left

	return dirs


## Checks if both targets can be hit with a swipe from the given position.
## Swipe hits cells within 1 Manhattan distance in a ~180 degree arc.
func _can_hit_both_from_position(position: Vector2, target1: Vector2, target2: Vector2) -> bool:
	var dist1 = abs(target1.x - position.x) + abs(target1.y - position.y)
	var dist2 = abs(target2.x - position.x) + abs(target2.y - position.y)

	# Both targets must be adjacent (distance 1) or diagonal (max distance 1.4 ~ treated as reachable)
	var max_dist = 2  # Allow for diagonal attacks (manhattan distance of diagonal is 2)

	if dist1 > max_dist or dist2 > max_dist:
		return false

	# Check that targets are in a sweeping arc (not behind the caster)
	# This is simplified: just check both are reachable
	return true

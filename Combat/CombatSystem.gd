## Combat system utility functions for range/LOS checking.
## Actual damage is dealt through Intents (enemies) and Abilities (players).
class_name CombatSystem
extends Node


## Calculates predicted damage (for AI decision-making).
## Returns intent damage (attack stat), not ability damage.
func predict_damage(attacker: Unit, defender: Unit) -> Dictionary:
	var damage = attacker.get_effective_attack()

	return {
		"damage": damage,
		"will_kill": damage >= defender.current_health
	}


## Checks if attacker can reach defender for attack.
## NOTE: Only works with EnemyUnit (requires attack_range property).
## PlayerUnit uses abilities for attacks instead.
func can_attack(attacker: Unit, defender: Unit, game_state: GameState) -> bool:
	# PlayerUnit doesn't use basic attacks
	if not attacker is EnemyUnit:
		return false

	# Same team check
	if attacker.team == defender.team:
		return false

	# Range check (using EnemyUnit's attack_range)
	# For projectile attacks, use diagonal-aware distance (matches intent validation)
	var distance: int
	if attacker.attack_type == EnemyUnit.AttackType.RANGED_PROJECTILE:
		distance = game_state.get_diagonal_distance(attacker.cell, defender.cell)
	else:
		distance = game_state.get_distance(attacker.cell, defender.cell)

	if distance > attacker.attack_range:
		return false

	# Alive check
	if not defender.is_alive():
		return false

	# Line of sight check for ranged attacks (range > 1)
	if attacker.attack_range > 1:
		if not has_line_of_sight(attacker, defender, game_state):
			return false

	return true


## Checks if attacker has line of sight to target (for projectile attacks).
## Line of sight requires:
## - Straight line (horizontal/vertical) OR diagonal line (45°)
## - No living units blocking the path between attacker and target
func has_line_of_sight(attacker: Unit, target: Unit, game_state: GameState) -> bool:
	# Check if path is valid (straight or diagonal)
	if not _is_valid_line(attacker.cell, target.cell):
		return false

	# Get all cells between attacker and target
	var cells_in_path = _get_cells_in_line(attacker.cell, target.cell)

	# Check if any living unit is blocking the path
	for cell in cells_in_path:
		if game_state.is_cell_occupied(cell):
			var blocking_unit = game_state.get_unit_at(cell)
			if blocking_unit and blocking_unit.is_alive():
				return false  # Line of sight blocked

	return true  # Clear line of sight


## Checks if the line between two cells is a diagonal line (45° angle).
func _is_diagonal_line(from: Vector2, to: Vector2) -> bool:
	var dx = abs(to.x - from.x)
	var dy = abs(to.y - from.y)
	# Diagonal line has equal dx and dy (45° angle)
	return dx == dy and dx > 0


## Checks if the line between two cells is straight (horizontal/vertical) or diagonal.
func _is_valid_line(from: Vector2, to: Vector2) -> bool:
	var dx = abs(to.x - from.x)
	var dy = abs(to.y - from.y)

	# Straight horizontal line
	if dy == 0:
		return true

	# Straight vertical line
	if dx == 0:
		return true

	# Diagonal line (45° angle)
	if dx == dy:
		return true

	return false


## Gets all cells between two points (excluding start and end points).
## Used for line of sight checking.
func _get_cells_in_line(from: Vector2, to: Vector2) -> Array[Vector2]:
	var cells: Array[Vector2] = []

	var dx = to.x - from.x
	var dy = to.y - from.y
	var steps = int(max(abs(dx), abs(dy)))

	# No cells in between if adjacent
	if steps <= 1:
		return cells

	# Calculate step direction
	var step_x = sign(dx)
	var step_y = sign(dy)

	# Walk along the line, excluding start and end points
	var current = from
	for i in range(1, steps):
		current = Vector2(from.x + step_x * i, from.y + step_y * i)
		cells.append(current)

	return cells


## Gets all units the attacker can attack.
func get_attackable_targets(attacker: Unit, game_state: GameState) -> Array[Unit]:
	var targets: Array[Unit] = []

	# Get enemy units
	var enemies = game_state.enemy_units if attacker.team == Unit.Team.PLAYER else game_state.player_units

	for enemy in enemies:
		if can_attack(attacker, enemy, game_state):
			targets.append(enemy)

	return targets

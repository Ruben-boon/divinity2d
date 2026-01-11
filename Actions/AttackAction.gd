## Attack action - basic melee/ranged attack.
## Will be expanded with CombatSystem in Phase 2.
class_name AttackAction
extends Action

## Attack range (1 = melee, >1 = ranged).
@export var attack_range: int = 1
## Base damage for this attack.
@export var base_damage: int = 10


func _init(range: int = 1, damage: int = 10) -> void:
	action_name = "Attack"
	description = "Attack an enemy unit"
	attack_range = range
	base_damage = damage


## Check if actor can attack target.
func can_execute(actor: Unit, target: Variant, game_state: GameState) -> bool:
	if not target is Unit:
		return false

	var target_unit = target as Unit

	# Can't attack allies
	if target_unit.team == actor.team:
		return false

	# Can't attack self
	if target_unit == actor:
		return false

	# Check if target is alive
	if not target_unit.is_alive():
		return false

	# Check if target is in range
	var distance = game_state.get_distance(actor.cell, target_unit.cell)
	if distance > attack_range:
		return false

	return true


## Returns all units in attack range.
func get_valid_targets(actor: Unit, game_state: GameState) -> Array:
	var targets: Array = []

	# Get all enemy units
	var enemies = game_state.enemy_units if actor.team == Unit.Team.PLAYER else game_state.player_units

	for enemy in enemies:
		if can_execute(actor, enemy, game_state):
			targets.append(enemy)

	return targets


## Execute attack (basic implementation - will be improved with CombatSystem).
func execute(actor: Unit, target: Variant, game_board: GameBoard) -> void:
	if not target is Unit:
		push_error("AttackAction: target must be Unit")
		return

	var defender = target as Unit

	# Build game state for validation
	var game_state = GameState.new(game_board._get_all_units(), game_board.grid, 0)

	# Validate attack
	if not can_execute(actor, defender, game_state):
		EventBus.emit_signal("ability_failed", actor, action_name, "Invalid attack target")
		return

	# Emit attack started event
	EventBus.emit_signal("attack_started", actor, defender)

	# Simple damage calculation (will be replaced by CombatSystem)
	var damage = base_damage
	var is_critical = randf() < 0.1  # 10% crit chance

	if is_critical:
		damage = int(damage * 1.5)
		EventBus.emit_signal("critical_hit", actor, defender, damage)

	# Apply damage
	defender.take_damage(damage, actor)

	# Emit events (note: unit_damaged is emitted in Unit.take_damage via EventBus)
	EventBus.emit_signal("attack_hit", actor, defender, damage, is_critical)

	print("[Combat] ", actor.unit_name, " attacks ", defender.unit_name, " for ", damage, " damage", " (CRIT!)" if is_critical else "")

	# Check if defender died
	if not defender.is_alive():
		print("[Combat] ", defender.unit_name, " was defeated!")


## Preview shows predicted damage.
func get_preview_info(actor: Unit, target: Variant, game_state: GameState) -> Dictionary:
	var info = super.get_preview_info(actor, target, game_state)

	if target is Unit:
		var defender = target as Unit
		info["damage"] = base_damage
		info["target_hp"] = str(defender.current_health, "/", defender.max_health)
		info["will_kill"] = base_damage >= defender.current_health

	return info


## High AI priority for attacking low-HP enemies.
func get_ai_priority(actor: Unit, target: Variant, game_state: GameState) -> float:
	if not target is Unit:
		return 0.0

	var defender = target as Unit
	var health_ratio = float(defender.current_health) / float(defender.max_health)

	# Base priority
	var priority = 0.6

	# Prioritize low-HP enemies (finish them off)
	if health_ratio < 0.3:
		priority += 0.3

	# Prioritize if we can kill in one hit
	if base_damage >= defender.current_health:
		priority += 0.2

	return min(priority, 1.0)

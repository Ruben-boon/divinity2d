## Attack action - attacks an enemy unit using CombatSystem.
class_name AttackAction
extends Action

## Reference to combat system (set by GameBoard).
var combat_system: CombatSystem


func _init() -> void:
	action_name = "Attack"
	description = "Attack an enemy unit"


## Check if actor can attack target.
func can_execute(actor: Unit, target: Variant, game_state: GameState) -> bool:
	if not target is Unit:
		return false

	if not combat_system:
		push_error("AttackAction: combat_system not set!")
		return false

	return combat_system.can_attack(actor, target as Unit, game_state)


## Returns all units in attack range.
func get_valid_targets(actor: Unit, game_state: GameState) -> Array:
	if not combat_system:
		return []

	return combat_system.get_attackable_targets(actor, game_state)


## Execute attack using CombatSystem.
func execute(actor: Unit, target: Variant, game_board: GameBoard) -> void:
	if not target is Unit:
		push_error("AttackAction: target must be Unit")
		return

	if not combat_system:
		push_error("AttackAction: combat_system not set!")
		return

	var defender = target as Unit

	# Build game state for validation
	var game_state = GameState.new(game_board._get_all_units(), game_board.grid, 0)

	# Validate attack
	if not can_execute(actor, defender, game_state):
		EventBus.emit_signal("ability_failed", actor, action_name, "Invalid attack target")
		return

	# Execute attack through combat system
	var result = combat_system.execute_attack(actor, defender)

	# Combat system handles all event emission and damage application


## Preview shows predicted damage.
func get_preview_info(actor: Unit, target: Variant, game_state: GameState) -> Dictionary:
	var info = super.get_preview_info(actor, target, game_state)

	if target is Unit and combat_system:
		var defender = target as Unit
		var prediction = combat_system.predict_damage(actor, defender)

		info.merge(prediction)
		info["target_hp"] = str(defender.current_health, "/", defender.max_health)

	return info


## High AI priority for attacking low-HP enemies.
func get_ai_priority(actor: Unit, target: Variant, game_state: GameState) -> float:
	if not target is Unit or not combat_system:
		return 0.0

	var defender = target as Unit
	var health_ratio = float(defender.current_health) / float(defender.max_health)

	# Get damage prediction
	var prediction = combat_system.predict_damage(actor, defender)

	# Base priority
	var priority = 0.6

	# Prioritize low-HP enemies (finish them off)
	if health_ratio < 0.3:
		priority += 0.3

	# Prioritize if we can kill in one hit
	if prediction.might_kill:
		priority += 0.2

	# Even higher if guaranteed kill
	if prediction.will_kill:
		priority += 0.1

	# Consider hit chance (prefer high accuracy attacks)
	priority *= (prediction.hit_chance / 100.0)

	return min(priority, 1.0)

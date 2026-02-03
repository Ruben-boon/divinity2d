## Specialized ability that creates RangedProjectileIntent (like old basic attacks).
## This ensures the ability uses the projectile path indicator and opportunity attack mechanics.
class_name RangedProjectileAttackAbility
extends Ability


## Override to create RangedProjectileIntent instead of AbilityIntent
## This is called by IntentCandidate when creating intents for this ability
func create_intent_for_target(caster: Unit, target_cell: Vector2, game_board: Node) -> Intent:
	# Estimate damage for the intent
	var estimated_damage = _estimate_intent_damage(caster, target_cell)

	# Create RangedProjectileIntent (same as old basic attack system)
	var intent = RangedProjectileIntent.new(caster, target_cell, estimated_damage)

	# Need game state to calculate projectile path
	var game_state = _get_game_state(game_board)
	if game_state:
		intent.cached_game_state = game_state
		intent.projectile_path = intent.calculate_projectile_path(game_state)

	if OS.is_debug_build():
		print("[RangedProjectileAttackAbility] %s created RangedProjectileIntent at %s (damage: %d, path: %d cells)" % [
			ability_name, target_cell, estimated_damage, intent.projectile_path.size()
		])

	return intent


## Estimate damage for intent preview
func _estimate_intent_damage(caster: Unit, target_cell: Vector2) -> int:
	var total_damage = 0

	for effect in effects:
		if effect is DamageEffect:
			# DamageEffect uses 'amount' not 'base_damage'
			var base = effect.amount

			# Check if it scales with attack
			if effect.scales_with_stat == "attack" or ("physical" in tags):
				base += caster.get_effective_attack()
			elif effect.scales_with_stat == "magic_attack" or ("magical" in tags):
				base += caster.get_effective_magic_attack() if caster.has_method("get_effective_magic_attack") else 0

			total_damage += base

	return total_damage


## Helper: Get game state from game board
func _get_game_state(game_board: Node) -> GameState:
	if not game_board:
		return null

	# GameBoard has a method to get current units
	if game_board.has_method("get_all_units"):
		var units = game_board.get_all_units()
		var grid = game_board.grid
		var round = game_board.turn_manager.round_number if game_board.has_node("TurnManager") else 1
		return GameState.new(units, grid, round)

	return null


## Helper: Check if this ability should create special intent type
func uses_custom_intent() -> bool:
	return true

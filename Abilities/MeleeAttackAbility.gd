## Specialized ability that creates MeleeIntent (like old basic attacks).
## This ensures the ability uses the red melee indicator and opportunity attack mechanics.
class_name MeleeAttackAbility
extends Ability


## Override to create MeleeIntent instead of AbilityIntent
## This is called by IntentCandidate when creating intents for this ability
func create_intent_for_target(caster: Unit, target_cell: Vector2, game_board: Node) -> Intent:
	# Estimate damage for the intent
	var estimated_damage = _estimate_intent_damage(caster, target_cell)

	# Create MeleeIntent (same as old basic attack system)
	var intent = MeleeIntent.new(caster, target_cell, estimated_damage)

	if OS.is_debug_build():
		print("[MeleeAttackAbility] %s created MeleeIntent at %s (damage: %d)" % [
			ability_name, target_cell, estimated_damage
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


## Helper: Check if this ability should create special intent type
func uses_custom_intent() -> bool:
	return true

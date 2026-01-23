## Represents a potential intent before it's created.
## Used for scoring and comparing different intent options.
class_name IntentCandidate
extends RefCounted

enum Type {
	ABILITY,
	MELEE_ATTACK,
	RANGED_DIRECT,
	RANGED_PROJECTILE
}

var type: Type
var caster: EnemyUnit
var target_cell: Vector2
var score: float = 0.0
var priority: int = 0  # IntentPlanner.IntentPriority

# Ability-specific
var ability: Ability = null
var ability_index: int = -1

# Threat metrics
var damage_potential: int = 0
var targets_hit: int = 0
var can_kill: bool = false
var is_control: bool = false

# Cached for intent creation
var game_state: GameState = null
var game_board = null


func create_intent() -> Intent:
	match type:
		Type.ABILITY:
			return AbilityIntent.new(caster, ability, ability_index, target_cell, game_board)

		Type.MELEE_ATTACK:
			return MeleeIntent.new(caster, target_cell, damage_potential)

		Type.RANGED_DIRECT:
			return RangedDirectIntent.new(caster, target_cell, damage_potential)

		Type.RANGED_PROJECTILE:
			var intent = RangedProjectileIntent.new(caster, target_cell, damage_potential)
			intent.cached_game_state = game_state
			intent.projectile_path = intent.calculate_projectile_path(game_state)
			return intent

	return null

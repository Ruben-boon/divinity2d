## AI-controlled enemy unit with intent system.
## Extends base Unit with enemy-specific features.
@tool
class_name EnemyUnit
extends Unit

## Attack types for intent system
enum AttackType {
	MELEE,              # Adjacent tile attacks (range 1)
	RANGED_DIRECT,      # Line of sight, ignores blocking units
	RANGED_PROJECTILE   # Physical projectile, blocked by first unit in path
}

@export_group("AI")
## AI behavior for enemy units (new modular system).
## If null, uses legacy enum-based system (aggressive by default).
@export var ai_behavior: AIBehavior = null

@export_group("Attack & Intent")
## Attack range in cells (1 = melee, >1 = ranged).
@export var attack_range: int = 1
## Attack type determines intent visualization.
@export var attack_type: AttackType = AttackType.MELEE
## Damage dealt by intent attacks (base damage before calculations).
@export var attack_damage: int = 20

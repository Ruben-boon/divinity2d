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
## AI personality scorer (AggressiveScorer, DefensiveScorer, ControlScorer).
## Set in editor to customize enemy behavior. If null, uses default from GameBoard.
@export var ai_scorer_type: String = ""  # "Aggressive", "Defensive", "Control"

@export_group("Attack & Intent")
## Attack range in cells (1 = melee, >1 = ranged).
@export var attack_range: int = 1
## Attack type determines intent visualization.
@export var attack_type: AttackType = AttackType.MELEE
## NOTE: Damage is now calculated from the base 'attack' stat (inherited from Unit)
## Intent damage = get_effective_attack() (which includes status effect modifiers)

@export_group("Special Abilities")
## Optional special abilities for this enemy (cooldown-based).
## Enemies will use these when available, otherwise fall back to basic attack.
@export var abilities: Array[Ability]
## Max ability slots for organization (doesn't limit array).
@export var max_ability_slots: int = 2

@export_group("Action Budget")
## How many actions this enemy can take per turn.
## Each action costs 1 point: movement, instant ability, or attack intent.
## 1 = Weakest (only move OR ability OR attack)
## 2 = Weak (can do 2 things: move+attack, ability+attack, move+ability)
## 3 = Standard (can do 3 things: move+ability+attack, or dig+ability+attack)
## 4 = Strong (can do 4 things: very dangerous, multiple combos)
@export var action_budget: int = 2

## Tracks ability cooldowns (ability index -> remaining turns).
var ability_cooldowns: Dictionary = {}
## Tracks remaining actions this turn
var remaining_actions: int = 0


## Initialize properties.
func _init() -> void:
	# Initialize abilities array if null
	if abilities == null:
		abilities = []


## Initialize ability cooldowns.
func _ready() -> void:
	super._ready()
	# Ensure abilities array exists
	if abilities == null:
		abilities = []
	_initialize_ability_cooldowns()


## Set up cooldown tracking for all abilities.
func _initialize_ability_cooldowns() -> void:
	ability_cooldowns.clear()
	for i in range(abilities.size()):
		ability_cooldowns[i] = 0


## Reduce all ability cooldowns by 1 (call at start of turn).
func tick_ability_cooldowns() -> void:
	for ability_index in ability_cooldowns.keys():
		if ability_cooldowns[ability_index] > 0:
			ability_cooldowns[ability_index] -= 1


## Check if an ability is ready to use.
func is_ability_ready(ability_index: int) -> bool:
	if ability_index < 0 or ability_index >= abilities.size():
		return false
	return ability_cooldowns.get(ability_index, 0) == 0


## Set ability on cooldown after use.
func set_ability_cooldown(ability_index: int) -> void:
	if ability_index >= 0 and ability_index < abilities.size():
		var ability = abilities[ability_index]
		ability_cooldowns[ability_index] = ability.cooldown_turns


## Reset action budget at start of turn.
func reset_action_budget() -> void:
	remaining_actions = action_budget


## Consume 1 action (simplified system - everything costs 1).
## Returns true if action was consumed, false if not enough actions remaining.
func consume_action(cost: int = 1) -> bool:
	if cost > remaining_actions:
		return false  # Not enough actions

	remaining_actions -= cost
	return true


## Check if enemy can still take actions.
func has_actions_remaining() -> bool:
	return remaining_actions > 0

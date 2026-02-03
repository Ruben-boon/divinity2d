## Player-controlled unit with ability and action point system.
## Extends base Unit with player-specific features.
@tool
class_name PlayerUnit
extends Unit

## ===== ACTION POINT SYSTEM =====
@export_group("Action Points")
## Maximum action points per turn (movement + abilities).
@export var max_action_points: int = 7
## Current action points available this turn.
var current_action_points: int = 7

@export_group("Abilities")
## All abilities this unit has learned (includes basic attack).
@export var abilities: Array[Ability] = []
## Maximum number of ability slots.
@export var max_ability_slots: int = 4

@export_group("Relics")
## Relics equipped to this unit (assigned in editor).
@export var starting_relics: Array[Relic] = []
## Maximum number of relic slots.
@export var max_relic_slots: int = 3

@export_group("Card System")
## Maximum number of cards in hand (can be increased by upgrades/relics).
## NOTE: This is now set on the shared TeamCardDeck, not per-unit
@export var hand_size: int = 5

## Reference to shared team card deck (set by TurnManager).
## All player units share the same deck for the round.
var team_card_deck: TeamCardDeck = null


func _ready() -> void:
	super._ready()

	# Initialize action points to max
	current_action_points = max_action_points

	# Equip starting relics
	for relic in starting_relics:
		if relic:
			RelicManager.equip_relic(self, relic)

	# NOTE: Card deck is now managed by TurnManager as a shared TeamCardDeck
	# team_card_deck will be set by TurnManager.initialize()


## Restores action points to maximum at the start of turn.
func restore_action_points() -> void:
	current_action_points = max_action_points
	if OS.is_debug_build():
		print("[PlayerUnit] ", unit_name, " restored AP: ", current_action_points, "/", max_action_points)


## Spends action points (for movement or abilities).
## Returns true if successful, false if not enough AP.
func spend_action_points(amount: int) -> bool:
	if amount > current_action_points:
		return false

	current_action_points -= amount
	if OS.is_debug_build():
		print("[PlayerUnit] ", unit_name, " spent ", amount, " AP. Remaining: ", current_action_points, "/", max_action_points)

	# Emit event for UI updates
	EventBus.emit_signal("action_points_changed", self, current_action_points, max_action_points)
	return true


## Checks if unit can afford an action point cost.
func can_afford(cost: int) -> bool:
	return current_action_points >= cost


## Ticks down cooldowns on all abilities.
func tick_ability_cooldowns() -> void:
	for ability in abilities:
		if ability:  # Skip null/empty ability slots
			ability.tick_cooldown()


## Checks if unit can use a specific ability.
func can_use_ability(ability: Ability, game_state: GameState) -> bool:
	return ability.can_use(self, game_state)


## Gets all usable abilities for this unit.
func get_usable_abilities(game_state: GameState) -> Array[Ability]:
	var usable: Array[Ability] = []
	for ability in abilities:
		if ability and can_use_ability(ability, game_state):
			usable.append(ability)
	return usable


## Adds an ability to this unit's ability list.
func learn_ability(ability: Ability) -> bool:
	if abilities.size() >= max_ability_slots:
		push_warning("[PlayerUnit] ", unit_name, " cannot learn more abilities (max: ", max_ability_slots, ")")
		return false

	abilities.append(ability)
	EventBus.ability_learned.emit(self, ability)

	if OS.is_debug_build():
		print("[PlayerUnit] ", unit_name, " learned ability: ", ability.ability_name)

	return true


## Removes an ability from this unit.
func forget_ability(ability: Ability) -> bool:
	var index = abilities.find(ability)
	if index == -1:
		return false

	abilities.remove_at(index)

	if OS.is_debug_build():
		print("[PlayerUnit] ", unit_name, " forgot ability: ", ability.ability_name)

	return true


## ===== RELIC MANAGEMENT =====

## Equips a relic to this unit.
func equip_relic(relic: Relic) -> bool:
	if RelicManager.get_relic_count(self) >= max_relic_slots:
		push_warning("[PlayerUnit] ", unit_name, " cannot equip more relics (max: ", max_relic_slots, ")")
		return false

	RelicManager.equip_relic(self, relic)
	return true


## Unequips a relic from this unit.
func unequip_relic(relic: Relic) -> bool:
	if not RelicManager.has_relic(self, relic):
		return false

	RelicManager.unequip_relic(self, relic)
	return true


## Gets all relics equipped to this unit.
func get_relics() -> Array[Relic]:
	return RelicManager.get_relics(self)


## Checks if this unit has a specific relic.
func has_relic(relic: Relic) -> bool:
	return RelicManager.has_relic(self, relic)


## Checks if this unit has a relic with a specific tag.
func has_relic_tag(tag: String) -> bool:
	return RelicManager.has_relic_with_tag(self, tag)

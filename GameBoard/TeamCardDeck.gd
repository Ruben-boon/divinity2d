## Manages a shared card deck for an entire team (all player units)
## Cards are drawn at the start of each round and persist across all units' turns
class_name TeamCardDeck
extends RefCounted

## ===== CONFIGURATION =====
## Maximum number of cards in hand
var hand_size: int = 5

## ===== CARD PILES =====
## Cards available to draw
var draw_pile: Array[Ability] = []
## Cards currently in hand (usable this round by ANY player unit)
var hand: Array[Ability] = []
## Used cards (will be shuffled back when draw pile is empty)
var discard_pile: Array[Ability] = []

## Reference to team's units (for events and deck building)
var team_units: Array[PlayerUnit] = []
## Team identifier
var team: Unit.Team = Unit.Team.PLAYER


## Initializes the team deck from all units' abilities
func initialize(units: Array[PlayerUnit], p_team: Unit.Team = Unit.Team.PLAYER) -> void:
	team = p_team
	team_units = units.duplicate()

	# Clear all piles
	draw_pile.clear()
	hand.clear()
	discard_pile.clear()

	# Build deck from ALL units' abilities (respecting amount field)
	for unit in team_units:
		for ability in unit.abilities:
			if ability:  # Skip null/empty ability slots
				for i in range(ability.amount):
					draw_pile.append(ability)

	# Shuffle the initial draw pile
	draw_pile.shuffle()

	if OS.is_debug_build():
		var unit_names = ", ".join(team_units.map(func(u): return u.unit_name))
		print("[TeamCardDeck] Initialized shared deck for team %s (%s) with %d cards" % [
			"PLAYER" if team == Unit.Team.PLAYER else "ENEMY",
			unit_names,
			draw_pile.size()
		])


## Draws N cards from draw pile to hand (called at start of round)
## Returns number of cards actually drawn
func draw_cards(count: int) -> int:
	var drawn_count = 0

	for i in range(count):
		# Check if hand is full
		if hand.size() >= hand_size:
			if OS.is_debug_build():
				print("[TeamCardDeck] Hand is full (%d/%d), cannot draw more cards" % [hand.size(), hand_size])
			break

		# Check if draw pile is empty
		if draw_pile.is_empty():
			# Shuffle discard pile back into draw pile
			if discard_pile.is_empty():
				if OS.is_debug_build():
					print("[TeamCardDeck] No cards left to draw (draw and discard piles empty)")
				break
			else:
				_shuffle_discard_into_draw()

		# Draw a card
		var card = draw_pile.pop_back()
		hand.append(card)
		drawn_count += 1

		# Emit event (use first unit as context, or null if no units)
		var context_unit = team_units[0] if not team_units.is_empty() else null
		EventBus.card_drawn.emit(context_unit, card)

	if OS.is_debug_build():
		print("[TeamCardDeck] Drew %d cards for round. Hand: %d/%d, Draw: %d, Discard: %d" % [
			drawn_count, hand.size(), hand_size, draw_pile.size(), discard_pile.size()
		])

	return drawn_count


## Moves a specific card from hand to discard pile
## Returns true if card was found and discarded
func discard_card(ability: Ability) -> bool:
	var index = hand.find(ability)
	if index == -1:
		if OS.is_debug_build():
			print("[TeamCardDeck] WARNING: Tried to discard card not in hand: %s" % ability.ability_name)
		return false

	# Remove from hand
	hand.remove_at(index)

	# Add to discard pile
	discard_pile.append(ability)

	# Emit event (use first unit as context)
	var context_unit = team_units[0] if not team_units.is_empty() else null
	EventBus.card_discarded.emit(context_unit, ability)

	if OS.is_debug_build():
		print("[TeamCardDeck] Discarded %s. Hand: %d, Discard: %d" % [
			ability.ability_name, hand.size(), discard_pile.size()
		])

	return true


## Discards all cards in hand (called at end of round)
func discard_hand() -> void:
	var discarded = hand.duplicate()

	for card in discarded:
		discard_pile.append(card)
		var context_unit = team_units[0] if not team_units.is_empty() else null
		EventBus.card_discarded.emit(context_unit, card)

	hand.clear()

	if OS.is_debug_build() and not discarded.is_empty():
		print("[TeamCardDeck] Discarded entire hand (%d cards) at end of round. Discard pile: %d" % [
			discarded.size(), discard_pile.size()
		])


## Shuffles discard pile back into draw pile
func _shuffle_discard_into_draw() -> void:
	if discard_pile.is_empty():
		return

	var count = discard_pile.size()

	# Move all discard cards to draw pile
	draw_pile.append_array(discard_pile)
	discard_pile.clear()

	# Shuffle draw pile
	draw_pile.shuffle()

	# Emit event
	var context_unit = team_units[0] if not team_units.is_empty() else null
	EventBus.deck_shuffled.emit(context_unit)

	if OS.is_debug_build():
		print("[TeamCardDeck] Shuffled discard pile (%d cards) into draw pile" % count)


## Returns deck statistics for UI display
func get_stats() -> Dictionary:
	return {
		"draw": draw_pile.size(),
		"hand": hand.size(),
		"discard": discard_pile.size(),
		"total": draw_pile.size() + hand.size() + discard_pile.size()
	}


## Checks if a specific ability is in hand
func has_in_hand(ability: Ability) -> bool:
	return ability in hand


## Returns number of copies of an ability in hand
func count_in_hand(ability: Ability) -> int:
	var count = 0
	for card in hand:
		if card == ability:
			count += 1
	return count


## Adds units to the team (for mid-combat summons/recruitment)
func add_unit(unit: PlayerUnit) -> void:
	if unit not in team_units:
		team_units.append(unit)

		# Add unit's abilities to deck
		for ability in unit.abilities:
			if ability:
				for i in range(ability.amount):
					draw_pile.append(ability)

		draw_pile.shuffle()

		if OS.is_debug_build():
			print("[TeamCardDeck] Added unit %s to shared deck" % unit.unit_name)


## Removes units from the team (for deaths/dismissals)
func remove_unit(unit: PlayerUnit) -> void:
	var index = team_units.find(unit)
	if index != -1:
		team_units.remove_at(index)

		# NOTE: We don't remove their abilities from existing piles
		# as that would be confusing mid-combat. The deck will naturally
		# rebalance when reshuffled or reinitialized for next combat.

		if OS.is_debug_build():
			print("[TeamCardDeck] Removed unit %s from shared deck" % unit.unit_name)

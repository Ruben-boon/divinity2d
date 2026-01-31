## Manages card-based ability system (like Slay the Spire)
## Handles deck, draw pile, hand, and discard pile for a unit
class_name CardDeck
extends RefCounted

## ===== CONFIGURATION =====
## Maximum number of cards in hand
var hand_size: int = 5

## ===== CARD PILES =====
## Cards available to draw
var draw_pile: Array[Ability] = []
## Cards currently in hand (usable this turn)
var hand: Array[Ability] = []
## Used cards (will be shuffled back when draw pile is empty)
var discard_pile: Array[Ability] = []

## Reference to owner unit (for events)
var owner: Unit = null


## Initializes the deck from unit's abilities (respecting amount field)
func initialize(abilities: Array[Ability], p_owner: Unit = null) -> void:
	owner = p_owner

	# Clear all piles
	draw_pile.clear()
	hand.clear()
	discard_pile.clear()

	# Build deck from abilities (create amount copies of each)
	for ability in abilities:
		for i in range(ability.amount):
			draw_pile.append(ability)

	# Shuffle the initial draw pile
	draw_pile.shuffle()

	if OS.is_debug_build():
		print("[CardDeck] Initialized deck for %s with %d cards" % [owner.unit_name if owner else "Unknown", draw_pile.size()])


## Draws N cards from draw pile to hand
## Returns number of cards actually drawn
func draw_cards(count: int) -> int:
	var drawn_count = 0

	for i in range(count):
		# Check if hand is full
		if hand.size() >= hand_size:
			if OS.is_debug_build():
				print("[CardDeck] Hand is full (%d/%d), cannot draw more cards" % [hand.size(), hand_size])
			break

		# Check if draw pile is empty
		if draw_pile.is_empty():
			# Shuffle discard pile back into draw pile
			if discard_pile.is_empty():
				if OS.is_debug_build():
					print("[CardDeck] No cards left to draw (draw and discard piles empty)")
				break
			else:
				_shuffle_discard_into_draw()

		# Draw a card
		var card = draw_pile.pop_back()
		hand.append(card)
		drawn_count += 1

		# Emit event
		EventBus.card_drawn.emit(owner, card)

	if OS.is_debug_build():
		print("[CardDeck] Drew %d cards. Hand: %d/%d, Draw: %d, Discard: %d" % [
			drawn_count, hand.size(), hand_size, draw_pile.size(), discard_pile.size()
		])

	return drawn_count


## Moves a specific card from hand to discard pile
## Returns true if card was found and discarded
func discard_card(ability: Ability) -> bool:
	var index = hand.find(ability)
	if index == -1:
		if OS.is_debug_build():
			print("[CardDeck] WARNING: Tried to discard card not in hand: %s" % ability.ability_name)
		return false

	# Remove from hand
	hand.remove_at(index)

	# Add to discard pile
	discard_pile.append(ability)

	# Emit event
	EventBus.card_discarded.emit(owner, ability)

	if OS.is_debug_build():
		print("[CardDeck] Discarded %s. Hand: %d, Discard: %d" % [
			ability.ability_name, hand.size(), discard_pile.size()
		])

	return true


## Discards all cards in hand (called at end of turn)
func discard_hand() -> void:
	var discarded = hand.duplicate()

	for card in discarded:
		discard_pile.append(card)
		EventBus.card_discarded.emit(owner, card)

	hand.clear()

	if OS.is_debug_build() and not discarded.is_empty():
		print("[CardDeck] Discarded entire hand (%d cards). Discard pile: %d" % [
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
	EventBus.deck_shuffled.emit(owner)

	if OS.is_debug_build():
		print("[CardDeck] Shuffled discard pile (%d cards) into draw pile" % count)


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

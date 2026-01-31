## Central event bus for game-wide events.
## Enables loose coupling between systems.
## All systems can emit and listen to events without direct references.
extends Node

# ============================================================================
# NEW TYPED EVENT SIGNALS (Phase 1 - Ground-up rebuild)
# ============================================================================

## Emitted BEFORE damage is calculated (modifiers can intercept).
signal before_damage_calculated(event: DamageEvent)

## Emitted BEFORE damage is applied (can be cancelled).
signal before_damage_applied(event: DamageEvent)

## Emitted AFTER damage is applied to target.
signal after_damage_applied(event: DamageEvent)

## Emitted BEFORE an ability is used (can be cancelled).
signal before_ability_used(event: AbilityEvent)

## Emitted AFTER an ability completes execution.
signal after_ability_used(event: AbilityEvent)

## Emitted BEFORE ability cost is spent (modifiers can intercept).
signal before_ability_cost_calculated(event: AbilityEvent)

## Emitted BEFORE a unit moves (can be cancelled).
signal before_movement(event: MovementEvent)

## Emitted AFTER a unit completes movement.
signal after_movement(event: MovementEvent)

## Emitted when a unit enters a tile (for tile effects).
signal tile_entered(event: MovementEvent)

## Emitted when a unit exits a tile (for tile effects).
signal tile_exited(event: MovementEvent)

# ============================================================================
# LEGACY COMBAT EVENTS (Keep for backwards compatibility during migration)
# ============================================================================

## Emitted when a unit takes damage from any source.
## Parameters: (unit: Unit, damage: int, attacker: Unit or null, damage_type: String)
signal unit_damaged(unit: Unit, damage: int, attacker, damage_type: String)

## Emitted when a unit is healed.
## Parameters: (unit: Unit, amount: int, source: Unit or null)
signal unit_healed(unit: Unit, amount: int, source)

## Emitted when a unit dies (health reaches 0).
## Parameters: (unit: Unit, killer: Unit or null)
signal unit_died(unit: Unit, killer)

## Emitted when an attack is executed (before damage calculation).
## Parameters: (attacker: Unit, defender: Unit)
signal attack_started(attacker: Unit, defender: Unit)

## Emitted when an attack hits and deals damage.
## Parameters: (attacker: Unit, defender: Unit, damage: int, is_critical: bool)
signal attack_hit(attacker: Unit, defender: Unit, damage: int, is_critical: bool)

## Emitted when an attack misses.
## Parameters: (attacker: Unit, defender: Unit)
signal attack_missed(attacker: Unit, defender: Unit)

## Emitted when a critical hit occurs.
## Parameters: (attacker: Unit, defender: Unit, damage: int)
signal critical_hit(attacker: Unit, defender: Unit, damage: int)

# ============================================================================
# MOVEMENT EVENTS
# ============================================================================

## Emitted when a unit starts moving.
## Parameters: (unit: Unit, path: PackedVector2Array)
signal movement_started(unit: Unit, path: PackedVector2Array)

## Emitted when a unit completes movement.
## Parameters: (unit: Unit, from: Vector2, to: Vector2, movement_type: MovementType.Type, path: PackedVector2Array)
signal unit_moved(unit: Unit, from_cell: Vector2, to_cell: Vector2, movement_type: int, path: PackedVector2Array)

## Emitted when a unit is pushed/displaced.
## Parameters: (pusher: Unit, pushed: Unit, to: Vector2, push_strength: int)
signal unit_pushed(pusher: Unit, pushed: Unit, to_cell: Vector2, push_strength: int)

## Emitted when a unit is pulled toward another unit.
## Parameters: (puller: Unit, pulled: Unit, to: Vector2)
signal unit_pulled(puller: Unit, pulled: Unit, to_cell: Vector2)

## Emitted when a unit teleports.
## Parameters: (unit: Unit, from: Vector2, to: Vector2)
signal unit_teleported(unit: Unit, from_cell: Vector2, to_cell: Vector2)

# ============================================================================
# TILE EVENTS (Replaced by typed MovementEvent signals above)
# ============================================================================
# OLD: signal tile_entered(unit: Unit, tile_position: Vector2)
# OLD: signal tile_exited(unit: Unit, tile_position: Vector2)
# NOW USE: EventBus.tile_entered.emit(MovementEvent)

## Emitted when a tile effect is applied to a unit.
## Parameters: (unit: Unit, effect_name: String, tile_position: Vector2)
signal tile_effect_applied(unit: Unit, effect_name: String, tile_position: Vector2)

# ============================================================================
# STATUS EFFECT EVENTS
# ============================================================================

## Emitted when a status effect is applied to a unit.
## Parameters: (unit: Unit, effect: StatusEffect, source: Unit)
signal status_effect_applied(unit: Unit, effect: StatusEffect, source: Unit)

## Emitted when a status effect expires naturally (duration reaches 0).
## Parameters: (unit: Unit, effect: StatusEffect)
signal status_effect_expired(unit: Unit, effect_name: String)

## Emitted when a status effect is manually removed (cleansed/dispelled).
## Parameters: (unit: Unit, effect: StatusEffect)
signal status_effect_removed(unit: Unit, effect: StatusEffect)

## Emitted when a status effect triggers (e.g., poison damage).
## Parameters: (unit: Unit, effect_name: String, value: Variant)
signal status_effect_triggered(unit: Unit, effect_name: String, value)

# ============================================================================
# ABILITY EVENTS
# ============================================================================

## Emitted when a unit uses an ability/skill.
## Parameters: (user: Unit, ability: Ability, hit_units: Array[Unit])
signal ability_used(user: Unit, ability, hit_units: Array)

## Emitted when an ability fails to execute (insufficient resources, out of range, etc.).
## Parameters: (user: Unit, ability: Ability, reason: String)
signal ability_failed(user: Unit, ability, reason: String)

## Emitted when an ability is learned by a unit.
## Parameters: (unit: Unit, ability: Ability)
signal ability_learned(unit: Unit, ability)

## Emitted when an ability is forgotten/removed from a unit.
## Parameters: (unit: Unit, ability: Ability)
signal ability_forgotten(unit: Unit, ability)

## Emitted when an ability's effect is modified (by equipment, talents, etc.).
## Parameters: (unit: Unit, ability: Ability, modifier: AbilityModifier)
signal ability_modified(unit: Unit, ability, modifier)

# ============================================================================
# CARD SYSTEM EVENTS (Slay the Spire style)
# ============================================================================

## Emitted when a card is drawn from the draw pile to hand.
## Parameters: (unit: Unit, card: Ability)
signal card_drawn(unit: Unit, card: Ability)

## Emitted when a card is discarded from hand to discard pile.
## Parameters: (unit: Unit, card: Ability)
signal card_discarded(unit: Unit, card: Ability)

## Emitted when the discard pile is shuffled back into the draw pile.
## Parameters: (unit: Unit)
signal deck_shuffled(unit: Unit)

## Emitted when the hand/deck state changes (for UI updates).
## Parameters: (unit: Unit, draw_count: int, hand_count: int, discard_count: int)
signal deck_state_changed(unit: Unit, draw_count: int, hand_count: int, discard_count: int)

# ============================================================================
# INTENT EVENTS
# ============================================================================

## Emitted when an intent is created and shown to the player.
## Parameters: (caster: Unit, intent: Intent)
signal intent_created(caster: Unit, intent)

## Emitted when an intent is executed (damage resolves).
## Parameters: (caster: Unit, intent: Intent, hit_units: Array[Unit])
signal intent_executed(caster: Unit, intent, hit_units: Array)

## Emitted when an intent is cancelled or cleared.
## Parameters: (caster: Unit, intent: Intent)
signal intent_cancelled(caster: Unit, intent)

## Emitted when projectile paths need recalculation (unit moved/died).
signal intents_need_update()

# ============================================================================
# TURN EVENTS
# ============================================================================

## Emitted when a unit's turn starts.
## Parameters: (unit: Unit)
signal turn_started(unit: Unit)

## Emitted when a unit's turn ends.
## Parameters: (unit: Unit)
signal turn_ended(unit: Unit)

## Emitted when a full round completes (all units have acted).
## Parameters: (round_number: int)
signal round_completed(round_number: int)

# ============================================================================
# ACTION POINT EVENTS
# ============================================================================

## Emitted when a unit's action points change (spent or restored).
## Parameters: (unit: Unit, current_ap: int, max_ap: int)
signal action_points_changed(unit: Unit, current_ap: int, max_ap: int)

## Emitted when the initiative order changes (unit added/removed/speed changed).
## Parameters: (queue: Array[Unit])
signal initiative_order_changed(queue: Array)

# ============================================================================
# COMBAT STATE EVENTS
# ============================================================================

## Emitted when a combat encounter begins (all units initialized, before first turn).
signal combat_started()

## Emitted when a combat encounter ends (all enemies defeated or player defeated).
## Parameters: (victory: bool)
signal combat_ended(victory: bool)

# ============================================================================
# GAME STATE EVENTS
# ============================================================================

## Emitted when the game starts.
signal game_started()

## Emitted when the game ends (win/loss).
## Parameters: (victory: bool)
signal game_ended(victory: bool)

## Emitted when the player wins.
signal player_victory()

## Emitted when the player loses.
signal player_defeat()

# ============================================================================
# UI EVENTS
# ============================================================================

## Emitted when a unit is selected by the player.
## Parameters: (unit: Unit)
signal unit_selected(unit: Unit)

## Emitted when a unit is deselected.
## Parameters: (unit: Unit)
signal unit_deselected(unit: Unit)

## Emitted when an action is selected from the action menu.
## Parameters: (action_name: String)
signal action_selected(action_name: String)

# ============================================================================
# HELPER FUNCTIONS
# ============================================================================

## Prints event emission for debugging (optional).
func log_event(event_name: String, params: Array) -> void:
	if OS.is_debug_build():
		print("[EventBus] ", event_name, " - ", params)

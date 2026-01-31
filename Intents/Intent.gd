## Base class for enemy intents (attack previews).
## Intents show what an enemy will do at the start of their next turn.
## Intents target TILES, not units - whoever is on the tile gets hit.
class_name Intent
extends RefCounted

## The unit that will execute this intent.
var caster: Unit

## The target tile this intent aims at.
var target_cell: Vector2

## How much damage this intent will deal.
var damage: int

## Optional texture to display on the intent indicator.
var indicator_texture: Texture

## Optional color for the intent indicator (default: red for damage).
var indicator_color: Color = Color(1.0, 0.0, 0.0, 0.6)  # Semi-transparent red

## Tracks if this intent has already been executed (e.g., via opportunity attack).
## If true, the intent should not execute again on the enemy's turn.
var has_been_executed: bool = false


## Constructor.
func _init(p_caster: Unit, p_target_cell: Vector2, p_damage: int) -> void:
	caster = p_caster
	target_cell = p_target_cell
	damage = p_damage


## Checks if this intent is still valid (caster alive).
## Override in subclasses for additional validation.
func is_valid() -> bool:
	return caster != null and caster.is_alive()


## Returns the units that will be affected by this intent.
## Override in subclasses based on intent type.
func get_affected_units(game_state: GameState) -> Array[Unit]:
	var result: Array[Unit] = []
	var unit_at_target = game_state.get_unit_at(target_cell)
	if unit_at_target:
		result.append(unit_at_target)
	return result


## Executes the intent (deals damage).
## Always executes if valid, even if target cell is empty (attacks empty air).
## Override in subclasses for special behavior.
## Async: Waits for attack animation to complete.
func execute(game_state: GameState):
	if not is_valid():
		if OS.is_debug_build():
			print("[Intent] ", caster.unit_name, "'s intent is invalid, not executing")
		return

	var hit_units = get_affected_units(game_state)

	# ALWAYS play attack animation, even if no target (attack empty air)
	await caster.play_attack(target_cell)

	if hit_units.is_empty():
		# Intent executed but missed (no one at target cell)
		if OS.is_debug_build():
			print("[Intent] ", caster.unit_name, " swings at empty cell ", target_cell, " (miss!)")
	else:
		# Intent hit one or more targets
		for unit in hit_units:
			# Roll for critical hit
			var is_crit = false
			var base_damage_value = float(damage)

			if caster.crit_chance > 0:
				var crit_roll = randi() % 100
				if crit_roll < caster.crit_chance:
					is_crit = true
					# Apply 1.5x crit multiplier
					base_damage_value *= 1.5
					if OS.is_debug_build():
						print("[Intent] CRITICAL HIT! ", damage, " → ", int(base_damage_value), " damage")

			# Query damage reduction from target's perspective (defensive modifiers!)
			var target_context = {
				"owner": unit,
				"caster": caster,
				"target": unit,
				"damage_type": "physical",
				"element": "physical",
				"is_crit": is_crit
			}

			var damage_after_defense = ModifierSystem.query_value(
				ModifierQuery.Type.DAMAGE_TAKEN,
				base_damage_value,
				target_context
			)

			var final_damage = max(0, int(damage_after_defense))  # Clamp to 0 minimum

			unit.take_damage(final_damage, caster, is_crit)
			EventBus.unit_damaged.emit(unit, final_damage, caster, "physical")

			if OS.is_debug_build():
				var defense_mod_text = ""
				if abs(damage_after_defense - base_damage_value) > 0.1:
					defense_mod_text = " (%.0f → %.0f after defense modifiers)" % [base_damage_value, damage_after_defense]
					# Show relic names if target has them
					var relics = RelicManager.get_relics(unit)
					if not relics.is_empty():
						var relic_names = []
						for relic in relics:
							relic_names.append(relic.relic_name)
						defense_mod_text += " [Relics: %s]" % ", ".join(relic_names)
				print("[Intent] ", caster.unit_name, " deals ", final_damage, " physical damage to ", unit.unit_name, defense_mod_text)

		if OS.is_debug_build():
			print("[Intent] ", caster.unit_name, " intent hits ", hit_units.size(), " target(s) at ", target_cell)

	# Mark as executed (even if missed)
	has_been_executed = true

	# Emit event (even if missed - hit_units might be empty)
	EventBus.intent_executed.emit(caster, self, hit_units)


## Shows the visual indicator for this intent.
## Override in subclasses to create visual representation.
func visualize() -> void:
	push_warning("Intent.visualize() not implemented in ", get_script().resource_path)


## Hides the visual indicator.
## Override in subclasses to remove visual representation.
func hide() -> void:
	push_warning("Intent.hide() not implemented in ", get_script().resource_path)


## Called when units move - allows projectile intents to recalculate paths.
## Override in subclasses if the intent needs to react to movement.
## Note: This is called AFTER opportunity attacks are resolved.
func on_unit_moved(moved_unit: Unit, from_cell: Vector2, to_cell: Vector2) -> void:
	pass  # Base implementation does nothing


## Returns preview info for tooltip display.
func get_preview_info() -> Dictionary:
	return {
		"damage": damage,
		"target_cell": target_cell,
		"is_valid": is_valid()
	}

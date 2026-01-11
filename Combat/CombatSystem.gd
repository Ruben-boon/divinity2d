## Combat system for attack resolution and damage calculation.
## Handles hit/miss, critical hits, damage formulas, and combat events.
class_name CombatSystem
extends Node

## Result of a combat action.
class CombatResult:
	var attacker: Unit
	var defender: Unit
	var hit: bool = false
	var critical: bool = false
	var damage: int = 0
	var defender_died: bool = false
	var was_evaded: bool = false


## Executes an attack from attacker to defender.
## Returns CombatResult with full combat information.
func execute_attack(attacker: Unit, defender: Unit) -> CombatResult:
	var result = CombatResult.new()
	result.attacker = attacker
	result.defender = defender

	# Emit attack started event
	EventBus.emit_signal("attack_started", attacker, defender)

	# Hit/miss system disabled - all attacks always hit
	result.hit = true

	# Check for critical hit
	var crit_roll = randf() * 100.0
	if crit_roll < attacker.crit_chance:
		result.critical = true

	# Calculate damage
	result.damage = calculate_damage(attacker, defender, result.critical)

	# Apply damage
	defender.take_damage(result.damage, attacker)

	# Check if defender died
	result.defender_died = not defender.is_alive()

	# Emit events
	EventBus.emit_signal("attack_hit", attacker, defender, result.damage, result.critical)

	if result.critical:
		EventBus.emit_signal("critical_hit", attacker, defender, result.damage)

	# Print combat log
	var crit_text = " (CRITICAL!)" if result.critical else ""
	var death_text = " - " + defender.unit_name + " was defeated!" if result.defender_died else ""
	print("[Combat] ", attacker.unit_name, " attacks ", defender.unit_name,
		  " for ", result.damage, " damage", crit_text, death_text)

	return result


## Calculates hit chance (0-100).
## Formula: base_accuracy + (attacker.accuracy - defender.evasion)
func calculate_hit_chance(attacker: Unit, defender: Unit) -> float:
	var base_chance = float(attacker.accuracy)
	var evasion_penalty = float(defender.evasion)

	var final_chance = base_chance - evasion_penalty

	# Clamp between 10% and 95% (always some chance to hit/miss)
	return clamp(final_chance, 10.0, 95.0)


## Calculates damage dealt.
## Formula: (attacker.attack * 2) - defender.defense
## Critical hits apply crit_multiplier
func calculate_damage(attacker: Unit, defender: Unit, is_critical: bool = false) -> int:
	# Get effective stats (includes status effects)
	var atk = attacker.get_effective_attack()
	var def = defender.get_effective_defense()

	# Base damage formula
	var base_damage = (atk * 2) - def

	# Ensure minimum damage
	base_damage = max(1, base_damage)

	# Apply critical multiplier
	if is_critical:
		base_damage = int(base_damage * attacker.crit_multiplier)

	return base_damage


## Calculates predicted damage (for UI preview).
## Returns both min and max damage considering crits.
func predict_damage(attacker: Unit, defender: Unit) -> Dictionary:
	var normal_damage = calculate_damage(attacker, defender, false)
	var crit_damage = calculate_damage(attacker, defender, true)
	var hit_chance = calculate_hit_chance(attacker, defender)

	return {
		"min_damage": normal_damage,
		"max_damage": crit_damage,
		"hit_chance": hit_chance,
		"crit_chance": attacker.crit_chance,
		"will_kill": crit_damage >= defender.current_health,
		"might_kill": normal_damage >= defender.current_health
	}


## Checks if attacker can reach defender for attack.
func can_attack(attacker: Unit, defender: Unit, game_state: GameState) -> bool:
	# Same team check
	if attacker.team == defender.team:
		return false

	# Range check
	var distance = game_state.get_distance(attacker.cell, defender.cell)
	if distance > attacker.attack_range:
		return false

	# Alive check
	if not defender.is_alive():
		return false

	return true


## Gets all units the attacker can attack.
func get_attackable_targets(attacker: Unit, game_state: GameState) -> Array[Unit]:
	var targets: Array[Unit] = []

	# Get enemy units
	var enemies = game_state.enemy_units if attacker.team == Unit.Team.PLAYER else game_state.player_units

	for enemy in enemies:
		if can_attack(attacker, enemy, game_state):
			targets.append(enemy)

	return targets

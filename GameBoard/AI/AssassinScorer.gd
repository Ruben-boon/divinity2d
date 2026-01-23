## AssassinScorer - Finisher personality that focuses wounded targets.
## Prioritizes low HP enemies and lethal opportunities.
class_name AssassinScorer
extends ActionScorer


## Assassins LOVE low HP targets
func get_low_hp_score(hp_ratio: float) -> float:
	return (1.0 - hp_ratio) * 150.0  # 0 HP = +150, vs base +80


## Massive lethal bonus - always go for the kill
func get_lethal_bonus() -> float:
	return 300.0  # vs base 200


## Moderate damage value (kills > raw damage)
func get_damage_value() -> float:
	return 3.0  # vs base 5.0


## Controlled targets are easier to finish
func get_controlled_target_bonus() -> float:
	return 80.0  # vs base 50


## High focus fire - gang up on wounded targets
func get_focus_fire_bonus() -> float:
	return 60.0  # vs base 40


## Less concern for distance if target is low
func get_distance_penalty() -> float:
	return 1.0  # vs base 2.0

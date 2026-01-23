## Aggressive AI personality - rushes enemies, prioritizes damage.
class_name AggressiveScorer
extends ActionScorer


func get_player_hit_value() -> float:
	return 25.0  # Really wants to hit players


func get_damage_value() -> float:
	return 10.0  # Loves damage


func get_distance_penalty() -> float:
	return 5.0  # Hates being far away


func get_optimal_range_value() -> float:
	return 10.0  # Doesn't care about safety


func get_control_value() -> float:
	return 5.0  # Not interested in CC

## Defensive AI personality - stays at range, values safety.
class_name DefensiveScorer
extends ActionScorer


func get_player_hit_value() -> float:
	return 10.0  # Okay with hitting


func get_optimal_range_value() -> float:
	return 50.0  # Really wants max range


func get_stay_put_value() -> float:
	return 20.0  # Prefers not moving


func get_distance_penalty() -> float:
	return 0.5  # Okay being far


func get_damage_value() -> float:
	return 3.0  # Less aggressive

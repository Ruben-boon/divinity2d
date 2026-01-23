## Control-focused AI personality - prioritizes CC and debuffs.
class_name ControlScorer
extends ActionScorer


func get_control_value() -> float:
	return 60.0  # Heavily prioritizes control


func get_damage_value() -> float:
	return 3.0  # Damage is secondary


func _score_ability(action: ScoredAction, context: AIContext) -> float:
	var base_score = super._score_ability(action, context)

	# Extra boost for control abilities
	var tags = action.metadata.get("tags", []) as Array
	if "cc" in tags or "control" in tags or "debuff" in tags:
		base_score += 40.0

	return base_score

## Represents an AI action with its score and metadata.
class_name ScoredAction
extends RefCounted

enum Type {
	MOVE,
	ABILITY,
	WAIT
}

var type: Type
var score: float = 0.0
var cost: int = 1
var is_movement: bool = false

# Action-specific data
var target_cell: Vector2
var ability: Ability = null
var ability_index: int = -1

# Metadata for scoring (gathered during evaluation)
var metadata: Dictionary = {}

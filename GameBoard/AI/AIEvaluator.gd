## Base class for AI action evaluators.
## Evaluators score how good an action is for a unit.
class_name AIEvaluator
extends Resource

## Name of this evaluator for debugging.
@export var evaluator_name: String = "Base Evaluator"

## Weight/importance of this evaluator (0.0+, typically 0.5-2.0).
@export var weight: float = 1.0


## Evaluates an action and returns a score (-1.0 to 1.0).
## Higher score = better action.
func evaluate(action: Dictionary, actor: Unit, context: AIContext) -> float:
	push_warning("AIEvaluator.evaluate() not implemented in ", evaluator_name)
	return 0.0


## Helper: Normalizes a value to 0.0-1.0 range.
func normalize(value: float, min_val: float, max_val: float) -> float:
	if max_val == min_val:
		return 0.5
	return clamp((value - min_val) / (max_val - min_val), 0.0, 1.0)


## Helper: Inverse normalize (lower value = higher score).
func inverse_normalize(value: float, min_val: float, max_val: float) -> float:
	return 1.0 - normalize(value, min_val, max_val)

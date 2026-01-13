## Abstract base class for ability modifiers.
## Modifiers enhance or change ability behavior (Decorator Pattern).
## Future feature - not yet implemented.
class_name AbilityModifier
extends Resource


## Modifies an ability.
## @param ability: The ability to modify
## @return: Modified ability (or same ability with changed properties)
func modify(ability: Ability) -> Ability:
	push_error("AbilityModifier.modify() must be implemented by subclass")
	return ability

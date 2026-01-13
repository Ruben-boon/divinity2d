## Enum for tracking different types of unit movement.
## Used to determine if opportunity attacks should trigger.
class_name MovementType
extends RefCounted

enum Type {
	VOLUNTARY,   ## Player chose to move (triggers opportunity attacks)
	FORCED,      ## Pushed, pulled, or displaced (no opportunity attack)
	TELEPORT,    ## Instant teleportation (no opportunity attack)
	ABILITY      ## Movement from ability use (no opportunity attack)
}

## A stationary, friendly structure the player must defend.
## Reuses all of Unit's health/damage/death machinery, but does not take turns,
## cannot be moved by forced movement, and is immune to status effects.
## If the tower is destroyed, the player loses (handled by GameBoard._on_unit_died).
@tool
class_name TowerUnit
extends Unit


## The tower never participates in the initiative order — it has no turn.
func acts_in_turn_order() -> bool:
	return false


## The tower is a structure and cannot be pushed or pulled.
func is_immovable() -> bool:
	return true


## The tower is immune to status effects (poison, stun, etc.).
## This also avoids the "no turn = effects never tick" problem, since status effects
## are processed by TurnManager on a unit's turn and the tower never gets one.
func add_status_effect(_effect: StatusEffect) -> void:
	return

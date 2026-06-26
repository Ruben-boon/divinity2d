## A single scheduled enemy spawn in the wave system.
## One round before spawn_round, the spawn_cell is telegraphed (marked + reserved as a
## temporary wall). At the start of spawn_round, the enemy_scene is instanced on spawn_cell.
class_name WaveEntry
extends Resource

## The round on which this enemy actually appears on the board.
@export var spawn_round: int = 2

## A packed scene that instances an EnemyUnit (e.g. res://Units/Enemies/Bear.tscn).
@export var enemy_scene: PackedScene

## The grid cell the enemy spawns on (and that gets telegraphed/reserved the round before).
@export var spawn_cell: Vector2 = Vector2.ZERO

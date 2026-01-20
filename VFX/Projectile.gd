## Visual projectile that flies from caster to target.
## Can follow straight line or curved arc path.
## Automatically destroys itself when animation completes.
class_name Projectile
extends Node2D

enum PathType {
	STRAIGHT,  # Flies in straight line (for RangedProjectileIntent)
	ARC        # Flies in arc (for RangedDirectIntent)
}

## Rotation offset to apply (in radians) to align sprite with direction
## The projectile sprite naturally points to the top-right (45 degrees or PI/4)
## So we need to subtract 45 degrees to align it with velocity.angle()
const SPRITE_BASE_ANGLE: float = PI / 4  # 45 degrees (top-right)

## The sprite frames to use for projectile animation
var sprite_frames: SpriteFrames

## Starting position (world coordinates)
var start_pos: Vector2

## Ending position (world coordinates)
var end_pos: Vector2

## How the projectile travels (straight or arc)
var path_type: PathType = PathType.STRAIGHT

## Speed of the projectile (pixels per second)
var speed: float = 800.0

## Current progress along the path (0.0 to 1.0)
var progress: float = 0.0

## Previous position (for rotation calculation)
var previous_pos: Vector2

## Reference to the animated sprite
@onready var sprite: AnimatedSprite2D = $AnimatedSprite2D


func _ready() -> void:
	# Ensure we start processing
	set_process(true)


## Initializes the projectile with path and animation
func setup(p_start: Vector2, p_end: Vector2, p_sprite_frames: SpriteFrames, p_path_type: PathType = PathType.STRAIGHT) -> void:
	start_pos = p_start
	end_pos = p_end
	sprite_frames = p_sprite_frames
	path_type = p_path_type

	# Set initial position
	global_position = start_pos
	previous_pos = start_pos

	# Setup sprite
	if sprite and sprite_frames:
		sprite.sprite_frames = sprite_frames
		if sprite_frames.has_animation("projectile"):
			sprite.play("projectile")

	# Calculate initial rotation to face target
	var direction = (end_pos - start_pos).normalized()
	rotation = direction.angle()

	if OS.is_debug_build():
		print("[Projectile] Setup: path_type=", "ARC" if path_type == PathType.ARC else "STRAIGHT")
		print("[Projectile] From ", start_pos, " to ", end_pos)
		print("[Projectile] Initial rotation: ", rad_to_deg(rotation), " degrees")


func _process(delta: float) -> void:
	# Store previous position for rotation
	previous_pos = global_position

	# Advance progress
	var distance = start_pos.distance_to(end_pos)
	if distance > 0:
		progress += (speed * delta) / distance

	# Update position based on path type
	if progress >= 1.0:
		# Reached destination
		global_position = end_pos
		queue_free()
		return

	if path_type == PathType.STRAIGHT:
		# Linear interpolation for straight line
		global_position = start_pos.lerp(end_pos, progress)
	else:
		# Parabolic arc
		global_position = _calculate_arc_position(progress)

	# Update rotation to face direction of travel
	# Calculate velocity vector from position change
	var velocity = global_position - previous_pos
	if velocity.length_squared() > 0.01:  # Only update if moving
		# velocity.angle() gives direction of travel
		# Sprite naturally points at 45 degrees (top-right)
		# Subtract base angle, then add 90 degrees clockwise (+ PI/2)
		rotation = velocity.angle() - SPRITE_BASE_ANGLE + PI / 2


## Calculates position along a parabolic arc
func _calculate_arc_position(t: float) -> Vector2:
	# Linear interpolation for base movement
	var linear_pos = start_pos.lerp(end_pos, t)

	# Calculate arc height (parabola that peaks at midpoint)
	var distance = start_pos.distance_to(end_pos)
	var arc_height = distance * 0.3  # 30% of distance
	var height_offset = -arc_height * (4.0 * t * (1.0 - t))  # Parabolic curve

	# Determine if shot is primarily vertical (straight up/down)
	var dx = abs(end_pos.x - start_pos.x)
	var dy = abs(end_pos.y - start_pos.y)
	var is_vertical = dx < dy * 0.2  # Less than 20% horizontal movement

	if is_vertical:
		# For vertical shots, apply arc horizontally instead of vertically
		# This creates a sideways arc for straight up/down shots
		linear_pos.x += height_offset
	else:
		# For horizontal/diagonal shots, apply arc vertically (normal behavior)
		linear_pos.y += height_offset

	# Debug arc calculation
	if OS.is_debug_build() and int(progress * 100) % 20 == 0:  # Log every 20%
		var direction = "VERTICAL" if is_vertical else "NORMAL"
		print("[Projectile] Arc (", direction, ") at t=", snappedf(t, 0.01), " offset=", snappedf(height_offset, 0.1), " pos=", linear_pos)

	return linear_pos

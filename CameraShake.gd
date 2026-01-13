## Camera shake effect for impact feedback.
## Shakes the camera by applying random offsets.
class_name CameraShake
extends Node2D

## Reference to the camera to shake
var camera: Camera2D = null

## Shake intensity (pixels)
var shake_amount: float = 0.0
## How quickly shake decays
var shake_decay: float = 5.0
## Original camera offset
var original_offset: Vector2 = Vector2.ZERO


func _ready() -> void:
	# Find the camera (will be set externally)
	set_process(true)  # Ensure processing is enabled


func _process(delta: float) -> void:
	if not camera:
		return

	if shake_amount > 0:
		# Apply random offset to camera
		camera.offset = Vector2(
			randf_range(-shake_amount, shake_amount),
			randf_range(-shake_amount, shake_amount)
		)

		# Decay shake
		shake_amount -= shake_decay * delta * 60.0
		shake_amount = max(0.0, shake_amount)
	else:
		# Reset camera offset when shake is done
		camera.offset = original_offset


## Triggers a shake effect.
## strength: How strong the shake is (recommended 2-10)
## duration_multiplier: How long it lasts (1.0 = normal)
func shake(strength: float = 5.0, duration_multiplier: float = 1.0) -> void:
	if not camera:
		print("[CameraShake] Warning: No camera set!")
		return

	print("[CameraShake] Starting shake with strength: ", strength)
	shake_amount = strength
	shake_decay = 5.0 / duration_multiplier

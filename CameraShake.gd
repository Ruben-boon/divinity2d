## Camera shake effect for impact feedback.
## Can be used as a singleton or attached to a Camera2D node.
class_name CameraShake
extends Node2D

## Shake intensity (pixels)
var shake_amount: float = 0.0
## How quickly shake decays
var shake_decay: float = 5.0


func _process(delta: float) -> void:
	if shake_amount > 0:
		# Apply random offset
		position = Vector2(
			randf_range(-shake_amount, shake_amount),
			randf_range(-shake_amount, shake_amount)
		)

		# Decay shake
		shake_amount -= shake_decay * delta * 60.0
		shake_amount = max(0.0, shake_amount)
	else:
		# Reset position when shake is done
		position = Vector2.ZERO


## Triggers a shake effect.
## strength: How strong the shake is (recommended 2-10)
## duration_multiplier: How long it lasts (1.0 = normal)
func shake(strength: float = 5.0, duration_multiplier: float = 1.0) -> void:
	shake_amount = strength
	shake_decay = 5.0 / duration_multiplier

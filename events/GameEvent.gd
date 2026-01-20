## Base class for all game events.
## Events are immutable snapshots of game actions that flow through EventBus.
class_name GameEvent
extends RefCounted

## Timestamp when event was created (milliseconds)
var timestamp: int

## Whether this event has been cancelled (for "before_" events)
var cancelled: bool = false


func _init():
	timestamp = Time.get_ticks_msec()


## Cancels this event (prevents the action from happening).
## Only works for "before_" events.
func cancel() -> void:
	cancelled = true


## Checks if this event was cancelled.
func is_cancelled() -> bool:
	return cancelled


## Returns a debug string describing this event.
func get_debug_string() -> String:
	return "[GameEvent at %dms]" % timestamp

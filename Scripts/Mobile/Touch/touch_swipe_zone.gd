@icon("res://addons/at-icons/node/crop.svg")
class_name TouchSwipeZone
extends Control

## Touch swipe surface that converts drag gestures into relative mouse look events,
## allowing seamless 3D/2D camera rotation on touch devices.

signal swiped(relative: Vector2)

@export var sensitivity: float = 1.0

var _touch_index: int = -1
var _last_position: Vector2 = Vector2.ZERO

func _gui_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.is_pressed():
			if _touch_index == -1:
				_touch_index = event.index
				_last_position = event.position
				accept_event()
		elif event.index == _touch_index:
			_touch_index = -1
			accept_event()

	elif event is InputEventScreenDrag:
		if event.index == _touch_index:
			var relative = event.relative * sensitivity
			swiped.emit(relative)
			
			# Emulate InputEventMouseMotion so existing FPS & camera controllers handle it natively
			var motion := InputEventMouseMotion.new()
			motion.relative = relative
			motion.position = event.position
			motion.global_position = event.position
			Input.parse_input_event(motion)
			
			_last_position = event.position
			accept_event()

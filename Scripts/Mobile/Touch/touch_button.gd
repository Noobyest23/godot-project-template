@icon("res://addons/at-icons/node/circle.svg")
class_name TouchButton
extends Control

## Multi-touch action button for mobile touch controls.
## Automatically maps to an Input action with haptic feedback.

signal button_pressed()
signal button_released()

@export var action_name: String = ""
@export var icon: Texture2D
@export var button_radius: float = 32.0
@export var normal_color: Color = Color(0.12, 0.12, 0.12, 0.45)
@export var pressed_color: Color = Color(0.3, 0.7, 1.0, 0.75)
@export var border_color: Color = Color(1.0, 1.0, 1.0, 0.4)
@export var icon_color: Color = Color(1.0, 1.0, 1.0, 0.9)
@export var icon_size: Vector2 = Vector2(28, 28)
@export var haptic_feedback: bool = true

var _touch_index: int = -1
var _is_pressed: bool = false

func _ready() -> void:
	custom_minimum_size = Vector2(button_radius * 2.0, button_radius * 2.0)

func _draw() -> void:
	var center = size / 2.0
	var col = pressed_color if _is_pressed else normal_color
	# Draw circular button base
	draw_circle(center, button_radius, col)
	draw_arc(center, button_radius, 0.0, TAU, 32, border_color, 2.0, true)

	# Draw icon centered
	if icon:
		var rect = Rect2(center - icon_size / 2.0, icon_size)
		draw_texture_rect(icon, rect, false, icon_color)

func _gui_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.is_pressed():
			if _touch_index == -1:
				_touch_index = event.index
				_press()
				accept_event()
		elif event.index == _touch_index:
			_release()
			accept_event()

func _press() -> void:
	_is_pressed = true
	if action_name != "":
		Input.action_press(action_name, 1.0)
	
	if haptic_feedback and Input.has_method("vibrate_handheld"):
		Input.vibrate_handheld(25)
	
	button_pressed.emit()
	queue_redraw()

func _release() -> void:
	_touch_index = -1
	_is_pressed = false
	if action_name != "":
		Input.action_release(action_name)
	
	button_released.emit()
	queue_redraw()

func _notification(what: int) -> void:
	if what == NOTIFICATION_VISIBILITY_CHANGED or what == NOTIFICATION_PAUSED:
		if _is_pressed:
			_release()

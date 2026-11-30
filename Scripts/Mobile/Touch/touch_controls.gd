@icon("res://addons/at-icons/node/mobile_phone.svg")
class_name TouchControls
extends Control

## Complete on-screen touch overlay for mobile devices, combining a VirtualJoystick,
## touch action buttons (Jump, Interact, Sprint, Crouch, Chat, Pause), and a touch swipe look zone.

@export var auto_detect_mobile: bool = true
@export var force_visible_for_testing: bool = false

@export_category("Controls Configuration")
@export var enable_joystick: bool = true
@export var enable_jump_button: bool = true
@export var enable_interact_button: bool = true
@export var enable_sprint_button: bool = true
@export var enable_crouch_button: bool = true
@export var enable_menu_button: bool = true
@export var enable_chat_button: bool = true
@export var enable_swipe_look_zone: bool = true

@onready var joystick: VirtualJoystick = %VirtualJoystick
@onready var swipe_zone: TouchSwipeZone = %SwipeZone
@onready var btn_jump: TouchButton = %JumpButton
@onready var btn_interact: TouchButton = %InteractButton
@onready var btn_sprint: TouchButton = %SprintButton
@onready var btn_crouch: TouchButton = %CrouchButton
@onready var btn_menu: TouchButton = %MenuButton
@onready var btn_chat: TouchButton = %ChatButton

func _ready() -> void:
	_apply_controls_configuration()
	var gs = get_node_or_null("/root/GameplaySettings")
	if gs and gs.has_signal("touch_controls_mode_changed"):
		gs.touch_controls_mode_changed.connect(func(_mode):
			_update_visibility()
		)
	_update_visibility()

func _apply_controls_configuration() -> void:
	if joystick:
		joystick.visible = enable_joystick
	if btn_jump:
		btn_jump.visible = enable_jump_button
	if btn_interact:
		btn_interact.visible = enable_interact_button
	if btn_sprint:
		btn_sprint.visible = enable_sprint_button
	if btn_crouch:
		btn_crouch.visible = enable_crouch_button
	if btn_menu:
		btn_menu.visible = enable_menu_button
	if btn_chat:
		btn_chat.visible = enable_chat_button
	if swipe_zone:
		swipe_zone.visible = enable_swipe_look_zone

func _update_visibility() -> void:
	if force_visible_for_testing:
		visible = true
		return
	
	var gs = get_node_or_null("/root/GameplaySettings")
	if gs:
		match gs.touch_controls_mode:
			1: # Always On
				visible = true
				return
			2: # Always Off
				visible = false
				return

	if auto_detect_mobile:
		var is_mobile = OS.has_feature("mobile") or DisplayServer.is_touchscreen_available()
		visible = is_mobile
	else:
		visible = false

func set_controls_enabled(enabled: bool) -> void:
	visible = enabled

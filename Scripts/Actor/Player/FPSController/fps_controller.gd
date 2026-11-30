@icon("res://addons/at-icons/node/reticle.svg")
class_name FPSController
extends Controller

@export var MOUSE_SENSITIVITY := 0.003
@export var CONTROLLER_SENSITIVITY := 3.0
@export var JOYSTICK_DEADZONE := 0.15
@export var CONTROLLER_CURVE := 1.2
@export var joypad_device: int = 0

@export_category("Movement Modifiers")
@export var sprint_multiplier: float = 1.6
@export var crouch_multiplier: float = 0.5
@export var jump_buffer_time: float = 0.15
@export var coyote_time: float = 0.15
@export var crouch_camera_y: float = 0.8
@export var standing_camera_y: float = 1.55

@export_category("Nodes")
@export var actor: Actor3D
@export var head: Node3D
@export var camera: Camera3D
@export var collision_shape: CollisionShape3D
@export var joystick: VirtualJoystick
@export var ui_layer: UILayer

var is_sprinting: bool = false
var is_crouching: bool = false

var _jump_buffer_timer: float = 0.0
var _coyote_timer: float = 0.0
var _base_movement_speed: float = 0.0

func _enter_tree() -> void:
	if not ui_layer:
		ui_layer = UILayer.new()
		ui_layer.capture_mouse = true
		add_child(ui_layer)

func _ready() -> void:
	_base_movement_speed = movement_speed
	if camera and standing_camera_y <= 0.0:
		standing_camera_y = camera.position.y
		
	if !is_multiplayer_authority():
		if camera:
			camera.current = false
		set_physics_process(false)
		set_process_unhandled_input(false)
		return
	
	if camera:
		camera.make_current()
	TreeRefs.player = self
	
	if ui_layer:
		ui_layer.active_layer = true
	
	if joystick and OS.get_name() != "Android":
		joystick.queue_free()

func _unhandled_input(event: InputEvent) -> void:
	if not ui_layer or not ui_layer.active_layer:
		return
	
	# Handle mouse look
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		_rotate_look(event.relative)
		get_viewport().set_input_as_handled()
	
	elif OS.get_name() == "Android" and event is InputEventScreenDrag:
		_rotate_look(event.relative)
		get_viewport().set_input_as_handled()

func _rotate_look(relative_motion: Vector2) -> void:
	var sens := MOUSE_SENSITIVITY
	if GameplaySettings and GameplaySettings.look_sens_mouse > 0.0:
		sens *= GameplaySettings.look_sens_mouse
		
	var x_mult = -1.0 if (GameplaySettings and GameplaySettings.invert_mouse_x) else 1.0
	var y_mult = -1.0 if (GameplaySettings and GameplaySettings.invert_mouse_y) else 1.0
	
	head.rotate_y(-relative_motion.x * sens * x_mult)
	camera.rotate_x(-relative_motion.y * sens * y_mult)
	camera.rotation.x = clamp(camera.rotation.x, deg_to_rad(-89.0), deg_to_rad(89.0))

func _handle_controller_look(delta: float) -> void:
	if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		return
	
	var device := joypad_device
	if GameplaySettings:
		if not GameplaySettings.gamepad_input_enabled or GameplaySettings.active_joypad_device == -1:
			return
		device = GameplaySettings.active_joypad_device
	
	var joy_look := Vector2(
		Input.get_joy_axis(device, JOY_AXIS_RIGHT_X),
		Input.get_joy_axis(device, JOY_AXIS_RIGHT_Y)
	)
	
	var length := joy_look.length()
	if length > JOYSTICK_DEADZONE:
		var mag := (length - JOYSTICK_DEADZONE) / (1.0 - JOYSTICK_DEADZONE)
		mag = clamp(mag, 0.0, 1.0)
		if CONTROLLER_CURVE != 1.0:
			mag = pow(mag, CONTROLLER_CURVE)
		
		var look_dir := joy_look.normalized() * mag
		
		var sens := CONTROLLER_SENSITIVITY
		if GameplaySettings and GameplaySettings.look_sens_controller > 0.0:
			sens *= GameplaySettings.look_sens_controller
		
		var x_mult = -1.0 if (GameplaySettings and GameplaySettings.invert_controller_x) else 1.0
		var y_mult = -1.0 if (GameplaySettings and GameplaySettings.invert_controller_y) else 1.0
		
		head.rotate_y(-look_dir.x * sens * delta * x_mult)
		camera.rotate_x(-look_dir.y * sens * delta * y_mult)
		camera.rotation.x = clamp(camera.rotation.x, deg_to_rad(-89.0), deg_to_rad(89.0))

func _physics_process(delta: float) -> void:
	if !is_multiplayer_authority():
		return
	
	# Block player movement and looking when player's UI layer is inactive
	if not ui_layer or not ui_layer.active_layer:
		actor.direction = Vector3.ZERO
		return
	
	_handle_controller_look(delta)
	
	# Ground & Coyote Time tracking
	if actor.is_on_floor():
		_coyote_timer = coyote_time
	else:
		_coyote_timer = max(_coyote_timer - delta, 0.0)
		
	# Jump Buffering tracking
	if Input.is_action_just_pressed("Jump"):
		_jump_buffer_timer = jump_buffer_time
	else:
		_jump_buffer_timer = max(_jump_buffer_timer - delta, 0.0)
	
	# Crouch and Sprint inputs
	var wants_crouch = Input.is_action_pressed("Crouch")
	is_crouching = wants_crouch
	
	var wants_sprint = Input.is_action_pressed("Sprint") and not is_crouching
	is_sprinting = wants_sprint
	
	# Adjust camera height smoothly for crouch
	if camera:
		var target_camera_y = crouch_camera_y if is_crouching else standing_camera_y
		camera.position.y = lerp(camera.position.y, target_camera_y, delta * 12.0)
	
	# Compute effective movement speed
	var speed = _base_movement_speed if _base_movement_speed > 0.0 else movement_speed
	if is_crouching:
		speed *= crouch_multiplier
	elif is_sprinting:
		speed *= sprint_multiplier
	movement_speed = speed
	
	# Jump execution with buffering & coyote time
	if _jump_buffer_timer > 0.0 and _coyote_timer > 0.0:
		actor.velocity.y = jump_height
		_jump_buffer_timer = 0.0
		_coyote_timer = 0.0
		if GameplaySettings:
			GameplaySettings.trigger_jump_feedback(0.3)
	
	# Get input direction relative to the head's rotation
	var input_dir := Input.get_vector("Move Left", "Move Right", "Move Forward", "Move Backward")
	actor.direction = (head.transform.basis * Vector3(input_dir.x, 0, input_dir.y)).normalized()

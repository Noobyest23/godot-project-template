extends Node

var look_sens_mouse : float = 1.0
var look_sens_controller : float = 1.0

var invert_mouse_x: bool = false
var invert_mouse_y: bool = false
var invert_controller_x: bool = false
var invert_controller_y: bool = false

## Touch controls mode (0: Auto, 1: Always On, 2: Always Off)
var touch_controls_mode: int = 0:
	set(val):
		touch_controls_mode = val
		touch_controls_mode_changed.emit(val)

signal touch_controls_mode_changed(mode: int)

# --- Localization & Accessibility Settings ---
signal language_changed(locale: String)
var language: String = "en":
	set(val):
		language = val
		TranslationServer.set_locale(val)
		language_changed.emit(val)

signal ui_scale_changed(scale: float)
var ui_scale: float = 1.0:
	set(val):
		ui_scale = clampf(val, 0.5, 2.0)
		var root = get_tree().root if get_tree() else null
		if root:
			root.content_scale_factor = ui_scale
		ui_scale_changed.emit(ui_scale)

signal colorblind_mode_changed(mode: int)
var colorblind_mode: int = 0: # 0: None, 1: Protanopia, 2: Deuteranopia, 3: Tritanopia, 4: Achromatopsia, 5: High Contrast
	set(val):
		colorblind_mode = val
		colorblind_mode_changed.emit(val)

signal colorblind_intensity_changed(intensity: float)
var colorblind_intensity: float = 1.0:
	set(val):
		colorblind_intensity = clampf(val, 0.0, 1.0)
		colorblind_intensity_changed.emit(colorblind_intensity)

signal screen_shake_changed(enabled: bool, intensity: float)
var screen_shake_enabled: bool = true:
	set(val):
		screen_shake_enabled = val
		screen_shake_changed.emit(screen_shake_enabled, screen_shake_intensity)

var screen_shake_intensity: float = 1.0:
	set(val):
		screen_shake_intensity = clampf(val, 0.0, 2.0)
		screen_shake_changed.emit(screen_shake_enabled, screen_shake_intensity)

## Helper to calculate screen shake amount factoring in accessibility settings
func get_screen_shake(base_amount: float = 1.0) -> float:
	if not screen_shake_enabled:
		return 0.0
	return base_amount * screen_shake_intensity

const SETTINGS_PATH: String = "user://settings.cfg"
var _loading_settings: bool = false

func save_settings() -> void:
	if _loading_settings:
		return
	var config = ConfigFile.new()
	config.set_value("input", "look_sens_mouse", look_sens_mouse)
	config.set_value("input", "look_sens_controller", look_sens_controller)
	config.set_value("input", "invert_mouse_x", invert_mouse_x)
	config.set_value("input", "invert_mouse_y", invert_mouse_y)
	config.set_value("input", "invert_controller_x", invert_controller_x)
	config.set_value("input", "invert_controller_y", invert_controller_y)
	config.set_value("mobile", "touch_controls_mode", touch_controls_mode)
	config.set_value("accessibility", "language", language)
	config.set_value("accessibility", "ui_scale", ui_scale)
	config.set_value("accessibility", "colorblind_mode", colorblind_mode)
	config.set_value("accessibility", "colorblind_intensity", colorblind_intensity)
	config.set_value("accessibility", "screen_shake_enabled", screen_shake_enabled)
	config.set_value("accessibility", "screen_shake_intensity", screen_shake_intensity)
	config.save(SETTINGS_PATH)

func load_settings() -> void:
	var config = ConfigFile.new()
	var err = config.load(SETTINGS_PATH)
	if err != OK:
		return
	_loading_settings = true
	look_sens_mouse = config.get_value("input", "look_sens_mouse", look_sens_mouse)
	look_sens_controller = config.get_value("input", "look_sens_controller", look_sens_controller)
	invert_mouse_x = config.get_value("input", "invert_mouse_x", invert_mouse_x)
	invert_mouse_y = config.get_value("input", "invert_mouse_y", invert_mouse_y)
	invert_controller_x = config.get_value("input", "invert_controller_x", invert_controller_x)
	invert_controller_y = config.get_value("input", "invert_controller_y", invert_controller_y)
	touch_controls_mode = config.get_value("mobile", "touch_controls_mode", touch_controls_mode)
	language = config.get_value("accessibility", "language", TranslationServer.get_locale())
	ui_scale = config.get_value("accessibility", "ui_scale", 1.0)
	colorblind_mode = config.get_value("accessibility", "colorblind_mode", 0)
	colorblind_intensity = config.get_value("accessibility", "colorblind_intensity", 1.0)
	screen_shake_enabled = config.get_value("accessibility", "screen_shake_enabled", true)
	screen_shake_intensity = config.get_value("accessibility", "screen_shake_intensity", 1.0)
	_loading_settings = false

	# Apply loaded values
	TranslationServer.set_locale(language)
	var root = get_tree().root if get_tree() else null
	if root and ui_scale != 1.0:
		root.content_scale_factor = ui_scale
	colorblind_mode_changed.emit(colorblind_mode)
	colorblind_intensity_changed.emit(colorblind_intensity)
	screen_shake_changed.emit(screen_shake_enabled, screen_shake_intensity)


@export var test_strong_feedback: bool = false:
	set(_a):
		if _a:
			extreme_feedback(1.0)

@export var test_weak_feedback: bool = false:
	set(_a):
		if _a:
			soft_feedback(1.0)




## The device ID of the controller currently in use (-1 if no controller)
var active_joypad_device : int = -1:
	set(val):
		if active_joypad_device != val:
			active_joypad_device = val
			active_joypad_changed.emit(val)

var gamepad_input_enabled : bool = false:
	set(val):
		if gamepad_input_enabled != val:
			gamepad_input_enabled = val
			gamepad_input_changed.emit(val)

signal gamepad_input_changed(enabled: bool)
signal active_joypad_changed(device: int)

## Cached record of devices that were recognized as gamepads while connected
var _known_gamepads : Dictionary = {}

func _ready() -> void:
	load_settings()
	Input.joy_connection_changed.connect(_on_joy_connection_changed)
	_refresh_active_joypad()
	
	if gamepad_input_enabled:
		_startup_toast.call_deferred()

func _input(event: InputEvent) -> void:
	# Automatically switch to whichever controller the player touches
	if event is InputEventJoypadButton and event.pressed:
		active_joypad_device = event.device
	elif event is InputEventJoypadMotion and abs(event.axis_value) > 0.4:
		active_joypad_device = event.device

## Prioritizes real gamepads over non-gamepad devices (like pen tablets)
func _find_best_joypad() -> int:
	var connected := Input.get_connected_joypads()
	if connected.is_empty():
		return -1
	
	# Prefer devices recognized as actual game controllers
	for dev in connected:
		if Input.is_joy_known(dev):
			return dev
	
	# Fallback to the first connected device if no standard gamepad mapping exists
	return connected[0]

func _refresh_active_joypad() -> void:
	_known_gamepads.clear()
	for dev in Input.get_connected_joypads():
		if Input.is_joy_known(dev):
			_known_gamepads[dev] = true
	
	active_joypad_device = _find_best_joypad()
	gamepad_input_enabled = (active_joypad_device != -1)

func _startup_toast() -> void:
	if not TreeRefs.toaster:
		await get_tree().process_frame
	if active_joypad_device != -1 and Input.is_joy_known(active_joypad_device):
		_gamepad_toast(true)

func _on_joy_connection_changed(device: int, connected: bool) -> void:
	if connected:
		var is_gamepad := Input.is_joy_known(device)
		if is_gamepad:
			_known_gamepads[device] = true
		
		# If we don't have an active controller, or current one isn't a known gamepad, switch to new one
		if active_joypad_device == -1 or not Input.is_joy_known(active_joypad_device):
			active_joypad_device = device
		
		# Only toast if it's a real gamepad (or became the active device)
		if is_gamepad or device == active_joypad_device:
			_gamepad_toast(true)
	else:
		# Check if the disconnected device was a tracked gamepad or the active device
		var was_gamepad := _known_gamepads.has(device) or (device == active_joypad_device)
		_known_gamepads.erase(device)
		
		# If the active controller was disconnected, find the next best one
		if device == active_joypad_device:
			active_joypad_device = _find_best_joypad()
		
		# Toast if a real gamepad was disconnected
		if was_gamepad:
			_gamepad_toast(false)
	
	gamepad_input_enabled = (active_joypad_device != -1)

func _gamepad_toast(connected: bool) -> void:
	if not TreeRefs.toaster:
		return
	
	if connected:
		TreeRefs.toaster.toast(
			preload("res://Sprites/kenney_input-prompts_1.5/Flairs/Vector/controller_generic.svg"),
			"Gamepad Connected!"
		)
	else:
		TreeRefs.toaster.toast(
			preload("res://Sprites/kenney_input-prompts_1.5/Flairs/Vector/controller_disconnected.svg"),
			"Gamepad Disconnected!"
		)

func extreme_feedback(strength: float, duration = 0.1) -> void:
	Input.start_joy_vibration(active_joypad_device, strength * 0.2, strength, duration)
	

func soft_feedback(strength: float, duration = 0.1) -> void:
	Input.start_joy_vibration(active_joypad_device, strength, 0.0, duration)

func trigger_damage_feedback(strength: float = 1.0) -> void:
	extreme_feedback(clamp(strength, 0.1, 1.0), 0.2)

func trigger_interaction_feedback(strength: float = 0.5) -> void:
	soft_feedback(clamp(strength, 0.1, 1.0), 0.08)

func trigger_jump_feedback(strength: float = 0.3) -> void:
	soft_feedback(clamp(strength, 0.1, 1.0), 0.06)

func _get_current_platform() -> int:
	var platform = 2 # Default to Xbox
	var dev: int = active_joypad_device if active_joypad_device != -1 else 0
	var joy_name = Input.get_joy_name(dev).to_lower()
	
	if joy_name.contains("playstation"): platform = 0
	elif joy_name.contains("nintendo"): platform = 1
	return platform

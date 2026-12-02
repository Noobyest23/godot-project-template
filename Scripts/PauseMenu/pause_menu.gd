@icon("res://addons/at-icons/control/pause.svg")
class_name PauseMenu
extends PanelContainer

@onready var description_label = $HBoxContainer/VBoxContainer/ScrollContainer/Description
@onready var tab_container: TabContainer = $HBoxContainer/TabContainer
@export var gamma_2d_overlay: CanvasLayer
@export var world_environment: WorldEnvironment

@export var right_bumper_icon: Texture
@export var left_bumper_icon: Texture
@export var back_button_icon: Texture

@export var rebindable_controls: Array[InputEventAction]
var waiting_for_rebind_input_keyboard: bool = false
var waiting_for_rebind_input_controller: bool = false
signal rebound_selected(event: InputEvent)

var _default_keybinds: Dictionary = {}
var _focus_memory: Dictionary = {}

const LOCALE_MAP: Array[String] = ["en", "es", "fr", "de", "ja"]
const GAMEPLAY_SETTING_KEYS: Array[String] = [
	"invert_mouse_x",
	"invert_mouse_y",
	"invert_controller_x",
	"invert_controller_y",
	"touch_controls_mode",
	"language",
	"ui_scale",
	"colorblind_mode",
	"colorblind_intensity",
	"screen_shake_enabled",
	"screen_shake_intensity",
]

var _inv_mouse_x_toggle: CheckButton
var _inv_mouse_y_toggle: CheckButton
var _inv_ctrl_x_toggle: CheckButton
var _inv_ctrl_y_toggle: CheckButton
var _touch_controls_opt: OptionButton
var _language_opt: OptionButton
var _ui_scale_slider: HSlider
var _colorblind_opt: OptionButton
var _colorblind_intensity_slider: HSlider
var _screen_shake_toggle: CheckButton
var _screen_shake_intensity_slider: HSlider
var _extra_settings: Array[ExtraSetting] = []
var _extra_setting_controls: Dictionary = {}
# Called when the node enters the scene tree for the first time.

@export var ignore_keybind: bool = false

@export var serialized_keybinds: Dictionary:
	get:
		var data = {}
		for action_resource in rebindable_controls:
			var action_name = action_resource.action
			var events = InputMap.action_get_events(action_name)
			# Store the first valid event for this action (or all of them)
			if events.size() > 0:
				data[action_name] = events
		return data
	set(value):
		# This runs when the Savable system calls _load
		for action_name in value:
			var events: Array = value[action_name]
			InputMap.action_erase_events(action_name)
			for event in events:
				InputMap.action_add_event(action_name, event)
		
		# Refresh your UI icons after loading
		_refresh_keybind_buttons()

@export var serialized_gameplay_settings: Dictionary:
	get:
		var data: Dictionary = {}
		for key in GAMEPLAY_SETTING_KEYS:
			data[key] = GameplaySettings.get(key)
		for setting in _extra_settings:
			if not setting.setting_name.is_empty() and setting.setting_name in GameplaySettings:
				data[setting.setting_name] = GameplaySettings.get(setting.setting_name)
		return data
	set(value):
		# This runs when the Savable system calls _load
		for key in GAMEPLAY_SETTING_KEYS:
			if value.has(key):
				GameplaySettings.set(key, value[key])
		for setting in _extra_settings:
			if not setting.setting_name.is_empty() and value.has(setting.setting_name) and setting.setting_name in GameplaySettings:
				GameplaySettings.set(setting.setting_name, value[setting.setting_name])
		_sync_gameplay_settings_ui()

func _enter_tree() -> void:
	TreeRefs.pause_menu = self

func _ready() -> void:
	# Record default keybinds for reset functionality
	for action in rebindable_controls:
		_default_keybinds[action.action] = InputMap.action_get_events(action.action).duplicate(true)

	# Bind the description of buttons to the Description Label
	_connect_focus_to_description(self)
	# Close menu button
	$HBoxContainer/VBoxContainer/CloseButton.pressed.connect(_on_close_button_pressed)
	# Disable the HDR checkbox if hdr is unsupported
	$HBoxContainer/TabContainer/Display/ScrollContainer/VBoxContainer/HDR.disabled = not DisplayServer.window_is_hdr_output_supported()
	# Fullscreen button
	$HBoxContainer/TabContainer/Display/ScrollContainer/VBoxContainer/Fullscreen.toggled.connect(_on_fullscreen_toggled)
	# Resolution Options
	$HBoxContainer/TabContainer/Display/ScrollContainer/VBoxContainer/Resolution/OptionButton.item_selected.connect(_on_resolution_option_changed)
	# Anti-Aliasing Options
	$"HBoxContainer/TabContainer/Display/ScrollContainer/VBoxContainer/Anti Aliasing/OptionButton".item_selected.connect(_on_antialiasing_option_changed)
	# HDR button
	$HBoxContainer/TabContainer/Display/ScrollContainer/VBoxContainer/HDR.toggled.connect(_on_hdr_toggled)
	# VSync button
	$HBoxContainer/TabContainer/Display/ScrollContainer/VBoxContainer/Vsync.toggled.connect(_on_vsync_toggled)
	# Brightness slider
	if gamma_2d_overlay:
		$HBoxContainer/TabContainer/Display/ScrollContainer/VBoxContainer/Brightness/HSlider.value_changed.connect(_on_brightness_changed)
	else:
		$HBoxContainer/TabContainer/Display/ScrollContainer/VBoxContainer/Brightness.visible = false
	# Shadow Quality
	$"HBoxContainer/TabContainer/Graphics/ScrollContainer/VBoxContainer/Shadow Quality/OptionButton".item_selected.connect(_shadow_quality_changed)
	# Texture Quality
	$"HBoxContainer/TabContainer/Graphics/ScrollContainer/VBoxContainer/Texture Quality/OptionButton".item_selected.connect(_texture_quality_changed)
	if world_environment:
		# SSAO button
		$HBoxContainer/TabContainer/Graphics/ScrollContainer/VBoxContainer/SSAO.toggled.connect(_ssao_changed)
		# SSR button
		$HBoxContainer/TabContainer/Graphics/ScrollContainer/VBoxContainer/SSR.toggled.connect(_ssr_changed)
		# Bloom Slider
		$HBoxContainer/TabContainer/Graphics/ScrollContainer/VBoxContainer/Bloom/HSlider.value_changed.connect(_bloom_intensity_changed)
		# Tonemap
		$HBoxContainer/TabContainer/Graphics/ScrollContainer/VBoxContainer/Tonemap/OptionButton.item_selected.connect(_tonemap_changed)
		# SDFGI button
		$HBoxContainer/TabContainer/Graphics/ScrollContainer/VBoxContainer/SDFGI.toggled.connect(_sdfgi_changed)
	else:
		$HBoxContainer/TabContainer/Graphics/ScrollContainer/VBoxContainer/SSAO.visible = false
		$HBoxContainer/TabContainer/Graphics/ScrollContainer/VBoxContainer/SSR.visible = false
		$HBoxContainer/TabContainer/Graphics/ScrollContainer/VBoxContainer/Bloom.visible = false
		$HBoxContainer/TabContainer/Graphics/ScrollContainer/VBoxContainer/Tonemap.visible = false
		$HBoxContainer/TabContainer/Graphics/ScrollContainer/VBoxContainer/SDFGI.visible = false
	
	# Automatically Detect Audio Busses
	for i in range(AudioServer.bus_count):
		var bus_name = AudioServer.get_bus_name(i)
		if (bus_name == "Master"):
			continue
		
		var inst = $HBoxContainer/TabContainer/Audio/ScrollContainer/VBoxContainer/Master.duplicate()
		inst.name = bus_name
		inst.get_node("HSlider").value_changed.connect(_audio_slider_changed.bind(bus_name))
		inst.get_node("Label").text = bus_name
		inst.get_node("Savable").node = inst.get_node("HSlider")
		$HBoxContainer/TabContainer/Audio/ScrollContainer/VBoxContainer.add_child(inst)
	
	$HBoxContainer/TabContainer/Audio/ScrollContainer/VBoxContainer/Master/HSlider.value_changed.connect(_audio_slider_changed.bind("Master"))
	# Make a rebindable button for every rebindable input action
	var keyboard_and_mouse_container = $"HBoxContainer/TabContainer/Keyboard & Mouse/ScrollContainer/VBoxContainer/HBoxContainer"
	var controller_container = $HBoxContainer/TabContainer/Controller/ScrollContainer/VBoxContainer/HBoxContainer
	
	if (rebindable_controls.size() > 0):
		for action in rebindable_controls:
			var events = InputMap.action_get_events(action.action)
			for event in events:
				if event is InputEventKey:
					var button = Button.new()
					
					var key_text = OS.get_keycode_string(event.physical_keycode)
					
					button.icon = InputIconTranslater._translate_keyboard(key_text)
					button.text = action.action
					button.pressed.connect(_rebind_keyboard_and_mouse_action.bind(button.text, button))
					button.add_to_group("SettingsOption")
					keyboard_and_mouse_container.add_child(button)
				elif event is InputEventJoypadButton:
					var button = Button.new()
					var platform = GameplaySettings._get_current_platform()
					
					button.icon = InputIconTranslater._translate_controller(event.button_index, platform)
					button.text = action.action
					button.pressed.connect(_rebind_controller.bind(button.text, button))
					button.add_to_group("SettingsOption")
					controller_container.add_child(button)
				elif event is InputEventJoypadMotion:
					var button = Button.new()
					var platform = GameplaySettings._get_current_platform()
					
					button.icon = InputIconTranslater._translate_controller(event.axis, platform, true)
					button.text = action.action
					button.pressed.connect(_rebind_controller.bind(button.text, button))
					button.add_to_group("SettingsOption")
					controller_container.add_child(button)
		
	
	# look sens mouse
	var mouse_slider = $"HBoxContainer/TabContainer/Keyboard & Mouse/ScrollContainer/VBoxContainer/LookSens/HSlider"
	mouse_slider.value_changed.connect(_look_sens_mouse_changed)
	var mouse_spin = SpinBox.new()
	mouse_spin.min_value = 0.1
	mouse_spin.max_value = 5.0
	mouse_spin.step = 0.05
	mouse_spin.value = mouse_slider.value
	mouse_spin.custom_minimum_size = Vector2(75, 0)
	mouse_spin.add_to_group("SettingsOption")
	mouse_spin.editor_description = "Direct numerical input for mouse look sensitivity"
	$"HBoxContainer/TabContainer/Keyboard & Mouse/ScrollContainer/VBoxContainer/LookSens".add_child(mouse_spin)
	mouse_slider.value_changed.connect(func(v): mouse_spin.set_value_no_signal(v))
	mouse_spin.value_changed.connect(func(v): mouse_slider.value = v)

	# look sens controller
	var ctrl_slider = $HBoxContainer/TabContainer/Controller/ScrollContainer/VBoxContainer/LookSens/HSlider
	ctrl_slider.value_changed.connect(_look_sens_controller_changed)
	var ctrl_spin = SpinBox.new()
	ctrl_spin.min_value = 0.1
	ctrl_spin.max_value = 5.0
	ctrl_spin.step = 0.05
	ctrl_spin.value = ctrl_slider.value
	ctrl_spin.custom_minimum_size = Vector2(75, 0)
	ctrl_spin.add_to_group("SettingsOption")
	ctrl_spin.editor_description = "Direct numerical input for controller look sensitivity"
	$HBoxContainer/TabContainer/Controller/ScrollContainer/VBoxContainer/LookSens.add_child(ctrl_spin)
	ctrl_slider.value_changed.connect(func(v): ctrl_spin.set_value_no_signal(v))
	ctrl_spin.value_changed.connect(func(v): ctrl_slider.value = v)

	# Invert toggles & Reset for Keyboard & Mouse
	var kbm_vbox = $"HBoxContainer/TabContainer/Keyboard & Mouse/ScrollContainer/VBoxContainer"
	_inv_mouse_x_toggle = CheckButton.new()
	_inv_mouse_x_toggle.text = "Invert Mouse X"
	_inv_mouse_x_toggle.editor_description = "Inverts horizontal mouse looking"
	_inv_mouse_x_toggle.toggled.connect(func(on): GameplaySettings.invert_mouse_x = on)
	_inv_mouse_x_toggle.add_to_group("SettingsOption")
	kbm_vbox.add_child(_inv_mouse_x_toggle)
	
	_inv_mouse_y_toggle = CheckButton.new()
	_inv_mouse_y_toggle.text = "Invert Mouse Y"
	_inv_mouse_y_toggle.editor_description = "Inverts vertical mouse looking"
	_inv_mouse_y_toggle.toggled.connect(func(on): GameplaySettings.invert_mouse_y = on)
	_inv_mouse_y_toggle.add_to_group("SettingsOption")
	kbm_vbox.add_child(_inv_mouse_y_toggle)

	var reset_kbm = Button.new()
	reset_kbm.text = "Reset Keyboard & Mouse to Defaults"
	reset_kbm.editor_description = "Restores default keyboard and mouse bindings"
	reset_kbm.pressed.connect(_reset_keyboard_defaults)
	reset_kbm.add_to_group("SettingsOption")
	kbm_vbox.add_child(reset_kbm)

	# Invert toggles & Reset for Controller
	var ctrl_vbox = $HBoxContainer/TabContainer/Controller/ScrollContainer/VBoxContainer
	_inv_ctrl_x_toggle = CheckButton.new()
	_inv_ctrl_x_toggle.text = "Invert Controller X"
	_inv_ctrl_x_toggle.editor_description = "Inverts horizontal controller stick looking"
	_inv_ctrl_x_toggle.toggled.connect(func(on): GameplaySettings.invert_controller_x = on)
	_inv_ctrl_x_toggle.add_to_group("SettingsOption")
	ctrl_vbox.add_child(_inv_ctrl_x_toggle)
	
	_inv_ctrl_y_toggle = CheckButton.new()
	_inv_ctrl_y_toggle.text = "Invert Controller Y"
	_inv_ctrl_y_toggle.editor_description = "Inverts vertical controller stick looking"
	_inv_ctrl_y_toggle.toggled.connect(func(on): GameplaySettings.invert_controller_y = on)
	_inv_ctrl_y_toggle.add_to_group("SettingsOption")
	ctrl_vbox.add_child(_inv_ctrl_y_toggle)

	var reset_ctrl = Button.new()
	reset_ctrl.text = "Reset Controller to Defaults"
	reset_ctrl.editor_description = "Restores default gamepad button and stick bindings"
	reset_ctrl.pressed.connect(_reset_controller_defaults)
	reset_ctrl.add_to_group("SettingsOption")
	ctrl_vbox.add_child(reset_ctrl)

	# Touch Controls Mode (Auto / Always On / Always Off)
	var touch_box = HBoxContainer.new()
	var touch_label = Label.new()
	touch_label.text = "On-Screen Touch Controls"
	touch_box.add_child(touch_label)
	_touch_controls_opt = OptionButton.new()
	_touch_controls_opt.add_item("Auto (Mobile/Touch)")
	_touch_controls_opt.add_item("Always On")
	_touch_controls_opt.add_item("Always Off")
	_touch_controls_opt.item_selected.connect(func(idx): GameplaySettings.touch_controls_mode = idx)
	_touch_controls_opt.editor_description = "Configures on-screen touch virtual joystick and action buttons"
	_touch_controls_opt.add_to_group("SettingsOption")
	touch_box.add_child(_touch_controls_opt)
	ctrl_vbox.add_child(touch_box)

	_setup_accessibility_tab()
	_setup_graphics_presets()

	
	
	# fog button
	$"HBoxContainer/TabContainer/Graphics/ScrollContainer/VBoxContainer/Volumetric Fog".toggled.connect(_volumetric_fog_changed)
	
	GameplaySettings.gamepad_input_changed.connect(_update_button_icons)
	GameplaySettings.active_joypad_changed.connect(_update_button_icons)
	tab_container.tab_changed.connect(_on_tab_changed)
	
	_setup_extra_settings()
	_sync_gameplay_settings_ui()
	_update_button_icons()
	_connect_focus_to_description(self)

func _on_tab_changed(tab_idx: int) -> void:
	_update_button_icons()
	_restore_tab_focus(tab_idx)
	

func _on_close_button_pressed() -> void:
	if last_active_layer:
		last_active_layer.active_layer = true
	else:
		get_parent().active_layer = false
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	get_parent().get_parent()._trigger_save()

func _open() -> void:
	last_active_layer = get_parent().get_active_layer()
	get_parent().active_layer = true
	$HBoxContainer/TabContainer/Display.visible = true
	_restore_tab_focus(tab_container.current_tab)
	_update_button_icons()

var last_active_layer : UILayer

func _unhandled_input(event: InputEvent) -> void:
	if (waiting_for_rebind_input_controller or waiting_for_rebind_input_keyboard) and event.is_action_pressed("pause_menu_open"):
		waiting_for_rebind_input_controller = false
		waiting_for_rebind_input_keyboard = false
		rebound_selected.emit(null)
		get_viewport().set_input_as_handled()
		return
	
	if (waiting_for_rebind_input_keyboard):
		if event is InputEventKey:
			rebound_selected.emit(event)
		elif event is InputEventMouseButton:
			rebound_selected.emit(event)
		
		get_viewport().set_input_as_handled()
		return
	elif (waiting_for_rebind_input_controller):
		if event is InputEventJoypadButton:
			rebound_selected.emit(event)
		elif event is InputEventJoypadMotion:
			rebound_selected.emit(event)
		
		get_viewport().set_input_as_handled()
		return
	
	if waiting_for_rebind_input_controller or waiting_for_rebind_input_keyboard:
		get_viewport().set_input_as_handled()
		return
	
	if event.is_action_pressed("pause_menu_open") and not ignore_keybind:
		if !get_parent().active_layer:
			_open()
		else:
			_on_close_button_pressed()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("pause_menu_shift_right"):
		
		get_viewport().set_input_as_handled()
		
		if tab_container.get_tab_count() == tab_container.current_tab + 1:
			tab_container.current_tab = 0
		else:
			tab_container.current_tab += 1
		
		_restore_tab_focus(tab_container.current_tab)
		
	elif event.is_action_pressed("pause_menu_shift_left"):
		
		
		get_viewport().set_input_as_handled()
		
		if tab_container.current_tab == 0:
			tab_container.current_tab = tab_container.get_tab_count() - 1
		else:
			tab_container.current_tab -= 1
		
		_restore_tab_focus(tab_container.current_tab)
	


func _get_first_focusable(tab: Control) -> Control:
	for child in tab.get_children():
		
		if child.is_in_group("SettingsOption"):
			return child
		
		if child.get_child_count() > 0:
			var found = _get_first_focusable(child)
			if found:
				return found
	
	return null

func _restore_tab_focus(tab_index: int) -> void:
	if _focus_memory.has(tab_index) and is_instance_valid(_focus_memory[tab_index]) and _focus_memory[tab_index].is_inside_tree():
		_focus_memory[tab_index].grab_focus()
	else:
		var tab_ctrl = tab_container.get_current_tab_control()
		if tab_ctrl:
			var found = _get_first_focusable(tab_ctrl)
			if found:
				found.grab_focus()

func _on_control_focused(control: Control) -> void:
	if tab_container:
		_focus_memory[tab_container.current_tab] = control

func _connect_focus_to_description(parent: Node) -> void:
	for child in parent.get_children():
		if child is Control and child.is_in_group("SettingsOption"):
			if not child.focus_entered.is_connected(_change_description):
				child.focus_entered.connect(_change_description.bind(child))
				child.focus_entered.connect(_on_control_focused.bind(child))
				child.mouse_entered.connect(_change_description.bind(child))
		
		if child.get_child_count() > 0:
			_connect_focus_to_description(child)

func _refresh_keybind_buttons():
	var keyboard_and_mouse_container = $"HBoxContainer/TabContainer/Keyboard & Mouse/ScrollContainer/VBoxContainer/HBoxContainer"
	var controller_container = $HBoxContainer/TabContainer/Controller/ScrollContainer/VBoxContainer/HBoxContainer
	for i in range(rebindable_controls.size()):
		var button_keyboard : Button = keyboard_and_mouse_container.get_child(i)
		var button_controller : Button = controller_container.get_child(i)
		var action = rebindable_controls[i]
		var events = InputMap.action_get_events(action.action)
		for event in events:
			if event is InputEventKey:
				
				var key_text = OS.get_keycode_string(event.physical_keycode)
				
				button_keyboard.icon = InputIconTranslater._translate_keyboard(key_text)
				button_keyboard.text = action.action
			elif event is InputEventJoypadButton:
				var platform = GameplaySettings._get_current_platform()
				button_controller.icon = InputIconTranslater._translate_controller(event.button_index, platform)
				button_controller.text = action.action

			elif event is InputEventJoypadMotion:
				var platform = GameplaySettings._get_current_platform()
				button_controller.icon = InputIconTranslater._translate_controller(event.axis, platform, true)
				button_controller.text = action.action


func _update_button_icons(_ignore = 0, _ignore_2 = false) -> void:
	# toggle controller icons if gamepad input is enabled and active
	if GameplaySettings.gamepad_input_enabled and get_parent().active_layer:
		var dev: int = GameplaySettings.active_joypad_device if GameplaySettings and GameplaySettings.active_joypad_device != -1 else 0
		var joy_name := Input.get_joy_name(dev).to_lower()
		if joy_name.contains("playstation"):
			# playstation icons
			right_bumper_icon = preload("res://Sprites/kenney_input-prompts_1.5/PlayStation Series/Vector/playstation_trigger_r1_alternative.svg")
			left_bumper_icon = preload("res://Sprites/kenney_input-prompts_1.5/PlayStation Series/Vector/playstation_trigger_l1_alternative.svg")
			back_button_icon = preload("res://Sprites/kenney_input-prompts_1.5/PlayStation Series/Vector/playstation_button_color_circle.svg")
		elif joy_name.contains("nintendo"):
			# nintendo icons
			right_bumper_icon = preload("res://Sprites/kenney_input-prompts_1.5/Nintendo Switch/Vector/switch_button_r.svg")
			left_bumper_icon = preload("res://Sprites/kenney_input-prompts_1.5/Nintendo Switch/Vector/switch_button_l.svg")
			back_button_icon = preload("res://Sprites/kenney_input-prompts_1.5/Nintendo Switch/Vector/switch_button_b.svg")
		else:
			# fallback to xbox
			right_bumper_icon = preload("res://Sprites/kenney_input-prompts_1.5/Xbox Series/Vector/xbox_rb.svg")
			left_bumper_icon = preload("res://Sprites/kenney_input-prompts_1.5/Xbox Series/Vector/xbox_lb.svg")
			back_button_icon = preload("res://Sprites/kenney_input-prompts_1.5/Xbox Series/Vector/xbox_button_color_b.svg")
		
		$HBoxContainer/VBoxContainer/CloseButton.icon = back_button_icon
		
		
		var current_tab = tab_container.current_tab
		
		for i in range(tab_container.get_tab_count()):
			tab_container.set_tab_icon(i, null)
		
		if current_tab + 1 != tab_container.get_tab_count():
			tab_container.set_tab_icon(current_tab + 1, right_bumper_icon)
		else:
			tab_container.set_tab_icon(0, right_bumper_icon)
		if current_tab != 0:
			tab_container.set_tab_icon(current_tab - 1, left_bumper_icon)
		else:
			tab_container.set_tab_icon(tab_container.get_tab_count() - 1, left_bumper_icon)
		
	else:
		$HBoxContainer/VBoxContainer/CloseButton.icon = null
		
		for i in range(tab_container.get_tab_count()):
			tab_container.set_tab_icon(i, null)

func _change_description(focused_object: Node) -> void:
	description_label.text = focused_object.editor_description

func _on_fullscreen_toggled(option: bool) -> void:
	if option:
		get_window().mode = Window.MODE_FULLSCREEN
	else:
		get_window().mode = Window.MODE_WINDOWED

func _on_resolution_option_changed(option: int) -> void:
	match(option):
		0:
			# native
			DisplayServer.window_set_size(DisplayServer.get_display_safe_area().size)
		1:
			# 1280x720
			DisplayServer.window_set_size(Vector2i(1280, 720))
		2:
			# 1600x900
			DisplayServer.window_set_size(Vector2i(1600, 900))
		3:
			# 1920x1080
			DisplayServer.window_set_size(Vector2i(1920, 1080))
	
	get_window().move_to_center()

func _on_antialiasing_option_changed(option: int) -> void:
	match (option):
		0:
			# off
			var viewport = get_viewport()
			viewport.use_taa = false
			viewport.msaa_2d = Viewport.MSAA_DISABLED
			viewport.msaa_3d = Viewport.MSAA_DISABLED
			viewport.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED
		1: # msaa 2x
			var viewport = get_viewport()
			viewport.use_taa = false
			viewport.msaa_2d = Viewport.MSAA_2X
			viewport.msaa_3d = Viewport.MSAA_2X
			viewport.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED
		2: # msaa 4x
			var viewport = get_viewport()
			viewport.use_taa = false
			viewport.msaa_2d = Viewport.MSAA_4X
			viewport.msaa_3d = Viewport.MSAA_4X
			viewport.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED
		3: # msaa 8x
			var viewport = get_viewport()
			viewport.use_taa = false
			viewport.msaa_2d = Viewport.MSAA_8X
			viewport.msaa_3d = Viewport.MSAA_8X
			viewport.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED
		4: # TAA
			var viewport = get_viewport()
			viewport.use_taa = true
			viewport.msaa_2d = Viewport.MSAA_DISABLED
			viewport.msaa_3d = Viewport.MSAA_DISABLED
			viewport.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED
		5: # FXAA
			var viewport = get_viewport()
			viewport.use_taa = false
			viewport.msaa_2d = Viewport.MSAA_DISABLED
			viewport.msaa_3d = Viewport.MSAA_DISABLED
			viewport.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA
		6: # SMAA
			var viewport = get_viewport()
			viewport.use_taa = false
			viewport.msaa_2d = Viewport.MSAA_DISABLED
			viewport.msaa_3d = Viewport.MSAA_DISABLED
			viewport.screen_space_aa = Viewport.SCREEN_SPACE_AA_SMAA

func _on_hdr_toggled(option: bool):
	get_window().hdr_output_requested = option

func _on_vsync_toggled(option: bool):
	if (option):
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED)
	else:
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)

func _on_brightness_changed(option: float):
	if gamma_2d_overlay:
		gamma_2d_overlay._set_gamma(option)
	else:
		push_error("Gamma was changed, but there was no gamma overlay assigned to the pause menu!")
	

func _shadow_quality_changed(option: int):
	match(option):
		0:
			RenderingServer.positional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_HARD)
			RenderingServer.directional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_HARD)
		1:
			RenderingServer.positional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_SOFT_MEDIUM)
			RenderingServer.directional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_SOFT_MEDIUM)
		2:
			RenderingServer.positional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_SOFT_HIGH)
			RenderingServer.directional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_SOFT_HIGH)
		3:
			RenderingServer.positional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_SOFT_ULTRA)
			RenderingServer.directional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_SOFT_ULTRA)
	

func _texture_quality_changed(option: int):
	match(option):
		0:
			get_viewport().anisotropic_filtering_level = Viewport.ANISOTROPY_DISABLED
		1:
			get_viewport().anisotropic_filtering_level = Viewport.ANISOTROPY_4X
		2:
			get_viewport().anisotropic_filtering_level = Viewport.ANISOTROPY_8X
		3:
			get_viewport().anisotropic_filtering_level = Viewport.ANISOTROPY_16X

func _ssao_changed(option: bool):
	if world_environment:
		world_environment.environment.ssao_enabled = option
	else:
		push_error("SSAO was changed, but there was no world environment assigned to the pause menu!")

func _ssr_changed(option: bool):
	if world_environment:
		world_environment.environment.ssr_enabled = option
	else:
		push_error("SSR was changed, but there was no world environment assigned to the pause menu!")

func _bloom_intensity_changed(option: float):
	if world_environment:
		if option == 0.0:
			world_environment.environment.glow_enabled = false
		else:
			world_environment.environment.glow_enabled = true
			world_environment.environment.glow_bloom = option
	else:
		push_error("Bloom intensity was changed, but there was no world environment assigned to the pause menu!")

func _tonemap_changed(option: int):
	if world_environment:
		match(option):
			0:
				world_environment.environment.tonemap_mode = Environment.TONE_MAPPER_LINEAR
			1:
				world_environment.environment.tonemap_mode = Environment.TONE_MAPPER_REINHARDT
			2:
				world_environment.environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
			3:
				world_environment.environment.tonemap_mode = Environment.TONE_MAPPER_ACES
			4:
				world_environment.environment.tonemap_mode = Environment.TONE_MAPPER_AGX
	else:
		push_error("Tonemap was changed, but there was no world environment assigned to the pause menu!")

func _audio_slider_changed(option: float, bus: String) -> void:
	var bus_idx := AudioServer.get_bus_index(bus)
	AudioServer.set_bus_volume_linear(bus_idx, option)

func _rebind_keyboard_and_mouse_action(action: String, button: Button) -> void:
	button.text = "Waiting..."
	button.icon = null
	
	var original_event: InputEvent = null
	for old_event in InputMap.action_get_events(action):
		if old_event is InputEventKey or old_event is InputEventMouseButton:
			original_event = old_event
			break
	
	await get_tree().process_frame
	await get_tree().process_frame
	
	var rebind_done = false
	waiting_for_rebind_input_keyboard = true
	button.disabled = true
	$HBoxContainer/VBoxContainer/CloseButton.disabled = true
	while not rebind_done:
		var event = await rebound_selected
		
		# --- CANCEL REBIND ---
		if not event:
			if original_event:
				if original_event is InputEventKey:
					var key_text = OS.get_keycode_string(original_event.physical_keycode)
					button.icon = InputIconTranslater._translate_keyboard(key_text)
				# Note: If your translater supports mouse buttons, add an 'elif' here for InputEventMouseButton
			
			button.text = action
			waiting_for_rebind_input_keyboard = false
			rebind_done = true
			button.disabled = false
			$HBoxContainer/VBoxContainer/CloseButton.disabled = false
			continue
		
		# --- APPLY REBIND ---
		if event is InputEventKey or event is InputEventMouseButton:
			# Check for conflict with other actions
			var conflict_action = _find_conflicting_action(event, action)
			if conflict_action != "":
				for old_c in InputMap.action_get_events(conflict_action):
					if _events_match(old_c, event):
						InputMap.action_erase_event(conflict_action, old_c)
				if TreeRefs.toaster:
					TreeRefs.toaster.toast(null, "Key unmapped from '%s'" % conflict_action)

			# 1. Remove old keyboard/mouse events for this action
			for old_event in InputMap.action_get_events(action):
				if old_event is InputEventKey or old_event is InputEventMouseButton:
					InputMap.action_erase_event(action, old_event)
			
			# 2. Add the new one
			InputMap.action_add_event(action, event)
			
			# 3. Update the UI
			_refresh_keybind_buttons()
			
			button.text = action
			button.disabled = false
			$HBoxContainer/VBoxContainer/CloseButton.disabled = false
			waiting_for_rebind_input_keyboard = false
			rebind_done = true


func _rebind_controller(action: String, button: Button) -> void:
	button.text = "Waiting..."
	button.icon = null
	
	await get_tree().process_frame
	await get_tree().process_frame
	
	var original_event: InputEvent = null
	for old_event in InputMap.action_get_events(action):
		if old_event is InputEventJoypadButton or old_event is InputEventJoypadMotion:
			original_event = old_event
			break
	
	var rebind_done = false
	waiting_for_rebind_input_controller = true
	button.disabled = true
	$HBoxContainer/VBoxContainer/CloseButton.disabled = true
	while not rebind_done:
		var event = await rebound_selected
		
		# --- CANCEL REBIND ---
		if not event:
			if original_event:
				var platform = GameplaySettings._get_current_platform()
				if original_event is InputEventJoypadButton:
					button.icon = InputIconTranslater._translate_controller(original_event.button_index, platform, false)
				elif original_event is InputEventJoypadMotion:
					button.icon = InputIconTranslater._translate_controller(original_event.axis, platform, true)
			
			button.text = action
			waiting_for_rebind_input_controller = false
			rebind_done = true
			button.disabled = false
			$HBoxContainer/VBoxContainer/CloseButton.disabled = false
			continue
		
		# --- APPLY REBIND ---
		if event is InputEventJoypadButton or event is InputEventJoypadMotion:
			# Ignore minor stick drift (deadzone check)
			if event is InputEventJoypadMotion and abs(event.axis_value) < 0.5:
				continue

			# Check for conflict with other actions
			var conflict_action = _find_conflicting_action(event, action)
			if conflict_action != "":
				for old_c in InputMap.action_get_events(conflict_action):
					if _events_match(old_c, event):
						InputMap.action_erase_event(conflict_action, old_c)
				if TreeRefs.toaster:
					TreeRefs.toaster.toast(null, "Button unmapped from '%s'" % conflict_action)
				
			# 1. Remove old controller events
			for old_event in InputMap.action_get_events(action):
				if old_event is InputEventJoypadButton or old_event is InputEventJoypadMotion:
					InputMap.action_erase_event(action, old_event)
			
			# 2. Add new event
			InputMap.action_add_event(action, event)
			
			# 3. Update UI
			_refresh_keybind_buttons()
				
			button.text = action
			button.disabled = false
			$HBoxContainer/VBoxContainer/CloseButton.disabled = false
			waiting_for_rebind_input_controller = false
			rebind_done = true

func _sdfgi_changed(option: bool) -> void:
	if world_environment:
		world_environment.environment.sdfgi_enabled = option
	else:
		push_error("SDFGI was changed, but there was no world environment assigned to the pause menu!")

func _look_sens_mouse_changed(value: float) -> void:
	GameplaySettings.look_sens_mouse = value

func _look_sens_controller_changed(value: float) -> void:
	GameplaySettings.look_sens_controller = value

func _volumetric_fog_changed(value: bool) -> void:
	if world_environment:
		world_environment.environment.volumetric_fog_enabled = value
	else:
		push_error("Volumetric Fog was changed, but there was no world environment assigned to the pause menu!")

func _find_conflicting_action(event: InputEvent, current_action: String) -> String:
	for action_res in rebindable_controls:
		var act = action_res.action
		if act == current_action:
			continue
		for existing_event in InputMap.action_get_events(act):
			if _events_match(existing_event, event):
				return act
	return ""

func _events_match(a: InputEvent, b: InputEvent) -> bool:
	if not a or not b:
		return false
	if a is InputEventKey and b is InputEventKey:
		return a.physical_keycode == b.physical_keycode and a.keycode == b.keycode
	elif a is InputEventMouseButton and b is InputEventMouseButton:
		return a.button_index == b.button_index
	elif a is InputEventJoypadButton and b is InputEventJoypadButton:
		return a.button_index == b.button_index
	elif a is InputEventJoypadMotion and b is InputEventJoypadMotion:
		return a.axis == b.axis and sign(a.axis_value) == sign(b.axis_value)
	return false

func _reset_keyboard_defaults() -> void:
	for action_res in rebindable_controls:
		var action_name = action_res.action
		var default_events = _default_keybinds.get(action_name, [])
		for old_ev in InputMap.action_get_events(action_name):
			if old_ev is InputEventKey or old_ev is InputEventMouseButton:
				InputMap.action_erase_event(action_name, old_ev)
		for def_ev in default_events:
			if def_ev is InputEventKey or def_ev is InputEventMouseButton:
				InputMap.action_add_event(action_name, def_ev)
	_refresh_keybind_buttons()
	if TreeRefs.toaster:
		TreeRefs.toaster.toast(null, "Keyboard controls reset to defaults")

func _reset_controller_defaults() -> void:
	for action_res in rebindable_controls:
		var action_name = action_res.action
		var default_events = _default_keybinds.get(action_name, [])
		for old_ev in InputMap.action_get_events(action_name):
			if old_ev is InputEventJoypadButton or old_ev is InputEventJoypadMotion:
				InputMap.action_erase_event(action_name, old_ev)
		for def_ev in default_events:
			if def_ev is InputEventJoypadButton or def_ev is InputEventJoypadMotion:
				InputMap.action_add_event(action_name, def_ev)
	_refresh_keybind_buttons()
	if TreeRefs.toaster:
		TreeRefs.toaster.toast(null, "Controller controls reset to defaults")

func _setup_accessibility_tab() -> void:
	var access_panel = PanelContainer.new()
	access_panel.name = "Accessibility"
	access_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	var scroll = ScrollContainer.new()
	scroll.follow_focus = true
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	access_panel.add_child(scroll)

	var vbox = VBoxContainer.new()
	vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(vbox)

	# 1. Language OptionButton
	var lang_row = HBoxContainer.new()
	var lang_label = Label.new()
	lang_label.text = "Language"
	lang_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lang_row.add_child(lang_label)
	_language_opt = OptionButton.new()
	_language_opt.add_item("English (en)", 0)
	_language_opt.add_item("Español (es)", 1)
	_language_opt.add_item("Français (fr)", 2)
	_language_opt.add_item("Deutsch (de)", 3)
	_language_opt.add_item("日本語 (ja)", 4)
	_language_opt.item_selected.connect(func(idx):
		if idx >= 0 and idx < LOCALE_MAP.size():
			GameplaySettings.language = LOCALE_MAP[idx]
	)
	_language_opt.editor_description = "Selects the in-game display language."
	_language_opt.add_to_group("SettingsOption")
	lang_row.add_child(_language_opt)
	vbox.add_child(lang_row)

	# 2. UI Scale Slider
	var ui_scale_row = HBoxContainer.new()
	var ui_scale_label = Label.new()
	ui_scale_label.text = "UI Scale"
	ui_scale_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ui_scale_row.add_child(ui_scale_label)
	_ui_scale_slider = HSlider.new()
	_ui_scale_slider.min_value = 0.75
	_ui_scale_slider.max_value = 1.5
	_ui_scale_slider.step = 0.05
	_ui_scale_slider.custom_minimum_size = Vector2(160, 0)
	_ui_scale_slider.value_changed.connect(func(val):
		GameplaySettings.ui_scale = val
	)
	_ui_scale_slider.editor_description = "Adjusts overall user interface scaling factor."
	_ui_scale_slider.add_to_group("SettingsOption")
	ui_scale_row.add_child(_ui_scale_slider)
	vbox.add_child(ui_scale_row)

	# 3. Colorblind Filter OptionButton
	var cb_row = HBoxContainer.new()
	var cb_label = Label.new()
	cb_label.text = "Colorblind Filter"
	cb_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cb_row.add_child(cb_label)
	_colorblind_opt = OptionButton.new()
	_colorblind_opt.add_item("None (Off)", 0)
	_colorblind_opt.add_item("Protanopia (Red-blind)", 1)
	_colorblind_opt.add_item("Deuteranopia (Green-blind)", 2)
	_colorblind_opt.add_item("Tritanopia (Blue-blind)", 3)
	_colorblind_opt.add_item("Achromatopsia (Monochrome)", 4)
	_colorblind_opt.add_item("High Contrast", 5)
	_colorblind_opt.item_selected.connect(func(idx):
		GameplaySettings.colorblind_mode = idx
	)
	_colorblind_opt.editor_description = "Applies full-screen color correction filters for color vision deficiencies."
	_colorblind_opt.add_to_group("SettingsOption")
	cb_row.add_child(_colorblind_opt)
	vbox.add_child(cb_row)

	# 4. Colorblind Intensity Slider
	var cbi_row = HBoxContainer.new()
	var cbi_label = Label.new()
	cbi_label.text = "Filter Intensity"
	cbi_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cbi_row.add_child(cbi_label)
	_colorblind_intensity_slider = HSlider.new()
	_colorblind_intensity_slider.min_value = 0.0
	_colorblind_intensity_slider.max_value = 1.0
	_colorblind_intensity_slider.step = 0.05
	_colorblind_intensity_slider.custom_minimum_size = Vector2(160, 0)
	_colorblind_intensity_slider.value_changed.connect(func(val):
		GameplaySettings.colorblind_intensity = val
	)
	_colorblind_intensity_slider.editor_description = "Adjusts the strength of the active colorblind filter."
	_colorblind_intensity_slider.add_to_group("SettingsOption")
	cbi_row.add_child(_colorblind_intensity_slider)
	vbox.add_child(cbi_row)

	# 5. Screen Shake Toggle
	_screen_shake_toggle = CheckButton.new()
	_screen_shake_toggle.text = "Screen Shake"
	_screen_shake_toggle.toggled.connect(func(pressed):
		GameplaySettings.screen_shake_enabled = pressed
	)
	_screen_shake_toggle.editor_description = "Enables or disables camera screen shake during impacts and explosions."
	_screen_shake_toggle.add_to_group("SettingsOption")
	vbox.add_child(_screen_shake_toggle)

	# 6. Screen Shake Intensity Slider
	var shake_int_row = HBoxContainer.new()
	var shake_int_label = Label.new()
	shake_int_label.text = "Shake Intensity"
	shake_int_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	shake_int_row.add_child(shake_int_label)
	_screen_shake_intensity_slider = HSlider.new()
	_screen_shake_intensity_slider.min_value = 0.0
	_screen_shake_intensity_slider.max_value = 2.0
	_screen_shake_intensity_slider.step = 0.1
	_screen_shake_intensity_slider.custom_minimum_size = Vector2(160, 0)
	_screen_shake_intensity_slider.value_changed.connect(func(val):
		GameplaySettings.screen_shake_intensity = val
	)
	_screen_shake_intensity_slider.editor_description = "Scales the amplitude of screen shake effects."
	_screen_shake_intensity_slider.add_to_group("SettingsOption")
	shake_int_row.add_child(_screen_shake_intensity_slider)
	vbox.add_child(shake_int_row)

	tab_container.add_child(access_panel)
	_connect_focus_to_description(access_panel)
	_sync_gameplay_settings_ui()

func _sync_gameplay_settings_ui() -> void:
	if _inv_mouse_x_toggle:
		_inv_mouse_x_toggle.set_pressed_no_signal(GameplaySettings.invert_mouse_x)
	if _inv_mouse_y_toggle:
		_inv_mouse_y_toggle.set_pressed_no_signal(GameplaySettings.invert_mouse_y)
	if _inv_ctrl_x_toggle:
		_inv_ctrl_x_toggle.set_pressed_no_signal(GameplaySettings.invert_controller_x)
	if _inv_ctrl_y_toggle:
		_inv_ctrl_y_toggle.set_pressed_no_signal(GameplaySettings.invert_controller_y)
	if _touch_controls_opt:
		_touch_controls_opt.select(GameplaySettings.touch_controls_mode)
	if _language_opt:
		var sel_idx = 0
		for i in range(LOCALE_MAP.size()):
			if GameplaySettings.language.begins_with(LOCALE_MAP[i]):
				sel_idx = i
				break
		_language_opt.select(sel_idx)
	if _ui_scale_slider:
		_ui_scale_slider.set_value_no_signal(GameplaySettings.ui_scale)
	if _colorblind_opt:
		_colorblind_opt.select(GameplaySettings.colorblind_mode)
	if _colorblind_intensity_slider:
		_colorblind_intensity_slider.set_value_no_signal(GameplaySettings.colorblind_intensity)
	if _screen_shake_toggle:
		_screen_shake_toggle.set_pressed_no_signal(GameplaySettings.screen_shake_enabled)
	if _screen_shake_intensity_slider:
		_screen_shake_intensity_slider.set_value_no_signal(GameplaySettings.screen_shake_intensity)
	for s_name in _extra_setting_controls:
		if not (s_name in GameplaySettings):
			continue
		var val = GameplaySettings.get(s_name)
		var ctrl = _extra_setting_controls[s_name]
		if ctrl is CheckButton:
			ctrl.set_pressed_no_signal(bool(val))
		elif ctrl is HSlider:
			ctrl.set_value_no_signal(float(val))
		elif ctrl is OptionButton:
			var idx := int(val)
			if idx >= 0 and idx < ctrl.item_count:
				ctrl.select(idx)

func _setup_graphics_presets() -> void:
	var graphics_vbox = $HBoxContainer/TabContainer/Graphics/ScrollContainer/VBoxContainer
	if not graphics_vbox:
		return
	
	var preset_row = HBoxContainer.new()
	var label = Label.new()
	label.text = "Rendering Profile"
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	preset_row.add_child(label)
	
	var preset_opt = OptionButton.new()
	preset_opt.add_item("Custom", 0)
	preset_opt.add_item("Low (Mobile)", 1)
	preset_opt.add_item("Medium", 2)
	preset_opt.add_item("High (Desktop)", 3)
	preset_opt.add_item("Ultra", 4)
	preset_opt.selected = 0
	preset_opt.editor_description = "Quickly applies performance or visual quality rendering presets."
	preset_opt.add_to_group("SettingsOption")
	preset_opt.item_selected.connect(_on_rendering_preset_selected)
	preset_row.add_child(preset_opt)
	
	graphics_vbox.add_child(preset_row)
	graphics_vbox.move_child(preset_row, 0)

func _on_rendering_preset_selected(idx: int) -> void:
	if idx == 0:
		return
	
	var shadow_opt: OptionButton = get_node_or_null("HBoxContainer/TabContainer/Graphics/ScrollContainer/VBoxContainer/Shadow Quality/OptionButton")
	var tex_opt: OptionButton = get_node_or_null("HBoxContainer/TabContainer/Graphics/ScrollContainer/VBoxContainer/Texture Quality/OptionButton")
	var ssao_chk: CheckButton = get_node_or_null("HBoxContainer/TabContainer/Graphics/ScrollContainer/VBoxContainer/SSAO")
	var ssr_chk: CheckButton = get_node_or_null("HBoxContainer/TabContainer/Graphics/ScrollContainer/VBoxContainer/SSR")
	var sdfgi_chk: CheckButton = get_node_or_null("HBoxContainer/TabContainer/Graphics/ScrollContainer/VBoxContainer/SDFGI")
	var fog_chk: CheckButton = get_node_or_null("HBoxContainer/TabContainer/Graphics/ScrollContainer/VBoxContainer/Volumetric Fog")
	var tonemap_opt: OptionButton = get_node_or_null("HBoxContainer/TabContainer/Graphics/ScrollContainer/VBoxContainer/Tonemap/OptionButton")

	match idx:
		1: # Low / Mobile
			if shadow_opt: shadow_opt.selected = 0; _shadow_quality_changed(0)
			if tex_opt: tex_opt.selected = 0; _texture_quality_changed(0)
			if ssao_chk and world_environment: ssao_chk.button_pressed = false; _ssao_changed(false)
			if ssr_chk and world_environment: ssr_chk.button_pressed = false; _ssr_changed(false)
			if sdfgi_chk and world_environment: sdfgi_chk.button_pressed = false; _sdfgi_changed(false)
			if fog_chk and world_environment: fog_chk.button_pressed = false; _volumetric_fog_changed(false)
			if tonemap_opt and world_environment: tonemap_opt.selected = 0; _tonemap_changed(0)
		2: # Medium
			if shadow_opt: shadow_opt.selected = 1; _shadow_quality_changed(1)
			if tex_opt: tex_opt.selected = 1; _texture_quality_changed(1)
			if ssao_chk and world_environment: ssao_chk.button_pressed = true; _ssao_changed(true)
			if ssr_chk and world_environment: ssr_chk.button_pressed = false; _ssr_changed(false)
			if sdfgi_chk and world_environment: sdfgi_chk.button_pressed = false; _sdfgi_changed(false)
			if fog_chk and world_environment: fog_chk.button_pressed = false; _volumetric_fog_changed(false)
			if tonemap_opt and world_environment: tonemap_opt.selected = 1; _tonemap_changed(1)
		3: # High
			if shadow_opt: shadow_opt.selected = 2; _shadow_quality_changed(2)
			if tex_opt: tex_opt.selected = 2; _texture_quality_changed(2)
			if ssao_chk and world_environment: ssao_chk.button_pressed = true; _ssao_changed(true)
			if ssr_chk and world_environment: ssr_chk.button_pressed = true; _ssr_changed(true)
			if sdfgi_chk and world_environment: sdfgi_chk.button_pressed = true; _sdfgi_changed(true)
			if fog_chk and world_environment: fog_chk.button_pressed = true; _volumetric_fog_changed(true)
			if tonemap_opt and world_environment: tonemap_opt.selected = 2; _tonemap_changed(2)
		4: # Ultra
			if shadow_opt: shadow_opt.selected = 3; _shadow_quality_changed(3)
			if tex_opt: tex_opt.selected = 2; _texture_quality_changed(2)
			if ssao_chk and world_environment: ssao_chk.button_pressed = true; _ssao_changed(true)
			if ssr_chk and world_environment: ssr_chk.button_pressed = true; _ssr_changed(true)
			if sdfgi_chk and world_environment: sdfgi_chk.button_pressed = true; _sdfgi_changed(true)
			if fog_chk and world_environment: fog_chk.button_pressed = true; _volumetric_fog_changed(true)
			if tonemap_opt and world_environment: tonemap_opt.selected = 2; _tonemap_changed(2)
	
	if TreeRefs.toaster:
		TreeRefs.toaster.toast(null, "Rendering profile applied")

func _setup_extra_settings() -> void:
	var gameplay_vbox = $HBoxContainer/TabContainer/Gameplay/ScrollContainer/VBoxContainer
	if not gameplay_vbox:
		return

	var dir = DirAccess.open("res://Resources/ExtraSettings")
	if not dir:
		return

	var setting_paths: PackedStringArray = dir.get_files()
	setting_paths.sort()
	_extra_settings.clear()
	_extra_setting_controls.clear()

	for path in setting_paths:
		var clean_path = path.trim_suffix(".remap")
		if not (clean_path.ends_with(".tres") or clean_path.ends_with(".res")):
			continue
		var res = load("res://Resources/ExtraSettings/" + clean_path)
		if res is ExtraSetting:
			_extra_settings.append(res)

	var check_btn_scn: PackedScene = load("res://Scenes/PauseMenu/check_box.tscn")
	var slider_btn_scn: PackedScene = load("res://Scenes/PauseMenu/slider.tscn")
	var option_btn_scn: PackedScene = load("res://Scenes/PauseMenu/option_box.tscn")

	for setting in _extra_settings:
		if setting.setting_name.is_empty():
			push_warning("ExtraSetting '%s' has an empty setting_name; skipping." % setting.resource_path)
			continue
		var label_text := setting.get_label_text()
		match setting.ui_type:
			ExtraSetting.UI_TYPE.CHECK_BOX:
				var inst: CheckButton = check_btn_scn.instantiate()
				inst.name = setting.setting_name
				inst.text = label_text
				inst.editor_description = setting.tooltip
				inst.add_to_group("SettingsOption")
				inst.toggled.connect(_on_extra_setting_changed.bind(setting.setting_name))
				gameplay_vbox.add_child(inst)
				_extra_setting_controls[setting.setting_name] = inst
			ExtraSetting.UI_TYPE.SLIDER:
				var inst = slider_btn_scn.instantiate()
				inst.name = setting.setting_name
				inst.get_node("Label").text = label_text
				var slider_inst: HSlider = inst.get_node("HSlider")
				slider_inst.min_value = setting.min_value
				slider_inst.max_value = setting.max_value
				slider_inst.step = setting.step
				slider_inst.editor_description = setting.tooltip
				slider_inst.add_to_group("SettingsOption")
				slider_inst.value_changed.connect(_on_extra_setting_changed.bind(setting.setting_name))
				gameplay_vbox.add_child(inst)
				_extra_setting_controls[setting.setting_name] = slider_inst
			ExtraSetting.UI_TYPE.OPTION_BOX:
				var inst = option_btn_scn.instantiate()
				inst.name = setting.setting_name
				inst.get_node("Label").text = label_text
				var option_btn_inst: OptionButton = inst.get_node("OptionButton")
				option_btn_inst.clear()
				for option in setting.option_button_options:
					option_btn_inst.add_item(option)
				option_btn_inst.editor_description = setting.tooltip
				option_btn_inst.add_to_group("SettingsOption")
				option_btn_inst.item_selected.connect(_on_extra_setting_changed.bind(setting.setting_name))
				gameplay_vbox.add_child(inst)
				_extra_setting_controls[setting.setting_name] = option_btn_inst

func _on_extra_setting_changed(value: Variant, s_name: String) -> void:
	if s_name in GameplaySettings:
		GameplaySettings.set(s_name, value)
	else:
		push_warning("ExtraSetting '%s' does not exist on GameplaySettings." % s_name)

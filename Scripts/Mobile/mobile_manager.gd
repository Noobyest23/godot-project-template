@icon("res://addons/at-icons/node/mobile_phone.svg")
extends Node

## Handles Android system Back button navigation stack, application lifecycle
## callbacks (pause/resume, audio/network suspension on minimize), and exit confirmations.

signal app_paused()
signal app_resumed()
signal back_button_pressed()
signal exit_dialog_shown()
signal exit_dialog_dismissed()

@export var suspend_audio_on_pause: bool = true
@export var suspend_network_on_pause: bool = true
@export var auto_pause_gameplay_on_minimize: bool = true

var _back_handlers: Array[Dictionary] = [] # Array of {"priority": int, "callable": Callable, "id": int}
var _next_handler_id: int = 1
var _is_paused_by_os: bool = false
var _previous_master_mute: bool = false
var _exit_dialog: ConfirmationDialog = null

func _enter_tree() -> void:
	# Enable processing of window/OS notifications
	set_process_unhandled_input(true)

func _ready() -> void:
	_create_exit_dialog()
	_register_default_back_handlers()

func _notification(what: int) -> void:
	match what:
		NOTIFICATION_WM_GO_BACK_REQUEST:
			print("[MobileManager] Android Back button / gesture requested.")
			handle_back_press()
		
		NOTIFICATION_APPLICATION_PAUSED:
			print("[MobileManager] App minimized / paused by OS.")
			_on_os_pause()
			
		NOTIFICATION_APPLICATION_RESUMED:
			print("[MobileManager] App restored / resumed by OS.")
			_on_os_resume()
			
		NOTIFICATION_APPLICATION_FOCUS_OUT:
			if not _is_paused_by_os and OS.has_feature("mobile"):
				_on_os_pause()
				
		NOTIFICATION_APPLICATION_FOCUS_IN:
			if _is_paused_by_os and OS.has_feature("mobile"):
				_on_os_resume()

func _unhandled_input(event: InputEvent) -> void:
	# On Android, physical back button can also arrive as KEY_BACK
	if event is InputEventKey and event.is_pressed() and not event.is_echo():
		if event.keycode == KEY_BACK:
			handle_back_press()
			get_viewport().set_input_as_handled()

## Registers a custom back-button handler with a priority (higher numbers executed first)
func register_back_handler(priority: int, handler: Callable) -> int:
	var id = _next_handler_id
	_next_handler_id += 1
	_back_handlers.append({
		"id": id,
		"priority": priority,
		"callable": handler
	})
	_back_handlers.sort_custom(func(a, b): return a["priority"] > b["priority"])
	return id

## Unregisters a back-button handler by its returned ID
func unregister_back_handler(id: int) -> void:
	for i in range(_back_handlers.size() - 1, -1, -1):
		if _back_handlers[i]["id"] == id:
			_back_handlers.remove_at(i)
			break

## Executes the highest priority active back button handler
func handle_back_press() -> void:
	back_button_pressed.emit()

	# 1. Check registered custom handlers
	for i in range(_back_handlers.size() - 1, -1, -1):
		var entry = _back_handlers[i]
		var handler: Callable = entry["callable"]
		if handler.is_valid():
			var handled = handler.call()
			# If the handler returns true, it consumed the back event
			if handled == true:
				return
		else:
			_back_handlers.remove_at(i)

	# 2. Check if Exit Confirmation Dialog is currently open
	if _exit_dialog and _exit_dialog.visible:
		_exit_dialog.hide()
		exit_dialog_dismissed.emit()
		return

	# 3. Check Debug UI overlay
	if TreeRefs and TreeRefs.get("debug_ui") and TreeRefs.debug_ui.visible:
		TreeRefs.debug_ui.visible = false
		return

	# 4. Check Pause Menu
	if TreeRefs and TreeRefs.pause_menu:
		var pm: PauseMenu = TreeRefs.pause_menu
		var pm_layer: Node = pm.get_parent()
		if pm_layer and "active_layer" in pm_layer and pm_layer.active_layer:
			# If inside PauseMenu, close it / resume game
			pm._on_close_button_pressed()
			return
		elif not pm.ignore_keybind:
			# In-game, open pause menu
			pm._open()
			return

	# 5. Root Main Menu: prompt Exit Confirmation Dialog
	show_exit_confirmation()

func show_exit_confirmation() -> void:
	if _exit_dialog:
		_exit_dialog.popup_centered()
		exit_dialog_shown.emit()

func _create_exit_dialog() -> void:
	_exit_dialog = ConfirmationDialog.new()
	_exit_dialog.name = "MobileExitConfirmation"
	_exit_dialog.title = "Exit Game"
	_exit_dialog.dialog_text = "Are you sure you want to quit the application?"
	_exit_dialog.ok_button_text = "Exit"
	_exit_dialog.cancel_button_text = "Cancel"
	
	_exit_dialog.confirmed.connect(func():
		print("[MobileManager] Exit confirmed by user. Quitting...")
		get_tree().quit()
	)
	_exit_dialog.canceled.connect(func():
		exit_dialog_dismissed.emit()
	)
	
	add_child(_exit_dialog)

func _register_default_back_handlers() -> void:
	# Default handlers can be attached dynamically by menus and HUD
	pass

# --- OS Lifecycle Callbacks ---

func _on_os_pause() -> void:
	if _is_paused_by_os:
		return
	_is_paused_by_os = true

	# Suspend Audio
	if suspend_audio_on_pause:
		var master_idx = AudioServer.get_bus_index("Master")
		if master_idx >= 0:
			_previous_master_mute = AudioServer.is_bus_mute(master_idx)
			AudioServer.set_bus_mute(master_idx, true)

	# Suspend Network Heartbeats / Scanning
	if suspend_network_on_pause and NetworkHandler:
		if NetworkHandler.is_scanning:
			NetworkHandler.stop_lan_scan()

	# In singleplayer, pause game so player doesn't die while minimized
	if auto_pause_gameplay_on_minimize and TreeRefs and TreeRefs.pause_menu:
		if not multiplayer.has_multiplayer_peer():
			TreeRefs.pause_menu._open()

	app_paused.emit()

func _on_os_resume() -> void:
	if not _is_paused_by_os:
		return
	_is_paused_by_os = false

	# Restore Audio
	if suspend_audio_on_pause:
		var master_idx = AudioServer.get_bus_index("Master")
		if master_idx >= 0:
			AudioServer.set_bus_mute(master_idx, _previous_master_mute)

	app_resumed.emit()

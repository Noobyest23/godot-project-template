@icon("res://addons/at-icons/node/archive.svg")
class_name PlayUpdateManager
extends Node

## Manages Google Play In-App Updates, supporting both Flexible
## (background) and Immediate (blocking mandatory) update flows.

enum UpdateAvailability {
	UNKNOWN = 0,
	UPDATE_NOT_AVAILABLE = 1,
	UPDATE_AVAILABLE = 2,
	DEVELOPER_TRIGGERED_UPDATE_IN_PROGRESS = 3
}

enum AppUpdateType {
	FLEXIBLE = 0,
	IMMEDIATE = 1
}

signal update_available(info: Dictionary)
signal update_not_available()
signal update_download_progress(bytes_downloaded: int, total_bytes: int)
signal update_downloaded()
signal update_failed(error_code: int, error_message: String)

@export var auto_check_on_start: bool = false
@export var mandatory_update_priority_threshold: int = 4 ## Priority 0-5. 4+ will automatically trigger immediate update
@export var mock_in_editor: bool = true

var _update_plugin: Object = null
var _latest_update_info: Dictionary = {}
var _is_update_downloaded: bool = false

func _ready() -> void:
	_initialize_plugin()
	if auto_check_on_start:
		check_for_update()

func _initialize_plugin() -> void:
	if Engine.has_singleton("GodotGooglePlayUpdate"):
		_update_plugin = Engine.get_singleton("GodotGooglePlayUpdate")
		_connect_signals()

func _connect_signals() -> void:
	if not _update_plugin:
		return
	
	if _update_plugin.has_signal("update_available"):
		_update_plugin.update_available.connect(func(info: Dictionary):
			_latest_update_info = info
			update_available.emit(info)
			
			var priority = info.get("update_priority", 0)
			if priority >= mandatory_update_priority_threshold:
				print("[PlayUpdate] High priority mandatory update detected (%d). Starting immediate update." % priority)
				start_immediate_update()
		)
	if _update_plugin.has_signal("update_not_available"):
		_update_plugin.update_not_available.connect(func():
			update_not_available.emit()
		)
	if _update_plugin.has_signal("update_download_progress"):
		_update_plugin.update_download_progress.connect(func(bytes_dl: int, total: int):
			update_download_progress.emit(bytes_dl, total)
		)
	if _update_plugin.has_signal("update_downloaded"):
		_update_plugin.update_downloaded.connect(func():
			_is_update_downloaded = true
			update_downloaded.emit()
			if TreeRefs.toaster:
				TreeRefs.toaster.toast(null, "Update downloaded! Restart to apply.")
		)
	if _update_plugin.has_signal("update_error"):
		_update_plugin.update_error.connect(func(code: int, msg: String):
			printerr("[PlayUpdate] Update error (%d): %s" % [code, msg])
			update_failed.emit(code, msg)
		)

## Queries Google Play to check if an update is available for this app
func check_for_update() -> void:
	print("[PlayUpdate] Checking for updates...")
	if _update_plugin and _update_plugin.has_method("checkForUpdate"):
		_update_plugin.checkForUpdate()
	else:
		if mock_in_editor:
			print("[PlayUpdate Mock] Simulating update check.")
			_mock_check_update()
		else:
			update_not_available.emit()

## Starts the flexible (background) update flow
func start_flexible_update() -> void:
	if _update_plugin and _update_plugin.has_method("startFlexibleUpdate"):
		_update_plugin.startFlexibleUpdate()
	elif mock_in_editor:
		_mock_simulate_download()

## Starts the immediate (blocking full-screen) update flow for mandatory releases
func start_immediate_update() -> void:
	if _update_plugin and _update_plugin.has_method("startImmediateUpdate"):
		_update_plugin.startImmediateUpdate()
	elif mock_in_editor:
		print("[PlayUpdate Mock] Simulating immediate mandatory update flow.")
		if TreeRefs.toaster:
			TreeRefs.toaster.toast(null, "Mandatory update prompted (Simulated)")

## Completes the update and restarts the app once downloaded
func complete_flexible_update() -> void:
	if _update_plugin and _update_plugin.has_method("completeUpdate"):
		_update_plugin.completeUpdate()
	elif mock_in_editor:
		print("[PlayUpdate Mock] Restarting app to complete update (Mock).")
		get_tree().reload_current_scene()

func is_update_downloaded() -> bool:
	return _is_update_downloaded

# --- Mock Implementation for Testing ---
func _mock_check_update() -> void:
	_latest_update_info = {
		"availability": UpdateAvailability.UPDATE_AVAILABLE,
		"available_version_code": 999,
		"update_priority": 3,
		"client_version_staleness_days": 2,
		"bytes_downloaded": 0,
		"total_bytes_to_download": 45000000
	}
	update_available.emit(_latest_update_info)

func _mock_simulate_download() -> void:
	print("[PlayUpdate Mock] Downloading update...")
	var total = 50000000
	for step in range(1, 6):
		var dl = (total / 5) * step
		update_download_progress.emit(dl, total)
		await get_tree().create_timer(0.2).timeout
	
	_is_update_downloaded = true
	update_downloaded.emit()
	if TreeRefs.toaster:
		TreeRefs.toaster.toast(null, "Update downloaded! Ready to install.")

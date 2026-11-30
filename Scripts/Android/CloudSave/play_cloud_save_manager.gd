@icon("res://addons/at-icons/node/archive.svg")
class_name PlayCloudSaveManager
extends Node

## Manages Google Play Saved Games (Snapshots) synchronization with SaveManager,
## slot packaging, conflict resolution, and cloud save UI.

enum ConflictResolutionPolicy {
	NEWER_WINS = 0,
	SERVER_WINS = 1,
	LOCAL_WINS = 2,
	HIGHER_PROGRESS_WINS = 3,
	MANUAL = 4
}

signal cloud_save_started(slot: Variant)
signal cloud_save_completed(slot: Variant, snapshot_name: String)
signal cloud_save_failed(slot: Variant, error: String)
signal cloud_load_started(slot: Variant)
signal cloud_load_completed(slot: Variant, level_name: String)
signal cloud_load_failed(slot: Variant, error: String)
signal cloud_conflict_detected(conflict: PlayGamesSnapshotConflict)
signal cloud_snapshots_listed(snapshots: Array[PlayGamesSnapshotMetadata])

@export var auto_sync_on_save: bool = true
@export var conflict_policy: ConflictResolutionPolicy = ConflictResolutionPolicy.NEWER_WINS
@export var mock_in_editor: bool = true

var _snapshots_client: PlayGamesSnapshotsClient = null
var _pending_save_slot: Variant = null
var _pending_load_slot: Variant = null

const MOCK_CLOUD_DIR: String = "user://mock_cloud_saves/"

func _ready() -> void:
	_setup_client()

func _setup_client() -> void:
	_snapshots_client = PlayGamesSnapshotsClient.new()
	add_child(_snapshots_client)
	_snapshots_client.game_saved.connect(_on_game_saved)
	_snapshots_client.game_loaded.connect(_on_game_loaded)
	_snapshots_client.conflict_emitted.connect(_on_conflict_emitted)
	_snapshots_client.snapshots_loaded.connect(_on_snapshots_loaded)

func _get_snapshot_name(slot: Variant) -> String:
	return "slot_" + str(slot).replace(" ", "_")

## Bundles local SaveManager slot data and uploads to Google Play Saved Games
func sync_slot_to_cloud(slot: Variant = null, description: String = "") -> void:
	var target_slot = SaveManager.save_slot if slot == null else slot
	_pending_save_slot = target_slot
	var snapshot_name = _get_snapshot_name(target_slot)
	
	cloud_save_started.emit(target_slot)
	print("[PlayCloudSave] Packaging slot %s for cloud sync..." % str(target_slot))

	var payload_bytes := _package_slot(target_slot)
	if payload_bytes.is_empty():
		var err = "Slot directory is empty or cannot be read for slot: %s" % str(target_slot)
		printerr("[PlayCloudSave] ", err)
		cloud_save_failed.emit(target_slot, err)
		return

	var meta = SaveManager.get_save_metadata(target_slot)
	var level_name: String = meta.get("level", "Unknown")
	var desc = description
	if desc == "":
		desc = "Slot %s - Level: %s (%s)" % [str(target_slot), level_name, meta.get("date", "")]

	var played_time_ms = int(Time.get_ticks_msec())

	if GodotPlayGameServices.android_plugin:
		print("[PlayCloudSave] Uploading snapshot '%s' to Google Play Cloud..." % snapshot_name)
		_snapshots_client.save_game(snapshot_name, desc, payload_bytes, played_time_ms, 0)
	else:
		if mock_in_editor:
			_mock_save_snapshot(snapshot_name, desc, payload_bytes)
		else:
			cloud_save_failed.emit(target_slot, "Google Play Games Services plugin not available.")

## Downloads and unpacks a Google Play Saved Game snapshot into the local SaveManager slot
func load_slot_from_cloud(slot: Variant = null) -> void:
	var target_slot = SaveManager.save_slot if slot == null else slot
	_pending_load_slot = target_slot
	var snapshot_name = _get_snapshot_name(target_slot)

	cloud_load_started.emit(target_slot)
	print("[PlayCloudSave] Requesting cloud snapshot: ", snapshot_name)

	if GodotPlayGameServices.android_plugin:
		_snapshots_client.load_game(snapshot_name, false)
	else:
		if mock_in_editor:
			_mock_load_snapshot(snapshot_name)
		else:
			cloud_load_failed.emit(target_slot, "Google Play Games Services plugin not available.")

## Opens native Google Play Saved Games UI picker
func show_saved_games_ui(title: String = "Saved Games", allow_add: bool = false, allow_delete: bool = true) -> void:
	if GodotPlayGameServices.android_plugin:
		_snapshots_client.show_saved_games(title, allow_add, allow_delete, PlayGamesSnapshot.DISPLAY_LIMIT_NONE)
	else:
		if mock_in_editor:
			print("[PlayCloudSave Mock] Opening simulated saved games picker...")
			if TreeRefs.toaster:
				TreeRefs.toaster.toast(null, "Cloud Save UI Picker (Simulated)")
			# Simulate loading slot 0
			load_slot_from_cloud(SaveManager.save_slot)

## Lists all cloud snapshots for the current player
func fetch_all_snapshots(force_reload: bool = true) -> void:
	if GodotPlayGameServices.android_plugin:
		_snapshots_client.load_snapshots(force_reload)
	elif mock_in_editor:
		_mock_list_snapshots()

func _on_game_saved(is_saved: bool, save_data_name: String, _save_data_description: String) -> void:
	var slot = _pending_save_slot
	if is_saved:
		print("[PlayCloudSave] Cloud save successful for: ", save_data_name)
		cloud_save_completed.emit(slot, save_data_name)
		if TreeRefs.toaster:
			TreeRefs.toaster.toast(null, "Cloud Save Synchronized")
	else:
		printerr("[PlayCloudSave] Cloud save failed for: ", save_data_name)
		cloud_save_failed.emit(slot, "GPGS save operation failed")

func _on_game_loaded(snapshot: PlayGamesSnapshot) -> void:
	var slot = _pending_load_slot if _pending_load_slot != null else SaveManager.save_slot
	if not snapshot:
		printerr("[PlayCloudSave] Loaded snapshot is null for slot: ", slot)
		cloud_load_failed.emit(slot, "Snapshot not found on cloud")
		return

	print("[PlayCloudSave] Cloud snapshot received. Unpacking into slot %s..." % str(slot))
	var level_name = _unpack_slot(slot, snapshot.content)
	if level_name != "":
		print("[PlayCloudSave] Cloud load successfully restored level '%s' into slot %s" % [level_name, str(slot)])
		cloud_load_completed.emit(slot, level_name)
		if TreeRefs.toaster:
			TreeRefs.toaster.toast(null, "Cloud Save Restored (%s)" % level_name)
	else:
		cloud_load_failed.emit(slot, "Failed to unpack cloud save payload")

func _on_conflict_emitted(conflict: PlayGamesSnapshotConflict) -> void:
	print("[PlayCloudSave] Conflict detected between local and server snapshots!")
	cloud_conflict_detected.emit(conflict)

	match conflict_policy:
		ConflictResolutionPolicy.NEWER_WINS:
			var server_time = conflict.server_snapshot.metadata.last_modified_timestamp if conflict.server_snapshot and conflict.server_snapshot.metadata else 0
			var client_time = conflict.client_snapshot.metadata.last_modified_timestamp if conflict.client_snapshot and conflict.client_snapshot.metadata else 0
			if server_time >= client_time:
				print("[PlayCloudSave] Conflict resolution (NEWER_WINS): Server snapshot is newer. Using server version.")
				_on_game_loaded(conflict.server_snapshot)
			else:
				print("[PlayCloudSave] Conflict resolution (NEWER_WINS): Client snapshot is newer. Keeping local version.")
				_on_game_loaded(conflict.client_snapshot)
		
		ConflictResolutionPolicy.SERVER_WINS:
			print("[PlayCloudSave] Conflict resolution (SERVER_WINS): Choosing server version.")
			_on_game_loaded(conflict.server_snapshot)
			
		ConflictResolutionPolicy.LOCAL_WINS:
			print("[PlayCloudSave] Conflict resolution (LOCAL_WINS): Choosing local version.")
			_on_game_loaded(conflict.client_snapshot)
			
		ConflictResolutionPolicy.HIGHER_PROGRESS_WINS:
			var server_prog = conflict.server_snapshot.metadata.progress_value if conflict.server_snapshot and conflict.server_snapshot.metadata else 0
			var client_prog = conflict.client_snapshot.metadata.progress_value if conflict.client_snapshot and conflict.client_snapshot.metadata else 0
			if server_prog >= client_prog:
				_on_game_loaded(conflict.server_snapshot)
			else:
				_on_game_loaded(conflict.client_snapshot)
				
		ConflictResolutionPolicy.MANUAL:
			print("[PlayCloudSave] Manual conflict resolution requested. Waiting for game UI to resolve.")

func _on_snapshots_loaded(snapshots: Array[PlayGamesSnapshotMetadata]) -> void:
	print("[PlayCloudSave] %d snapshots found in cloud." % snapshots.size())
	cloud_snapshots_listed.emit(snapshots)

# --- Packaging and Unpacking Save Slots ---
func _package_slot(slot: Variant) -> PackedByteArray:
	var slot_dir = "user://save_slot_" + str(slot) + "/"
	if not DirAccess.dir_exists_absolute(slot_dir):
		return PackedByteArray()

	var files_dict: Dictionary = {}
	var dir = DirAccess.open(slot_dir)
	if not dir:
		return PackedByteArray()

	dir.list_dir_begin()
	var file_name = dir.get_next()
	while file_name != "":
		if not dir.current_is_dir() and not file_name.ends_with(".bak"):
			var file_path = slot_dir + file_name
			var f = FileAccess.open(file_path, FileAccess.READ)
			if f:
				var bytes = f.get_buffer(f.get_length())
				files_dict[file_name] = Marshalls.raw_to_base64(bytes)
				f.close()
		file_name = dir.get_next()

	if files_dict.is_empty():
		return PackedByteArray()

	var meta = SaveManager.get_save_metadata(slot)
	var package := {
		"slot": str(slot),
		"meta": meta,
		"files": files_dict,
		"exported_at": Time.get_unix_time_from_system()
	}

	var json_str = JSON.stringify(package)
	return json_str.to_utf8_buffer()

func _unpack_slot(slot: Variant, payload: PackedByteArray) -> String:
	if payload.is_empty():
		return ""

	var json_str = payload.get_string_from_utf8()
	var parsed = JSON.parse_string(json_str)
	if not (parsed is Dictionary) or not parsed.has("files"):
		return ""

	var slot_dir = "user://save_slot_" + str(slot) + "/"
	var dir = DirAccess.open("user://")
	if dir:
		dir.make_dir_recursive(slot_dir)

	var files_dict: Dictionary = parsed["files"]
	for file_name: String in files_dict.keys():
		var b64: String = files_dict[file_name]
		var bytes := Marshalls.base64_to_raw(b64)
		var target_path = slot_dir + file_name
		
		# Backup existing file before overwrite
		if FileAccess.file_exists(target_path):
			DirAccess.copy_absolute(target_path, target_path + ".bak")
		
		var f = FileAccess.open(target_path, FileAccess.WRITE)
		if f:
			f.store_buffer(bytes)
			f.close()

	var meta: Dictionary = parsed.get("meta", {})
	return meta.get("level", "RestoredLevel")

# --- Mock Cloud Save Operations for Editor / Testing ---
func _mock_save_snapshot(snapshot_name: String, desc: String, payload: PackedByteArray) -> void:
	print("[PlayCloudSave Mock] Saving snapshot '%s' to mock cloud storage..." % snapshot_name)
	var dir = DirAccess.open("user://")
	if dir:
		dir.make_dir_recursive(MOCK_CLOUD_DIR)

	var file_path = MOCK_CLOUD_DIR + snapshot_name + ".dat"
	var f = FileAccess.open(file_path, FileAccess.WRITE)
	if f:
		f.store_buffer(payload)
		f.close()
		_on_game_saved(true, snapshot_name, desc)
	else:
		_on_game_saved(false, snapshot_name, desc)

func _mock_load_snapshot(snapshot_name: String) -> void:
	print("[PlayCloudSave Mock] Loading snapshot '%s' from mock cloud storage..." % snapshot_name)
	var file_path = MOCK_CLOUD_DIR + snapshot_name + ".dat"
	if not FileAccess.file_exists(file_path):
		_on_game_loaded(null)
		return

	var f = FileAccess.open(file_path, FileAccess.READ)
	if f:
		var bytes = f.get_buffer(f.get_length())
		f.close()
		var mock_dict := {
			"content": bytes,
			"metadata": {
				"title": snapshot_name,
				"description": "Mock cloud snapshot",
				"lastModifiedTimestamp": int(Time.get_unix_time_from_system())
			}
		}
		var snapshot := PlayGamesSnapshot.new(mock_dict)
		_on_game_loaded(snapshot)
	else:
		_on_game_loaded(null)

func _mock_list_snapshots() -> void:
	var list: Array[PlayGamesSnapshotMetadata] = []
	if DirAccess.dir_exists_absolute(MOCK_CLOUD_DIR):
		var dir = DirAccess.open(MOCK_CLOUD_DIR)
		if dir:
			dir.list_dir_begin()
			var fn = dir.get_next()
			while fn != "":
				if fn.ends_with(".dat"):
					var snap_id = fn.trim_suffix(".dat")
					var meta_dict := {
						"snapshotId": snap_id,
						"title": snap_id,
						"description": "Mock Cloud Save",
						"lastModifiedTimestamp": int(Time.get_unix_time_from_system())
					}
					list.append(PlayGamesSnapshotMetadata.new(meta_dict))
				fn = dir.get_next()
	_on_snapshots_loaded(list)

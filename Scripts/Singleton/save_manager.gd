extends Node

const CURRENT_SAVE_VERSION: int = 1

@export var save_slot: Variant = 0
@export var auto_sync_cloud: bool = true

signal save_completed(slot: Variant, level_name: String)
signal save_corrupted(slot: Variant, level_name: String)
signal save_restored_from_backup(slot: Variant, level_name: String)
signal cloud_save_completed(slot: Variant, snapshot_name: String)
signal cloud_load_completed(slot: Variant, level_name: String)
signal cloud_save_failed(slot: Variant, error: String)

func _ready() -> void:
	call_deferred("_connect_play_services")

func _connect_play_services() -> void:
	var play_services = get_node_or_null("/root/PlayServices")
	if play_services and "cloud_saves" in play_services and play_services.cloud_saves:
		var cs = play_services.cloud_saves
		if cs.has_signal("cloud_save_completed"):
			cs.cloud_save_completed.connect(func(slot, s_name):
				cloud_save_completed.emit(slot, s_name)
			)
		if cs.has_signal("cloud_load_completed"):
			cs.cloud_load_completed.connect(func(slot, lvl_name):
				cloud_load_completed.emit(slot, lvl_name)
			)
		if cs.has_signal("cloud_save_failed"):
			cs.cloud_save_failed.connect(func(slot, err):
				cloud_save_failed.emit(slot, err)
			)

func _get_slot_dir() -> String:
	return "user://save_slot_" + str(save_slot) + "/"

func get_save_metadata(slot: Variant = null) -> Dictionary:
	var target_slot = save_slot if slot == null else slot
	var meta_path = "user://save_slot_" + str(target_slot) + "/save_meta.json"
	if not FileAccess.file_exists(meta_path):
		return {}
	
	var file = FileAccess.open(meta_path, FileAccess.READ)
	if not file:
		return {}
	
	var parsed = JSON.parse_string(file.get_as_text())
	if typeof(parsed) == TYPE_DICTIONARY:
		return parsed
	return {}

func Save(level: Node, server_only = true) -> void:
	if multiplayer.has_multiplayer_peer() and not multiplayer.is_server() and server_only:
		printerr("Only the server may save the game state")
		return
		
	var slot_dir = _get_slot_dir()
	var dir = DirAccess.open("user://")
	if dir:
		dir.make_dir_recursive(slot_dir)
		
	var save_path = slot_dir + level.name + ".res"
	var backup_path = save_path + ".bak"
	var meta_path = slot_dir + "save_meta.json"
	var meta_backup_path = meta_path + ".bak"

	# 1. Backup previous save files before overwriting
	if FileAccess.file_exists(save_path):
		DirAccess.copy_absolute(save_path, backup_path)
	if FileAccess.file_exists(meta_path):
		DirAccess.copy_absolute(meta_path, meta_backup_path)

	# 2. Serialize savable nodes
	var game_save = LevelSave.new()
	var savables := level.find_children("*", "Savable", true, false)
	
	for savable in savables:
		var data: SaveData = savable._save()
		game_save.saves.push_back(data)
	
	var save_err = ResourceSaver.save(game_save, save_path)
	if save_err != OK:
		printerr("Failed to save resource to ", save_path, " (code: ", save_err, ")")
		return

	# 3. Calculate SHA-256 checksum for integrity verification
	var checksum = FileAccess.get_sha256(save_path)
	
	# 4. Save preview screenshot
	var screenshot = get_viewport().get_texture()
	if screenshot:
		screenshot.get_image().save_png(slot_dir + "icon.png")
		
	# 5. Write metadata with version and checksum
	var meta = {
		"save_version": CURRENT_SAVE_VERSION,
		"engine_version": Engine.get_version_info().string,
		"date": Time.get_date_string_from_system(true),
		"time": Time.get_time_string_from_system(),
		"level": level.name,
		"checksum": checksum
	}
	
	var file = FileAccess.open(meta_path, FileAccess.WRITE)
	if file:
		file.store_string(JSON.stringify(meta, "\t"))
		file.close()

	save_completed.emit(save_slot, level.name)

	# 6. Synchronize with Google Play Saved Games if cloud save is enabled
	if auto_sync_cloud:
		var play_services = get_node_or_null("/root/PlayServices")
		if play_services and play_services.has_method("sync_save_to_cloud"):
			play_services.sync_save_to_cloud(save_slot, "Save - " + level.name)

func Load(level: Node, server_only = true) -> void:
	if multiplayer.has_multiplayer_peer() and not multiplayer.is_server() and server_only:
		printerr("Only the server may load the game state")
		return
		
	var slot_dir = _get_slot_dir()
	var save_path = slot_dir + level.name + ".res"
	var backup_path = save_path + ".bak"
	var meta_path = slot_dir + "save_meta.json"
	var meta_backup_path = meta_path + ".bak"
	
	var meta = get_save_metadata()
	var checksum_verified = false

	# Check save file integrity
	if FileAccess.file_exists(save_path):
		if meta.has("checksum") and meta["checksum"] != "":
			var current_checksum = FileAccess.get_sha256(save_path)
			if current_checksum == meta["checksum"]:
				checksum_verified = true
			else:
				printerr("Checksum mismatch for save file: ", save_path, "! Expected: ", meta["checksum"], ", got: ", current_checksum)
				save_corrupted.emit(save_slot, level.name)
		else:
			# Legacy save without checksum
			checksum_verified = true
	
	# If main save corrupted or missing, try restoring from backup
	if not checksum_verified or not FileAccess.file_exists(save_path):
		if FileAccess.file_exists(backup_path):
			print("Attempting restore from backup: ", backup_path)
			DirAccess.copy_absolute(backup_path, save_path)
			if FileAccess.file_exists(meta_backup_path):
				DirAccess.copy_absolute(meta_backup_path, meta_path)
			meta = get_save_metadata()
			save_restored_from_backup.emit(save_slot, level.name)
		else:
			printerr("No valid save or backup found for level: ", level.name)
			return

	# Version compatibility check
	if meta.has("save_version"):
		var version: int = int(meta["save_version"])
		if version > CURRENT_SAVE_VERSION:
			push_warning("Save file was created with a newer save format version (%d > %d). Backward compatibility cannot be guaranteed." % [version, CURRENT_SAVE_VERSION])
	
	var game_save: LevelSave = ResourceLoader.load(save_path)
	if not game_save:
		printerr("Failed to load LevelSave from path: ", save_path)
		return
	
	for data in game_save.saves:
		var savable: Node = get_node_or_null(data.path)
		if savable and savable.has_method("_load"):
			savable._load(data)
		elif data.scene_file != "":
			var scene = load(data.scene_file)
			if scene:
				var inst = scene.instantiate()
				var path_str = String(data.path)
				var parent_path = path_str.path_get_dirname().path_get_dirname()
				var parent = get_node_or_null(parent_path)
				
				if parent:
					parent.add_child(inst)
					var child_savable = inst.get_node_or_null("Savable")
					if child_savable and child_savable.has_method("_load"):
						child_savable._load(data)
					else:
						push_error("Spawned instance missing 'Savable' node or method.")
				else:
					push_error("Could not find parent path '" + parent_path + "' while trying to load a new saved instance.")
			else:
				push_error("Failed to load scene file: " + data.scene_file)
		else:
			push_error("Failed to load path: " + String(data.path))

# --- Google Play Cloud Save Helpers ---
func sync_to_cloud(slot: Variant = null, description: String = "") -> void:
	var play_services = get_node_or_null("/root/PlayServices")
	if play_services and play_services.has_method("sync_save_to_cloud"):
		play_services.sync_save_to_cloud(slot, description)

func load_from_cloud(slot: Variant = null) -> void:
	var play_services = get_node_or_null("/root/PlayServices")
	if play_services and play_services.has_method("load_save_from_cloud"):
		play_services.load_save_from_cloud(slot)

func open_cloud_save_ui() -> void:
	var play_services = get_node_or_null("/root/PlayServices")
	if play_services and play_services.has_method("show_saved_games"):
		play_services.show_saved_games()

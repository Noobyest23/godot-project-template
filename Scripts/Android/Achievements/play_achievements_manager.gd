@icon("res://addons/at-icons/node/medal.svg")
class_name PlayAchievementsManager
extends Node

## Manages Google Play Games Services achievements, unlocks, increments,
## native UI presentation, and offline queued synchronization.

signal achievement_unlocked(is_unlocked: bool, achievement_id: String)
signal achievement_revealed(is_revealed: bool, achievement_id: String)
signal achievements_loaded(achievements: Array[PlayGamesAchievement])
signal offline_queue_flushed(synced_count: int)

@export var mock_in_editor: bool = true

var _client: PlayGamesAchievementsClient = null
var _offline_queue: Dictionary = {} # achievement_id -> {"action": "unlock"|"increment", "amount": int}

const QUEUE_FILE: String = "user://pending_achievements.json"

func _ready() -> void:
	_load_queue()
	_setup_client()

func _setup_client() -> void:
	_client = PlayGamesAchievementsClient.new()
	add_child(_client)
	_client.achievement_unlocked.connect(_on_achievement_unlocked)
	_client.achievement_revealed.connect(_on_achievement_revealed)
	_client.achievements_loaded.connect(_on_achievements_loaded)

## Unlocks a Google Play achievement
func unlock(achievement_id: String) -> void:
	if achievement_id == "":
		return

	print("[PlayAchievements] Unlocking achievement: ", achievement_id)
	if GodotPlayGameServices.android_plugin:
		_client.unlock_achievement(achievement_id)
	else:
		if mock_in_editor:
			_mock_unlock(achievement_id)
		else:
			_queue_action(achievement_id, "unlock", 0)

## Increments an incremental Google Play achievement
func increment(achievement_id: String, amount: int = 1) -> void:
	if achievement_id == "" or amount <= 0:
		return

	print("[PlayAchievements] Incrementing achievement %s by %d" % [achievement_id, amount])
	if GodotPlayGameServices.android_plugin:
		_client.increment_achievement(achievement_id, amount)
	else:
		if mock_in_editor:
			_mock_increment(achievement_id, amount)
		else:
			_queue_action(achievement_id, "increment", amount)

## Reveals a secret achievement
func reveal(achievement_id: String) -> void:
	if achievement_id == "":
		return
	if GodotPlayGameServices.android_plugin:
		_client.reveal_achievement(achievement_id)

## Opens the native Google Play Games achievements UI overlay
func show_achievements_ui() -> void:
	print("[PlayAchievements] Displaying native achievements overlay...")
	if GodotPlayGameServices.android_plugin:
		_client.show_achievements()
	elif mock_in_editor:
		print("[PlayAchievements Mock] Simulated native achievements overlay opened.")
		if TreeRefs.toaster:
			TreeRefs.toaster.toast(null, "GPGS Achievements UI (Simulated)")

## Requests the full list of achievements from Google Play
func fetch_achievements(force_reload: bool = false) -> void:
	if GodotPlayGameServices.android_plugin:
		_client.load_achievements(force_reload)
	elif mock_in_editor:
		_mock_fetch_achievements()

## Flushes any queued offline achievement unlocks/increments
func flush_offline_queue() -> void:
	if _offline_queue.is_empty():
		return
	
	if not GodotPlayGameServices.android_plugin:
		return
	
	print("[PlayAchievements] Flushing %d offline achievement actions..." % _offline_queue.size())
	var flushed = 0
	for ach_id: String in _offline_queue.keys():
		var item: Dictionary = _offline_queue[ach_id]
		if item.get("action") == "unlock":
			_client.unlock_achievement(ach_id)
			flushed += 1
		elif item.get("action") == "increment":
			_client.increment_achievement(ach_id, item.get("amount", 1))
			flushed += 1
	
	_offline_queue.clear()
	_save_queue()
	offline_queue_flushed.emit(flushed)

func _on_achievement_unlocked(is_unlocked: bool, achievement_id: String) -> void:
	print("[PlayAchievements] Achievement %s unlock state: %s" % [achievement_id, str(is_unlocked)])
	achievement_unlocked.emit(is_unlocked, achievement_id)

func _on_achievement_revealed(is_revealed: bool, achievement_id: String) -> void:
	achievement_revealed.emit(is_revealed, achievement_id)

func _on_achievements_loaded(achievements: Array[PlayGamesAchievement]) -> void:
	achievements_loaded.emit(achievements)

# --- Offline Queue Management ---
func _queue_action(achievement_id: String, action: String, amount: int) -> void:
	if _offline_queue.has(achievement_id) and action == "increment":
		_offline_queue[achievement_id]["amount"] += amount
	else:
		_offline_queue[achievement_id] = {"action": action, "amount": amount}
	_save_queue()

func _save_queue() -> void:
	var file := FileAccess.open(QUEUE_FILE, FileAccess.WRITE)
	if file:
		file.store_string(JSON.stringify(_offline_queue, "\t"))
		file.close()

func _load_queue() -> void:
	if not FileAccess.file_exists(QUEUE_FILE):
		return
	var file := FileAccess.open(QUEUE_FILE, FileAccess.READ)
	if file:
		var parsed = JSON.parse_string(file.get_as_text())
		if parsed is Dictionary:
			_offline_queue = parsed
		file.close()

# --- Mock Handlers for Testing ---
func _mock_unlock(achievement_id: String) -> void:
	print("[PlayAchievements Mock] Achievement '%s' unlocked successfully." % achievement_id)
	achievement_unlocked.emit(true, achievement_id)

func _mock_increment(achievement_id: String, _amount: int) -> void:
	print("[PlayAchievements Mock] Achievement '%s' incremented." % achievement_id)
	achievement_unlocked.emit(false, achievement_id)

func _mock_fetch_achievements() -> void:
	var list: Array[PlayGamesAchievement] = []
	var mock_ach := PlayGamesAchievement.new({
		"achievementId": "CgkI-mock-id",
		"name": "First Step",
		"description": "Completed the tutorial",
		"state": "UNLOCKED",
		"type": "STANDARD"
	})
	list.append(mock_ach)
	achievements_loaded.emit(list)

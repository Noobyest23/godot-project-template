@icon("res://addons/at-icons/node/trophy.svg")
class_name PlayLeaderboardsManager
extends Node

## Manages Google Play Games Services leaderboards, score submission,
## leaderboard overlays, and offline queued scores.

signal score_submitted(is_submitted: bool, leaderboard_id: String)
signal score_loaded(leaderboard_id: String, score: PlayGamesLeaderboardScore)
signal top_scores_loaded(leaderboard_id: String, scores: PlayGamesLeaderboardScores)
signal player_centered_scores_loaded(leaderboard_id: String, scores: PlayGamesLeaderboardScores)
signal all_leaderboards_loaded(leaderboards: Array[PlayGamesLeaderboard])
signal offline_scores_flushed(synced_count: int)

@export var mock_in_editor: bool = true

var _client: PlayGamesLeaderboardsClient = null
var _offline_scores: Dictionary = {} # leaderboard_id -> int (highest pending score)

const SCORES_FILE: String = "user://pending_leaderboard_scores.json"

func _ready() -> void:
	_load_offline_scores()
	_setup_client()

func _setup_client() -> void:
	_client = PlayGamesLeaderboardsClient.new()
	add_child(_client)
	_client.score_submitted.connect(_on_score_submitted)
	_client.score_loaded.connect(_on_score_loaded)
	_client.top_scores_loaded.connect(_on_top_scores_loaded)
	_client.player_centered_scores_loaded.connect(_on_player_centered_scores_loaded)
	_client.all_leaderboards_loaded.connect(_on_all_leaderboards_loaded)

## Submits score to a Google Play leaderboard
func submit_score(leaderboard_id: String, score: int) -> void:
	if leaderboard_id == "":
		return

	print("[PlayLeaderboards] Submitting score %d to leaderboard: %s" % [score, leaderboard_id])
	if GodotPlayGameServices.android_plugin:
		_client.submit_score(leaderboard_id, score)
	else:
		if mock_in_editor:
			_mock_submit_score(leaderboard_id, score)
		else:
			_queue_score(leaderboard_id, score)

## Opens the native Google Play Games overlay for a specific leaderboard
func show_leaderboard_ui(leaderboard_id: String) -> void:
	if leaderboard_id == "":
		show_all_leaderboards_ui()
		return

	print("[PlayLeaderboards] Displaying native leaderboard overlay for: ", leaderboard_id)
	if GodotPlayGameServices.android_plugin:
		_client.show_leaderboard(leaderboard_id)
	elif mock_in_editor:
		print("[PlayLeaderboards Mock] Simulated leaderboard UI opened for: ", leaderboard_id)
		if TreeRefs.toaster:
			TreeRefs.toaster.toast(null, "Leaderboard UI: %s (Simulated)" % leaderboard_id)

## Opens the native Google Play Games overlay listing all leaderboards
func show_all_leaderboards_ui() -> void:
	print("[PlayLeaderboards] Displaying all leaderboards overlay...")
	if GodotPlayGameServices.android_plugin:
		_client.show_all_leaderboards()
	elif mock_in_editor:
		print("[PlayLeaderboards Mock] Simulated all leaderboards UI opened.")
		if TreeRefs.toaster:
			TreeRefs.toaster.toast(null, "All Leaderboards UI (Simulated)")

## Loads top scores for a leaderboard
func load_top_scores(
	leaderboard_id: String,
	time_span: PlayGamesLeaderboardVariant.TimeSpan = PlayGamesLeaderboardVariant.TimeSpan.TIME_SPAN_ALL_TIME,
	collection: PlayGamesLeaderboardVariant.Collection = PlayGamesLeaderboardVariant.Collection.COLLECTION_PUBLIC,
	max_results: int = 10,
	force_reload: bool = false
) -> void:
	if GodotPlayGameServices.android_plugin:
		_client.load_top_scores(leaderboard_id, time_span, collection, max_results, force_reload)
	elif mock_in_editor:
		_mock_load_top_scores(leaderboard_id)

## Loads the currently signed-in player's score
func load_player_score(
	leaderboard_id: String,
	time_span: PlayGamesLeaderboardVariant.TimeSpan = PlayGamesLeaderboardVariant.TimeSpan.TIME_SPAN_ALL_TIME,
	collection: PlayGamesLeaderboardVariant.Collection = PlayGamesLeaderboardVariant.Collection.COLLECTION_PUBLIC
) -> void:
	if GodotPlayGameServices.android_plugin:
		_client.load_player_score(leaderboard_id, time_span, collection)
	elif mock_in_editor:
		_mock_load_player_score(leaderboard_id)

## Flushes queued offline leaderboard scores
func flush_offline_scores() -> void:
	if _offline_scores.is_empty():
		return
	if not GodotPlayGameServices.android_plugin:
		return

	print("[PlayLeaderboards] Flushing %d offline leaderboard scores..." % _offline_scores.size())
	var flushed = 0
	for lb_id: String in _offline_scores.keys():
		var score: int = int(_offline_scores[lb_id])
		_client.submit_score(lb_id, score)
		flushed += 1

	_offline_scores.clear()
	_save_offline_scores()
	offline_scores_flushed.emit(flushed)

func _on_score_submitted(is_submitted: bool, leaderboard_id: String) -> void:
	print("[PlayLeaderboards] Score submission for %s result: %s" % [leaderboard_id, str(is_submitted)])
	score_submitted.emit(is_submitted, leaderboard_id)

func _on_score_loaded(leaderboard_id: String, score: PlayGamesLeaderboardScore) -> void:
	score_loaded.emit(leaderboard_id, score)

func _on_top_scores_loaded(leaderboard_id: String, scores: PlayGamesLeaderboardScores) -> void:
	top_scores_loaded.emit(leaderboard_id, scores)

func _on_player_centered_scores_loaded(leaderboard_id: String, scores: PlayGamesLeaderboardScores) -> void:
	player_centered_scores_loaded.emit(leaderboard_id, scores)

func _on_all_leaderboards_loaded(leaderboards: Array[PlayGamesLeaderboard]) -> void:
	all_leaderboards_loaded.emit(leaderboards)

# --- Offline Queue Management ---
func _queue_score(leaderboard_id: String, score: int) -> void:
	if _offline_scores.has(leaderboard_id):
		if score > int(_offline_scores[leaderboard_id]):
			_offline_scores[leaderboard_id] = score
	else:
		_offline_scores[leaderboard_id] = score
	_save_offline_scores()

func _save_offline_scores() -> void:
	var file := FileAccess.open(SCORES_FILE, FileAccess.WRITE)
	if file:
		file.store_string(JSON.stringify(_offline_scores, "\t"))
		file.close()

func _load_offline_scores() -> void:
	if not FileAccess.file_exists(SCORES_FILE):
		return
	var file := FileAccess.open(SCORES_FILE, FileAccess.READ)
	if file:
		var parsed = JSON.parse_string(file.get_as_text())
		if parsed is Dictionary:
			_offline_scores = parsed
		file.close()

# --- Mock Handlers for Testing ---
func _mock_submit_score(leaderboard_id: String, score: int) -> void:
	print("[PlayLeaderboards Mock] Score %d submitted to '%s'." % [score, leaderboard_id])
	score_submitted.emit(true, leaderboard_id)

func _mock_load_top_scores(leaderboard_id: String) -> void:
	var mock_dict := {
		"leaderboard": {"leaderboardId": leaderboard_id, "displayName": "High Scores"},
		"scores": [
			{"rank": "1", "displayScore": "99,990", "rawScore": 99990, "scoreHolderDisplayName": "Ace"},
			{"rank": "2", "displayScore": "85,400", "rawScore": 85400, "scoreHolderDisplayName": "PlayerOne"}
		]
	}
	top_scores_loaded.emit(leaderboard_id, PlayGamesLeaderboardScores.new(mock_dict))

func _mock_load_player_score(leaderboard_id: String) -> void:
	var mock_score := PlayGamesLeaderboardScore.new({
		"rank": "42",
		"displayScore": "12,500",
		"rawScore": 12500,
		"scoreHolderDisplayName": "PlayGamesTester"
	})
	score_loaded.emit(leaderboard_id, mock_score)

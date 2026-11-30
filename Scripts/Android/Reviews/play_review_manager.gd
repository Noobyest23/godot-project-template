@icon("res://addons/at-icons/node/star.svg")
class_name PlayReviewManager
extends Node

## Manages Google Play In-App Review requests with policy checks,
## cooldown timers, milestone gates, and fallback store linking.

signal review_flow_started()
signal review_flow_completed(success: bool)
signal review_skipped(reason: String)

@export var min_days_between_prompts: int = 14
@export var min_milestones_before_prompt: int = 3
@export var mock_in_editor: bool = true

var _review_plugin: Object = null
var _last_prompt_timestamp: int = 0
var _prompt_count: int = 0
var _milestones_achieved: int = 0

const REVIEW_STATE_FILE: String = "user://play_review_state.json"

func _ready() -> void:
	_load_state()
	_initialize_plugin()

func _initialize_plugin() -> void:
	if Engine.has_singleton("GodotGooglePlayReview"):
		_review_plugin = Engine.get_singleton("GodotGooglePlayReview")
		if _review_plugin.has_signal("review_flow_completed"):
			_review_plugin.review_flow_completed.connect(func(success: bool):
				review_flow_completed.emit(success)
			)
		if _review_plugin.has_signal("review_error"):
			_review_plugin.review_error.connect(func(err_code: int, err_msg: String):
				printerr("[PlayReview] Review error (%d): %s" % [err_code, err_msg])
				review_flow_completed.emit(false)
			)

func record_milestone() -> void:
	_milestones_achieved += 1
	_save_state()

## Requests the in-app review flow. If force is false, cooldown and milestone checks are enforced.
func request_review(force: bool = false) -> void:
	if not force:
		if _milestones_achieved < min_milestones_before_prompt:
			var reason = "Not enough milestones achieved yet (%d/%d)" % [_milestones_achieved, min_milestones_before_prompt]
			print("[PlayReview] ", reason)
			review_skipped.emit(reason)
			return
		
		var now = Time.get_unix_time_from_system()
		var days_since = float(now - _last_prompt_timestamp) / 86400.0
		if _last_prompt_timestamp > 0 and days_since < float(min_days_between_prompts):
			var reason = "Cooldown active: %.1f days remaining" % (min_days_between_prompts - days_since)
			print("[PlayReview] ", reason)
			review_skipped.emit(reason)
			return

	_last_prompt_timestamp = int(Time.get_unix_time_from_system())
	_prompt_count += 1
	_save_state()

	review_flow_started.emit()

	if _review_plugin and _review_plugin.has_method("requestReviewFlow"):
		print("[PlayReview] Launching Google Play In-App Review flow...")
		_review_plugin.requestReviewFlow()
	else:
		if mock_in_editor:
			print("[PlayReview Mock] In-App Review dialog simulated successfully.")
			if TreeRefs.toaster:
				TreeRefs.toaster.toast(null, "Play Review Flow Simulated (Dev)")
			review_flow_completed.emit(true)
		else:
			# Fallback: open Play Store URL in browser
			open_play_store_page()
			review_flow_completed.emit(true)

func open_play_store_page() -> void:
	var package_name = ProjectSettings.get_setting("application/config/name", "godot_game")
	if OS.get_name() == "Android":
		var intent_url = "market://details?id=" + package_name
		var web_url = "https://play.google.com/store/apps/details?id=" + package_name
		if OS.shell_open(intent_url) != OK:
			OS.shell_open(web_url)
	else:
		print("[PlayReview] Fallback store link opened.")

func _save_state() -> void:
	var file := FileAccess.open(REVIEW_STATE_FILE, FileAccess.WRITE)
	if file:
		var state := {
			"last_prompt_timestamp": _last_prompt_timestamp,
			"prompt_count": _prompt_count,
			"milestones_achieved": _milestones_achieved
		}
		file.store_string(JSON.stringify(state, "\t"))
		file.close()

func _load_state() -> void:
	if not FileAccess.file_exists(REVIEW_STATE_FILE):
		return
	var file := FileAccess.open(REVIEW_STATE_FILE, FileAccess.READ)
	if file:
		var parsed = JSON.parse_string(file.get_as_text())
		if parsed is Dictionary:
			_last_prompt_timestamp = parsed.get("last_prompt_timestamp", 0)
			_prompt_count = parsed.get("prompt_count", 0)
			_milestones_achieved = parsed.get("milestones_achieved", 0)
		file.close()

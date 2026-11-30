@icon("res://addons/at-icons/node/medal.svg")
class_name AchievementManager
extends Node

@export var savable_json: String:
	get():
		return save_to_json()
	set(json):
		load_from_json(json)

var achievements: Array[Achievement] = []
signal achievement_earned(title: String)

func _enter_tree() -> void:
	var achiev_paths = DirAccess.get_files_at("res://Resources/Achievements/")
	for path in achiev_paths:
		if path.ends_with(".tres") or path.ends_with(".res"):
			var ach = load("res://Resources/Achievements/" + path)
			if ach is Achievement:
				achievements.push_back(ach)

func get_idx_from_name(name: String) -> int:
	for i in range(achievements.size()):
		if achievements[i].title == name:
			return i
	return -1

func unlock_achievement(idx: int) -> void:
	if idx < 0 or idx >= achievements.size():
		return
	if achievements[idx].unlocked:
		return
	
	achievements[idx].unlocked = true
	achievement_earned.emit(achievements[idx].title)
	
	# Google Play Games Services sync
	var play_services = get_node_or_null("/root/PlayServices")
	if achievements[idx].gpgs_id != "" and play_services and play_services.has_method("unlock_achievement"):
		play_services.unlock_achievement(achievements[idx].gpgs_id)
	
	if TreeRefs.toaster:
		if achievements[idx].rare:
			TreeRefs.toaster.toast_rare(preload("res://Sprites/kenney_game-icons/PNG/White/2x/medal2.png"), achievements[idx].title)
		else:
			TreeRefs.toaster.toast(preload("res://Sprites/kenney_game-icons/PNG/White/2x/medal1.png"), achievements[idx].title)

func increment_achievement(idx: int, amount: int = 1) -> void:
	if idx < 0 or idx >= achievements.size():
		return
	var ach = achievements[idx]
	if ach.unlocked:
		return
	
	ach.current_steps += amount
	var play_services = get_node_or_null("/root/PlayServices")
	if ach.gpgs_id != "" and play_services and play_services.has_method("increment_achievement"):
		play_services.increment_achievement(ach.gpgs_id, amount)
	
	if ach.current_steps >= ach.steps_required:
		unlock_achievement(idx)

func show_gpgs_achievements() -> void:
	var play_services = get_node_or_null("/root/PlayServices")
	if play_services and play_services.has_method("show_achievements"):
		play_services.show_achievements()

func unlock_achievement_hidden(idx: int) -> void:
	if idx >= 0 and idx < achievements.size():
		achievements[idx].unlocked = true
		var play_services = get_node_or_null("/root/PlayServices")
		if achievements[idx].gpgs_id != "" and play_services and play_services.has_method("unlock_achievement"):
			play_services.unlock_achievement(achievements[idx].gpgs_id)

func save_to_json() -> String:
	var data = {}
	for achievement in achievements:
		data[achievement.title] = {
			"unlocked": achievement.unlocked,
			"current_steps": achievement.current_steps
		}
	return JSON.stringify(data, "\t")

func load_from_json(json_string: String) -> void:
	var parsed_data = JSON.parse_string(json_string)
	if parsed_data is Dictionary:
		for achievement in achievements:
			if parsed_data.has(achievement.title):
				var item = parsed_data[achievement.title]
				if item is bool:
					achievement.unlocked = item
				elif item is Dictionary:
					achievement.unlocked = item.get("unlocked", false)
					achievement.current_steps = item.get("current_steps", 0)

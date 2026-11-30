@icon("res://addons/at-icons/node/list_checkboxes.svg")
class_name ProgressObjective
extends Objective

signal progress_changed(current_progress: int)

@export var min_progress := 0
@export var max_progress := 100
@export var current_progress := 0

func update_progress(new_progress: int) -> void:
	current_progress = clampi(new_progress, min_progress, max_progress)
	
	if is_current:
		progress_changed.emit(current_progress)
		if TreeRefs.objective_ui:
			TreeRefs.objective_ui.rpc("swap_objective", _get_objective_json())
		
	if new_progress == max_progress:
		send_reward()

func _get_objective_json() -> String:
	var data := {
		"title": title,
		"description": desc,
		"progress": {
			"min": min_progress,
			"max": max_progress,
			"current": current_progress
		}
	}
	return JSON.stringify(data)

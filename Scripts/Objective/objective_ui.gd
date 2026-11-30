@icon("res://addons/at-icons/control/target.svg")
class_name ObjectiveUI
extends PanelContainer

@onready var objectives: VBoxContainer = %Objectives

func _ready() -> void:
	TreeRefs.objective_ui = self

func _clear() -> void:
	for child in objectives.get_children():
		child.queue_free()

func _create_title(title: String) -> void:
	var label := Label.new()
	label.add_theme_font_size_override("font_size", 48)
	label.text = title
	objectives.add_child(label)

func _create_description(desc: String) -> void:
	var label := Label.new()
	label.add_theme_font_size_override("font_size", 16)
	label.text = desc
	objectives.add_child(label)

func _add_flavor(text: String) -> void:
	var label := Label.new()
	label.add_theme_font_size_override("font_size", 16)
	label.text = text
	objectives.add_child(label)

func _create_progress_bar(min_val: int, max_val: int, current_val: int) -> void:
	var progress_bar := ProgressBar.new()
	progress_bar.min_value = min_val
	progress_bar.max_value = max_val
	progress_bar.value = current_val
	objectives.add_child(progress_bar)

@rpc("any_peer", "call_local")
func swap_objective(data_json: String) -> void:
	var data = JSON.parse_string(data_json)
	if not data or not data is Dictionary:
		return

	_clear()
	
	if data.has("title"):
		_create_title(data["title"])
		
	if data.has("description"):
		_create_description(data["description"])
		
	if data.has("flavor"):
		_add_flavor(data["flavor"])
	
	if data.has("progress") and data["progress"] is Dictionary:
		var p = data["progress"]
		_create_progress_bar(p.get("min", 0), p.get("max", 100), p.get("current", 0))

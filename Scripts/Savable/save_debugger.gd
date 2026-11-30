@tool
@icon("res://addons/at-icons/node/bug.svg")
class_name SaveDebugger
extends Node

@export_tool_button("Load LevelSave") var load = _on_load_pressed
func _on_load_pressed() -> void:
	game_save = ResourceLoader.load("user://" + get_parent().name + ".res")

@export var game_save: LevelSave

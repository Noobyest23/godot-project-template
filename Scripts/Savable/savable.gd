@tool
@icon("res://addons/at-icons/node/floppy_disk.svg")
class_name Savable
extends Node

@export var node : Node
@export var properties : Array[String]

func _ready() -> void:
	add_to_group("Savable")

func _save() -> SaveData:
	var data = SaveData.new()
	data.path = get_path()
	data.scene_file = node.scene_file_path
	
	for prop_name in properties:
		if prop_name in node:
			data.properties[prop_name] = node.get(prop_name)
	
	return data

func _load(data: SaveData) -> void:
	for prop_name in properties:
		if prop_name in data.properties and prop_name in node:
			node.set(prop_name, data.properties[prop_name])

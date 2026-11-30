@icon("res://addons/at-icons/node/archive.svg")
class_name GlobalSave
extends Node

func _trigger_save():
	SaveManager.Save(self, false)

func _trigger_load():
	SaveManager.Load(self, false)

func _ready() -> void:
	TreeRefs.global_save = self
	SaveManager.Load(self, false)

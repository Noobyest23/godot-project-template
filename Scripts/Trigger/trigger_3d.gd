@icon("res://addons/at-icons/node3d/area.svg")
class_name Trigger3D
extends Area3D

signal triggered

func _ready() -> void:
	body_entered.connect(_on_body_entered)

func _on_body_entered(body: Node3D) -> void:
	if body == TreeRefs.player:
		triggered.emit()

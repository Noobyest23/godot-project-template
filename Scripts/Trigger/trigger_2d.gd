@icon("res://addons/at-icons/node2d/area.svg")
class_name Trigger2D
extends Area2D

signal triggered

func _ready() -> void:
	body_entered.connect(_on_body_entered)

func _on_body_entered(body: Node2D) -> void:
	if body == TreeRefs.player:
		triggered.emit()

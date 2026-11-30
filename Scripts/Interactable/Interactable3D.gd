@icon("res://addons/at-icons/node3d/hand.svg")
class_name Interactable3D
extends Area3D

signal interacted()

func _ready() -> void:
	collision_layer = 2

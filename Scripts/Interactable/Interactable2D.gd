@icon("res://addons/at-icons/node2d/hand.svg")
class_name Interactable2D
extends Area2D

signal interacted()

func _ready() -> void:
	collision_layer = 2

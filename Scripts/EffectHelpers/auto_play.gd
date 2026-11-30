@icon("res://addons/at-icons/node/video.svg")
extends Node
class_name AutoPlayer

func _ready() -> void:
	for child in get_parent().get_children():
		if child is GPUParticles2D or child is GPUParticles3D:
			child.emitting = true

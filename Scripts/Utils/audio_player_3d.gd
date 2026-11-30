@icon("res://addons/at-icons/node3d/speaker.svg")
class_name AudioPlayer3D
extends AudioStreamPlayer3D

@export var pitch_variation := 0.0

@warning_ignore("native_method_override")
func play(p := 1.0) -> void:
	var p_scale = pitch_scale
	
	pitch_scale += randf_range(-pitch_variation, pitch_variation)
	super.play(p)
	
	pitch_scale = p_scale

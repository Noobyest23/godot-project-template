@icon("res://addons/at-icons/node2d/speaker.svg")
class_name AudioPlayer2D
extends AudioStreamPlayer2D

@export var pitch_variation := 0.0

@warning_ignore("native_method_override")
func play(p := 1.0) -> void:
	var p_scale = pitch_scale
	
	pitch_scale += randf_range(-pitch_variation, pitch_variation)
	super.play(p)
	
	pitch_scale = p_scale

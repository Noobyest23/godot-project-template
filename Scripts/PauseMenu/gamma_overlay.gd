extends CanvasLayer

@onready var rect = $ColorRect

func _set_gamma(gamma: float) -> void:
	rect.material.set_shader_parameter("gamma", gamma)

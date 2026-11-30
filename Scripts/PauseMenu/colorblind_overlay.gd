extends CanvasLayer

@onready var rect: ColorRect = $ColorRect

func _ready() -> void:
	visible = false
	var settings = get_node_or_null("/root/GameplaySettings")
	if settings:
		settings.colorblind_mode_changed.connect(set_mode)
		settings.colorblind_intensity_changed.connect(set_intensity)
		set_mode(settings.colorblind_mode)
		set_intensity(settings.colorblind_intensity)

func set_mode(mode: int) -> void:
	visible = (mode > 0)
	if rect and rect.material:
		rect.material.set_shader_parameter("mode", mode)

func set_intensity(val: float) -> void:
	if rect and rect.material:
		rect.material.set_shader_parameter("intensity", val)

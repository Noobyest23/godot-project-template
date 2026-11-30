extends ScrollContainer

@export var sensitivity := 1.0

func _process(_delta: float) -> void:
	if visible:
		var y_scroll = Input.get_axis("scroll_up", "scroll_down")
		scroll_vertical += int(y_scroll * sensitivity)

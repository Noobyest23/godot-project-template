extends Resource
class_name ExtraSetting

enum UI_TYPE {
	CHECK_BOX,
	SLIDER,
	OPTION_BOX,
}

@export var ui_type: UI_TYPE
@export var setting_name: String
@export var display_name: String = ""
@export var option_button_options: Array[String]
@export_group("Slider")
@export var min_value: float = 0.0
@export var max_value: float = 1.0
@export var step: float = 0.05
@export_group("")
@export_multiline() var tooltip: String

func get_label_text() -> String:
	if not display_name.is_empty():
		return display_name
	return setting_name.replace("_", " ").capitalize()

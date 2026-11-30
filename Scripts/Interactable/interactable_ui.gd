@icon("res://addons/at-icons/control/speech_bubble.svg")
class_name InteractableUI
extends RichTextLabel

@export var interacter: Node
var interact_event = InputEventAction.new()
@export var flavor_text: String = "Interact"

func _ready() -> void:
	interact_event.action = "Interact"
	interacter.interactable_hover_entered.connect(_show_text)
	interacter.interactable_hover_exited.connect(_hide_text)
	bbcode_enabled = true
	scroll_active = false
	horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	hide()
	
	GameplaySettings.gamepad_input_changed.connect(func(): if visible: _show_text())
	

func _show_text() -> void:
	show()
	var icon: Texture
	
	if GameplaySettings.gamepad_input_enabled:
		var events = InputMap.action_get_events("Interact")
		for event in events:
			if event is InputEventJoypadButton:
				var platform = GameplaySettings._get_current_platform()
				icon = InputIconTranslater._translate_controller(event.button_index, platform)

			elif event is InputEventJoypadMotion:
				var platform = GameplaySettings._get_current_platform()
				icon = InputIconTranslater._translate_controller(event.axis, platform, true)
	else:
		var events = InputMap.action_get_events("Interact")
		for event in events:
			if event is InputEventKey:
				
				var key_text = OS.get_keycode_string(event.physical_keycode)
				
				icon = InputIconTranslater._translate_keyboard(key_text)
	
	text = "[img=64]" + icon.resource_path + "[/img] [font_size=32]" + flavor_text + "[/font_size]" 

func _hide_text() -> void:
	hide()

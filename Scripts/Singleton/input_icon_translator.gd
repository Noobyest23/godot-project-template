extends Node

func _translate_keyboard(key_name: String) -> Texture:
	var clean_name = key_name.to_lower()
	
	var path = "res://Sprites/kenney_input-prompts_1.5/Keyboard & Mouse/Vector/keyboard_%s.svg" % clean_name
	
	if ResourceLoader.exists(path):
		return load(path)
	
	return null

func _translate_controller(index: int, platform_type: int, is_axis: bool = false) -> Texture:
	var folder = ""
	var file_prefix = ""
	
	match platform_type:
		0: # Playstation
			folder = "res://Sprites/kenney_input-prompts_1.5/PlayStation Series/Vector/"
			file_prefix = "playstation_"
		1: # Nintendo
			folder = "res://Sprites/kenney_input-prompts_1.5/Nintendo Switch/Vector/"
			file_prefix = "nintendo_"
		2: # Xbox
			folder = "res://Sprites/kenney_input-prompts_1.5/Xbox Series/Vector/"
			file_prefix = "xbox_"

	var _name = ""
	
	if not is_axis:
		# --- BUTTONS ---
		match index:
			JOY_BUTTON_A:
				file_prefix += "button_"
				_name = "color_cross" if platform_type == 0 else ("b" if platform_type == 1 else "color_a")
			JOY_BUTTON_B:
				file_prefix += "button_"
				_name = "color_circle" if platform_type == 0 else ("a" if platform_type == 1 else "color_b")
			JOY_BUTTON_X:
				file_prefix += "button_"
				_name = "color_square" if platform_type == 0 else ("y" if platform_type == 1 else "color_x")
			JOY_BUTTON_Y:
				file_prefix += "button_"
				_name = "color_triangle" if platform_type == 0 else ("x" if platform_type == 1 else "color_y")
			JOY_BUTTON_LEFT_SHOULDER: # Kenney _names L1/R1 as 'trigger' for PS, 'button' for Xbox/Switch
				_name = "trigger_l1" if platform_type == 0 else "button_l" if platform_type == 1 else "lb"
			JOY_BUTTON_RIGHT_SHOULDER:
				_name = "trigger_r1" if platform_type == 0 else "button_r" if platform_type == 1 else "rb"
			JOY_BUTTON_LEFT_STICK:
				_name = "stick_side_l" if platform_type == 0 else "stick_side_l" if platform_type == 1 else "ls"
			JOY_BUTTON_RIGHT_STICK:
				_name = "stick_side_r" if platform_type == 0 else "stick_side_r" if platform_type == 1 else "rs"
				
			# --- D-PAD BUTTONS ---
			JOY_BUTTON_DPAD_UP:
				file_prefix += "dpad_"
				_name = "up"
			JOY_BUTTON_DPAD_DOWN:
				file_prefix += "dpad_"
				_name = "down"
			JOY_BUTTON_DPAD_LEFT:
				file_prefix += "dpad_"
				_name = "left"
			JOY_BUTTON_DPAD_RIGHT:
				file_prefix += "dpad_"
				_name = "right"
				
			# --- MENU / UTILITY BUTTONS ---
			JOY_BUTTON_START: # Options / Plus / Menu
				file_prefix += "button_"
				_name = "options" if platform_type == 0 else "plus" if platform_type == 1 else "menu"
			JOY_BUTTON_BACK: # Share / Minus / View
				file_prefix += "button_"
				_name = "share" if platform_type == 0 else "minus" if platform_type == 1 else "view"
			JOY_BUTTON_GUIDE: # PS Button / Home / Xbox Guide
				file_prefix += "button_"
				_name = "playstation" if platform_type == 0 else "home" if platform_type == 1 else "xbox"
			JOY_BUTTON_MISC1: # Touchpad Click / Capture Button
				file_prefix += "button_"
				_name = "touchpad" if platform_type == 0 else "capture" if platform_type == 1 else "share" # Xbox Series Share button
			
	else:
		# --- AXES (Triggers & Joysticks) ---
		match index:
			JOY_AXIS_LEFT_X: _name = "stick_l_horizontal"
			JOY_AXIS_LEFT_Y: _name = "stick_l_vertical"
			JOY_AXIS_RIGHT_X: _name = "stick_r_horizontal"
			JOY_AXIS_RIGHT_Y: _name = "stick_r_vertical"
			JOY_AXIS_TRIGGER_LEFT: # L2 / LT / ZL
				file_prefix += ""
				_name = "trigger_l2" if platform_type == 0 else "button_zl" if platform_type == 1 else "lt"
			JOY_AXIS_TRIGGER_RIGHT: # R2 / RT / ZR
				file_prefix += ""
				_name = "trigger_r2" if platform_type == 0 else "button_zr" if platform_type == 1 else "rt"

	var full_path = folder + file_prefix + _name + ".svg"
	return load(full_path) if ResourceLoader.exists(full_path) else null

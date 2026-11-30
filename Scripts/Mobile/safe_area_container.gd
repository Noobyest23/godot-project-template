@icon("res://addons/at-icons/control/crop.svg")
class_name SafeAreaContainer
extends MarginContainer

## Dynamically applies display safe-area insets (camera notches, display cutouts,
## rounded corners, home bar) to its margins. Updates automatically on orientation changes.

enum InsetSides {
	ALL = 0,
	HORIZONTAL_ONLY = 1,
	VERTICAL_ONLY = 2,
	LEFT_ONLY = 3,
	RIGHT_ONLY = 4,
	TOP_ONLY = 5,
	BOTTOM_ONLY = 6
}

@export var enabled: bool = true:
	set(val):
		enabled = val
		apply_safe_area()

@export var insets_mode: InsetSides = InsetSides.ALL:
	set(val):
		insets_mode = val
		apply_safe_area()

@export_category("Developer Simulation")
## When true, simulates a notch for testing on desktop or in editor
@export var simulate_in_editor: bool = false:
	set(val):
		simulate_in_editor = val
		apply_safe_area()

@export var simulated_insets: Rect2i = Rect2i(64, 0, 0, 32):
	set(val):
		simulated_insets = val
		apply_safe_area()

func _ready() -> void:
	get_tree().root.size_changed.connect(apply_safe_area)
	apply_safe_area()

func apply_safe_area() -> void:
	if not enabled or not is_inside_tree():
		_clear_margins()
		return

	var safe_area: Rect2i
	var screen_size: Vector2i

	if simulate_in_editor or (OS.has_feature("editor") and simulate_in_editor):
		screen_size = DisplayServer.window_get_size()
		safe_area = Rect2i(
			simulated_insets.position.x,
			simulated_insets.position.y,
			screen_size.x - simulated_insets.position.x - simulated_insets.size.x,
			screen_size.y - simulated_insets.position.y - simulated_insets.size.y
		)
	else:
		safe_area = DisplayServer.get_display_safe_area()
		screen_size = DisplayServer.screen_get_size()

	if screen_size.x <= 0 or screen_size.y <= 0:
		_clear_margins()
		return

	# Calculate scale factor between screen pixels and current viewport units
	var viewport_size = get_viewport_rect().size
	var scale_x = viewport_size.x / float(screen_size.x)
	var scale_y = viewport_size.y / float(screen_size.y)

	var inset_left = int(safe_area.position.x * scale_x)
	var inset_top = int(safe_area.position.y * scale_y)
	var inset_right = int((screen_size.x - safe_area.end.x) * scale_x)
	var inset_bottom = int((screen_size.y - safe_area.end.y) * scale_y)

	match insets_mode:
		InsetSides.ALL:
			add_theme_constant_override("margin_left", inset_left)
			add_theme_constant_override("margin_top", inset_top)
			add_theme_constant_override("margin_right", inset_right)
			add_theme_constant_override("margin_bottom", inset_bottom)
		InsetSides.HORIZONTAL_ONLY:
			add_theme_constant_override("margin_left", inset_left)
			add_theme_constant_override("margin_top", 0)
			add_theme_constant_override("margin_right", inset_right)
			add_theme_constant_override("margin_bottom", 0)
		InsetSides.VERTICAL_ONLY:
			add_theme_constant_override("margin_left", 0)
			add_theme_constant_override("margin_top", inset_top)
			add_theme_constant_override("margin_right", 0)
			add_theme_constant_override("margin_bottom", inset_bottom)
		InsetSides.LEFT_ONLY:
			add_theme_constant_override("margin_left", inset_left)
			add_theme_constant_override("margin_top", 0)
			add_theme_constant_override("margin_right", 0)
			add_theme_constant_override("margin_bottom", 0)
		InsetSides.RIGHT_ONLY:
			add_theme_constant_override("margin_left", 0)
			add_theme_constant_override("margin_top", 0)
			add_theme_constant_override("margin_right", inset_right)
			add_theme_constant_override("margin_bottom", 0)
		InsetSides.TOP_ONLY:
			add_theme_constant_override("margin_left", 0)
			add_theme_constant_override("margin_top", inset_top)
			add_theme_constant_override("margin_right", 0)
			add_theme_constant_override("margin_bottom", 0)
		InsetSides.BOTTOM_ONLY:
			add_theme_constant_override("margin_left", 0)
			add_theme_constant_override("margin_top", 0)
			add_theme_constant_override("margin_right", 0)
			add_theme_constant_override("margin_bottom", inset_bottom)

func _clear_margins() -> void:
	remove_theme_constant_override("margin_left")
	remove_theme_constant_override("margin_top")
	remove_theme_constant_override("margin_right")
	remove_theme_constant_override("margin_bottom")

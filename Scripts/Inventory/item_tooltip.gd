@icon("res://addons/at-icons/control/info.svg")
class_name ItemTooltip
extends PanelContainer

@onready var icon_rect: TextureRect = %ItemIcon
@onready var name_label: Label = %ItemName
@onready var count_label: Label = %ItemCount
@onready var description_label: Label = %ItemDescription

func _ready() -> void:
	visible = false
	mouse_filter = Control.MOUSE_FILTER_IGNORE

## Populates tooltip UI with the provided item data
func display_item(item: InvItem, amount: int = 1) -> void:
	if not item:
		hide_tooltip()
		return
	
	if icon_rect:
		icon_rect.texture = item.icon
		icon_rect.visible = (item.icon != null)
	
	if name_label:
		name_label.text = item.name if item.name != "" else "Unnamed Item"
	
	if count_label:
		count_label.text = "x%d" % amount if amount > 1 else ""
		count_label.visible = (amount > 1)
	
	if description_label:
		description_label.text = item.description if item.description != "" else "No description available."
	
	visible = true

## Hides the tooltip widget
func hide_tooltip() -> void:
	visible = false

## Updates position to follow mouse or slot while clamping to screen viewport
func update_position(target_pos: Vector2, offset: Vector2 = Vector2(16, 16)) -> void:
	var vp_size = get_viewport_rect().size
	var tooltip_size = size
	var final_pos = target_pos + offset
	
	if final_pos.x + tooltip_size.x > vp_size.x:
		final_pos.x = target_pos.x - tooltip_size.x - offset.x
	if final_pos.y + tooltip_size.y > vp_size.y:
		final_pos.y = target_pos.y - tooltip_size.y - offset.y
	
	final_pos.x = max(0.0, final_pos.x)
	final_pos.y = max(0.0, final_pos.y)
	global_position = final_pos

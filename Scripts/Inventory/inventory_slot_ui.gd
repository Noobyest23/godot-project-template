@icon("res://addons/at-icons/node/square.svg")
class_name InventorySlotUI
extends Button

signal slot_interacted(slot_index: int)
signal slot_hover_started(slot_ui: InventorySlotUI)
signal slot_hover_ended(slot_ui: InventorySlotUI)

@onready var icon_rect: TextureRect = %ItemIcon
@onready var amount_label: Label = %AmountLabel
@onready var selection_border: ColorRect = %SelectionBorder

var slot_index: int = -1
var slot: InvSlot = null
var inventory: Inv = null
var is_marked_for_swap: bool = false

func _ready() -> void:
	focus_mode = Control.FOCUS_ALL
	mouse_entered.connect(_on_mouse_entered)
	mouse_exited.connect(_on_mouse_exited)
	focus_entered.connect(_on_focus_entered)
	focus_exited.connect(_on_focus_exited)
	pressed.connect(_on_pressed)
	if selection_border:
		selection_border.visible = false

## Sets up this UI slot bound to a specific inventory and index
func setup(inv: Inv, index: int) -> void:
	inventory = inv
	slot_index = index
	if inventory and slot_index >= 0 and slot_index < inventory.slots.size():
		slot = inventory.slots[slot_index]
	else:
		slot = null
	refresh()

## Updates visuals according to current slot content
func refresh() -> void:
	if not slot or not slot.item:
		if icon_rect:
			icon_rect.texture = null
			icon_rect.visible = false
		if amount_label:
			amount_label.text = ""
			amount_label.visible = false
		tooltip_text = ""
		return

	if icon_rect:
		icon_rect.texture = slot.item.icon
		icon_rect.visible = (slot.item.icon != null)
	
	if amount_label:
		if slot.amount > 1:
			amount_label.text = str(slot.amount)
			amount_label.visible = true
		else:
			amount_label.text = ""
			amount_label.visible = false

## Sets visual border when selected for controller swap/move
func set_swap_highlight(highlight: bool) -> void:
	is_marked_for_swap = highlight
	if selection_border:
		selection_border.visible = highlight

func _on_pressed() -> void:
	slot_interacted.emit(slot_index)

func _on_mouse_entered() -> void:
	slot_hover_started.emit(self)

func _on_mouse_exited() -> void:
	slot_hover_ended.emit(self)

func _on_focus_entered() -> void:
	slot_hover_started.emit(self)

func _on_focus_exited() -> void:
	slot_hover_ended.emit(self)

# --- Drag and Drop Implementation ---

func _get_drag_data(_at_position: Vector2) -> Variant:
	if not slot or not slot.item or slot.amount <= 0:
		return null
	
	# Create drag preview
	var preview_control = Control.new()
	var preview_icon = TextureRect.new()
	preview_icon.texture = slot.item.icon
	preview_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	preview_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	preview_icon.custom_minimum_size = Vector2(40, 40)
	preview_icon.size = Vector2(40, 40)
	preview_icon.position = -preview_icon.size * 0.5
	preview_icon.modulate = Color(1.0, 1.0, 1.0, 0.8)
	preview_control.add_child(preview_icon)
	if get_viewport() and get_viewport().gui_is_dragging():
		set_drag_preview(preview_control)

	return {
		"type": "inv_slot",
		"inventory": inventory,
		"slot_index": slot_index,
		"item": slot.item,
		"amount": slot.amount
	}

func _can_drop_data(_at_position: Vector2, data: Variant) -> bool:
	return data is Dictionary and data.get("type") == "inv_slot"

func _drop_data(_at_position: Vector2, data: Variant) -> void:
	if not _can_drop_data(_at_position, data):
		return
	var from_inv: Inv = data.get("inventory")
	var from_idx: int = data.get("slot_index", -1)
	
	if from_inv and from_idx != -1 and from_inv == inventory:
		inventory.swap_slots(from_idx, slot_index)

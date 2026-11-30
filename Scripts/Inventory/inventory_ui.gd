@icon("res://addons/at-icons/node/backpack.svg")
class_name InventoryUI
extends Control

signal opened()
signal closed()

@export var inventory: Inv:
	set(val):
		if inventory and inventory.update.is_connected(_on_inventory_updated):
			inventory.update.disconnect(_on_inventory_updated)
		inventory = val
		if is_inside_tree():
			_bind_inventory()

@export var columns: int = 6:
	set(val):
		columns = max(1, val)
		if slot_grid:
			slot_grid.columns = columns
			_configure_focus_neighbors()

@export var slot_scene: PackedScene = preload("res://Scenes/UI/inventory_slot_ui.tscn")

@onready var slot_grid: GridContainer = %SlotGrid
@onready var tooltip: ItemTooltip = %Tooltip
@onready var close_button: Button = %CloseButton
@onready var title_label: Label = %TitleLabel

var _slots_ui: Array[InventorySlotUI] = []
var _swap_source_idx: int = -1
var _last_focused_idx: int = 0
var _saved_mouse_mode: Input.MouseMode = Input.MOUSE_MODE_VISIBLE

func _ready() -> void:
	if slot_grid:
		slot_grid.columns = columns
	
	if close_button:
		close_button.pressed.connect(close)
	
	if not inventory:
		_auto_detect_inventory()
	
	if inventory:
		_bind_inventory()
	
	if tooltip:
		tooltip.hide_tooltip()

func _auto_detect_inventory() -> void:
	if get_parent() and get_parent().has_node("Inv"):
		inventory = get_parent().get_node("Inv") as Inv
	elif owner and owner.has_node("Inv"):
		inventory = owner.get_node("Inv") as Inv
	else:
		var tree_refs = get_node_or_null("/root/TreeRefs")
		if tree_refs and tree_refs.player:
			var p = tree_refs.player.get_parent() if tree_refs.player.get_parent() else tree_refs.player
			if p and p.has_node("Inv"):
				inventory = p.get_node("Inv") as Inv

func _input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed("ui_cancel"):
		if _swap_source_idx != -1:
			_clear_swap_selection()
			get_viewport().set_input_as_handled()
		else:
			close()
			get_viewport().set_input_as_handled()

## Binds to the target inventory and sets up listeners
func _bind_inventory() -> void:
	if not inventory:
		return
	if not inventory.update.is_connected(_on_inventory_updated):
		inventory.update.connect(_on_inventory_updated)
	refresh()

func _on_inventory_updated(_slots: Array) -> void:
	refresh()

## Rebuilds and synchronizes all slot UI elements
func refresh() -> void:
	if not slot_grid or not inventory:
		return
	
	var target_count = inventory.slots.size()
	
	# Adjust child count to match inventory slot count
	while _slots_ui.size() < target_count:
		var slot_inst = slot_scene.instantiate() as InventorySlotUI
		slot_grid.add_child(slot_inst)
		_slots_ui.append(slot_inst)
		
		var cur_idx = _slots_ui.size() - 1
		slot_inst.slot_interacted.connect(_on_slot_interacted)
		slot_inst.slot_hover_started.connect(_on_slot_hover_started)
		slot_inst.slot_hover_ended.connect(_on_slot_hover_ended)
	
	while _slots_ui.size() > target_count:
		var slot_to_remove = _slots_ui.pop_back()
		slot_to_remove.queue_free()

	for i in range(target_count):
		_slots_ui[i].setup(inventory, i)
		if i == _swap_source_idx:
			_slots_ui[i].set_swap_highlight(true)
		else:
			_slots_ui[i].set_swap_highlight(false)
	
	_configure_focus_neighbors()

## Sets up explicit 2D grid focus neighbors for gamepad navigation
func _configure_focus_neighbors() -> void:
	var total = _slots_ui.size()
	if total == 0:
		return
	
	for i in range(total):
		var slot = _slots_ui[i]
		# Left / Right
		if i % columns > 0:
			slot.focus_neighbor_left = _slots_ui[i - 1].get_path()
		else:
			slot.focus_neighbor_left = slot.get_path()
		
		if (i % columns < columns - 1) and (i + 1 < total):
			slot.focus_neighbor_right = _slots_ui[i + 1].get_path()
		else:
			slot.focus_neighbor_right = slot.get_path()
		
		# Up / Down
		if i >= columns:
			slot.focus_neighbor_top = _slots_ui[i - columns].get_path()
		else:
			slot.focus_neighbor_top = slot.get_path()
		
		if i + columns < total:
			slot.focus_neighbor_bottom = _slots_ui[i + columns].get_path()
		else:
			slot.focus_neighbor_bottom = slot.get_path()

# --- Interaction & Gamepad Swap Logic ---

func _on_slot_interacted(slot_index: int) -> void:
	if not inventory or slot_index < 0 or slot_index >= inventory.slots.size():
		return
	
	var clicked_slot = inventory.slots[slot_index]

	# First slot selection
	if _swap_source_idx == -1:
		if clicked_slot and clicked_slot.item:
			_swap_source_idx = slot_index
			_slots_ui[slot_index].set_swap_highlight(true)
	# Second slot selected -> execute swap/merge
	else:
		if _swap_source_idx != slot_index:
			inventory.swap_slots(_swap_source_idx, slot_index)
		_clear_swap_selection()

func _clear_swap_selection() -> void:
	if _swap_source_idx >= 0 and _swap_source_idx < _slots_ui.size():
		_slots_ui[_swap_source_idx].set_swap_highlight(false)
	_swap_source_idx = -1

func _on_slot_hover_started(slot_ui: InventorySlotUI) -> void:
	_last_focused_idx = slot_ui.slot_index
	if not tooltip:
		return
	if slot_ui.slot and slot_ui.slot.item:
		tooltip.display_item(slot_ui.slot.item, slot_ui.slot.amount)
		var target_pos = slot_ui.global_position
		tooltip.update_position(target_pos, Vector2(slot_ui.size.x + 8, 0))
	else:
		tooltip.hide_tooltip()

func _on_slot_hover_ended(_slot_ui: InventorySlotUI) -> void:
	if tooltip:
		tooltip.hide_tooltip()

# --- Visibility & Control ---

func open() -> void:
	if not inventory:
		_auto_detect_inventory()
		if inventory:
			_bind_inventory()

	_saved_mouse_mode = Input.mouse_mode
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	visible = true
	_clear_swap_selection()
	if tooltip:
		tooltip.hide_tooltip()
	
	# Register with MobileManager back navigation stack if available
	var mobile_mgr = get_node_or_null("/root/MobileManager")
	if mobile_mgr and mobile_mgr.has_method("push_back_target"):
		mobile_mgr.push_back_target(self)
	
	# Focus appropriate slot for gamepad
	call_deferred("_restore_focus")
	opened.emit()

func close() -> void:
	_clear_swap_selection()
	if tooltip:
		tooltip.hide_tooltip()
	visible = false
	Input.mouse_mode = _saved_mouse_mode
	
	var mobile_mgr = get_node_or_null("/root/MobileManager")
	if mobile_mgr and mobile_mgr.has_method("pop_back_target"):
		mobile_mgr.pop_back_target(self)
	
	closed.emit()

func toggle() -> void:
	if visible:
		close()
	else:
		open()

func _restore_focus() -> void:
	if _slots_ui.size() > 0:
		var idx = clamp(_last_focused_idx, 0, _slots_ui.size() - 1)
		_slots_ui[idx].grab_focus()

## Used by MobileManager back button callback
func handle_back_press() -> bool:
	if visible:
		close()
		return true
	return false

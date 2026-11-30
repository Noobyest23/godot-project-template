@icon("res://addons/at-icons/node/backpack.svg")
extends Node
class_name Inv

@export var max_size: int:
	set(s):
		max_size = s
		slots.resize(max_size)
		for i in range(max_size):
			if !slots[i]:
				slots[i] = InvSlot.new()

@export var slots: Array[InvSlot]
@export var json: String: ## For Savable compatibility
	set(data):
		var inv = Inv.from_json(data)
		slots = inv.slots
		sync_inventory.rpc(slots)
	get():
		return to_json()

signal update(slots: Array[InvSlot])

## Inserts an item into the inventory, stacking with an existing slot if possible or using an empty slot.
func insert(item: InvItem, quantity: int = 1) -> bool:
	if not item or quantity <= 0:
		return false
	
	# Try to find existing slot with same item first to stack
	for slot in slots:
		if slot and slot.item == item:
			slot.amount += quantity
			_sync_slots()
			return true
	
	# Otherwise find first empty slot
	for slot in slots:
		if slot and (slot.item == null or slot.amount <= 0):
			slot.item = item
			slot.amount = quantity
			_sync_slots()
			return true
	
	return false

## Removes quantity from a specific slot index.
func remove_at(slot_idx: int, quantity: int = 1) -> bool:
	if slot_idx < 0 or slot_idx >= slots.size():
		return false
	var slot = slots[slot_idx]
	if not slot or slot.item == null or slot.amount <= 0:
		return false
	
	slot.amount -= quantity
	if slot.amount <= 0:
		slot.item = null
		slot.amount = 0
	_sync_slots()
	return true

## Removes quantity of an item from the first matching slot.
func remove(item: InvItem, quantity: int = 1) -> bool:
	if not item or quantity <= 0:
		return false
	for i in range(slots.size()):
		var slot = slots[i]
		if slot and slot.item == item and slot.amount > 0:
			return remove_at(i, quantity)
	return false

## Swaps or merges items between two slot indices.
func swap_slots(idx_a: int, idx_b: int) -> void:
	if idx_a < 0 or idx_a >= slots.size() or idx_b < 0 or idx_b >= slots.size() or idx_a == idx_b:
		return
	var slot_a = slots[idx_a]
	var slot_b = slots[idx_b]
	if not slot_a or not slot_b:
		return

	# If both have the same item, merge them into slot_b
	if slot_a.item and slot_b.item and slot_a.item == slot_b.item:
		slot_b.amount += slot_a.amount
		slot_a.item = null
		slot_a.amount = 0
	else:
		var temp_item = slot_a.item
		var temp_amount = slot_a.amount
		slot_a.item = slot_b.item
		slot_a.amount = slot_b.amount
		slot_b.item = temp_item
		slot_b.amount = temp_amount

	_sync_slots()

## Helper to sync slots locally and over network if in multiplayer
func _sync_slots() -> void:
	if multiplayer and multiplayer.has_multiplayer_peer() and multiplayer.is_server():
		sync_inventory.rpc(slots)
	else:
		update.emit(slots)

func search(item: InvItem) -> InvSlot:
	for slot in slots:
		if slot.item == item:
			return slot
	return null

@rpc("any_peer", "call_local", "reliable")
func request_insert(item_path: String, quantity: int) -> void:
	# 1. SECURITY CHECK: If this is called on a client, ignore it.
	# If running on a dedicated server or host, verify who sent the request.
	if not multiplayer.is_server():
		return
	
	var sender_id = multiplayer.get_remote_sender_id()
	# Optional: Verify if `sender_id` actually owns this inventory or has permission.

	# 2. SANITIZATION: Validate the item path to prevent loading arbitrary files
	if not item_path.begins_with("res://Resources/Items/"): # Update to your actual item folder path
		printerr("Security Warning: Player %d tried to load an invalid path: %s" % [sender_id, item_path])
		return

	var item = load(item_path)
	if not item:
		return

	var empty_slot = search(null)
	if empty_slot:
		empty_slot.item = item
		empty_slot.amount = quantity
		# Broadcast the update to all clients from the server
		sync_inventory.rpc(slots)

@rpc("any_peer", "call_local", "reliable")
func request_remove(item_path: String, quantity: int) -> void:
	if not multiplayer.is_server():
		return
	
	if not item_path.begins_with("res://Resources/Items/"): # Update to your actual item folder path
		printerr("Security Warning: Player tried to load an invalid path: %s" % [item_path])
		return
	var item = load(item_path)
	if not item:
		return

	var found_slot = search(item)
	if found_slot:
		found_slot.amount -= quantity
		if found_slot.amount <= 0:
			found_slot.item = null
			found_slot.amount = 0
		sync_inventory.rpc(slots)

# Helper function run on clients to update their local UI/data safely
@rpc("authority", "call_local", "reliable")
func sync_inventory(new_slots: Array) -> void:
	slots = new_slots
	update.emit(slots)

func has_amount(item: InvItem, quantity: int) -> bool:
	var found_slot = search(item)
	if found_slot and found_slot.amount >= quantity:
		return true
	return false

func has_empty() -> bool:
	var empty_slot = search(null)
	if empty_slot:
		return true
	return false

func to_json() -> String:
	var slots_data: Array[Dictionary] = []
	
	for slot in slots:
		# Save each slot's data. If it has an item, we store its resource_path 
		# so we can easily reload it later.
		var item_path = ""
		if slot.item:
			item_path = slot.item.resource_path
			
		slots_data.append({
			"item_path": item_path,
			"amount": slot.amount
		})
	
	var inventory_data = {
		"max_size": max_size,
		"slots": slots_data
	}
	
	return JSON.stringify(inventory_data)


static func from_json(json_string: String) -> Inv:
	var json = JSON.new()
	var error = json.parse(json_string)
	var output = Inv.new()
	if error != OK:
		push_error("Failed to parse Inventory JSON data.")
		return output
		
	var inventory_data = json.data
	
	# 1. Restore max size (this automatically handles array resizing via your setter)
	output.max_size = int(inventory_data["max_size"])
	
	# 2. Restore individual slot contents
	var slots_data = inventory_data["slots"]
	for i in range(slots_data.size()):
		if i >= output.slots.size(): break # Safety bounds check
		
		var slot_data = slots_data[i]
		var item_path = slot_data["item_path"]
		
		if item_path != "":
			# Load the scriptable object item back from disk
			output.slots[i].item = load(item_path) as InvItem
			output.slots[i].amount = int(slot_data["amount"])
		else:
			output.slots[i].item = null
			output.slots[i].amount = 0
			
	
	return output

func clear() -> void:
	for slot in slots:
		if slot:
			slot.item = null
			slot.amount = 0
	_sync_slots()

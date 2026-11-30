@icon("res://addons/at-icons/node/gem.svg")
class_name ItemReward
extends ObjectiveReward

@export var items: Array[InvSlot]

func trigger() -> void:
	var inv = load("res://player_inv.tres")
	if inv is Inv:
		for slot in items:
			inv.insert(slot.item, slot.amount)

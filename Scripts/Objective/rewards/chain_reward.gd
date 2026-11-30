@icon("res://addons/at-icons/node/link.svg")
class_name ChainReward
extends ObjectiveReward

@export var next: Objective

func trigger() -> void:
	next.make_current()

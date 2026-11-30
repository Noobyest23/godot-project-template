@icon("res://addons/at-icons/node3d/pointer.svg")
class_name Interacter3D
extends ShapeCast3D

signal interactable_hover_entered()
signal interactable_hover_exited()

var is_hovering_interactable: bool = false:
	set(_v):
		is_hovering_interactable = _v
		if _v: interactable_hover_entered.emit()
		else: interactable_hover_exited.emit()
var interactable: Interactable3D = null


func _ready() -> void:
	collide_with_areas = true
	collide_with_bodies = false
	collision_mask = 2
	max_results = 1

func _process(_delta: float) -> void:
	if get_collision_count() != 0:
		var collider = get_collider(0)
		if collider is Interactable3D and not interactable:
			is_hovering_interactable = true
			interactable = collider
	elif is_hovering_interactable:
		is_hovering_interactable = false
		interactable = null

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("Interact") and is_hovering_interactable:
		if GameplaySettings:
			GameplaySettings.trigger_interaction_feedback(0.5)
		interactable.interacted.emit()

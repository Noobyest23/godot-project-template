@icon("res://addons/at-icons/node2d/pointer.svg")
class_name Interacter2D
extends Area2D

signal interactable_hover_entered()
signal interactable_hover_exited()

var is_hovering_interactable: bool = false:
	set(_v):
		is_hovering_interactable = _v
		if _v: interactable_hover_entered.emit()
		else: interactable_hover_exited.emit()
var interactable: Interactable2D = null


func _ready() -> void:
	collision_mask = 2

func _on_area_entered(area: Node2D) -> void:
	if area is Interactable2D and not interactable:
		interactable = area
		is_hovering_interactable = true

func _on_area_exited(area: Node2D) -> void:
	if area is Interactable2D and area == interactable:
		is_hovering_interactable = false
		interactable = null

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("Interact") and is_hovering_interactable:
		if GameplaySettings:
			GameplaySettings.trigger_interaction_feedback(0.5)
		interactable.interacted.emit()

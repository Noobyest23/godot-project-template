@icon("res://addons/at-icons/node/target.svg")
class_name Objective
extends Node

signal completed

@export var shared := false
@export var title: String
@export_multiline var desc: String
@export var start_current: bool = false

var is_current := false

func _ready() -> void:
	if not is_in_group("Objective Marker"):
		add_to_group("Objective Marker")
	
	if start_current: make_current()

func make_current() -> void:
	for node in get_tree().get_nodes_in_group("Objective Marker"):
		if node is Objective:
			node.is_current = false
	is_current = true
	
	if TreeRefs.objective_ui:
		if shared:
			TreeRefs.objective_ui.rpc("swap_objective", _get_objective_json())
		else:
			TreeRefs.objective_ui.swap_objective(_get_objective_json())

func _get_objective_json() -> String:
	var data := {
		"title": title,
		"description": desc
	}
	return JSON.stringify(data)

func send_reward() -> void:
	var children = get_children()
	
	for child in children:
		if child is ObjectiveReward:
			child.trigger()

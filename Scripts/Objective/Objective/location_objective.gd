@icon("res://addons/at-icons/node/location.svg")
class_name LocationObjective
extends Objective

@export var target_node: Node
@export var threshold: float = 5.0

signal location_reached

var is_completed := false

func _process(_delta: float) -> void:
	if not is_current or is_completed or not is_instance_valid(target_node):
		return
		
	var player = TreeRefs.player
	if not is_instance_valid(player):
		return

	if target_node is Node2D:
		if player is Node2D:
			var dist = player.global_position.distance_to(target_node.global_position)
			_check_threshold(dist)
		else:
			printerr("Player is not Node2D, but target_node is Node2D!")
			set_process(false)
			
	elif target_node is Node3D:
		if player is Node3D:
			var dist = player.global_position.distance_to(target_node.global_position)
			_check_threshold(dist)
		else:
			printerr("Player is not Node3D, but target_node is Node3D!")
			set_process(false)

func _check_threshold(dist: float) -> void:
	if dist <= threshold:
		is_completed = true
		location_reached.emit()
		if TreeRefs.objective_ui:
			TreeRefs.objective_ui.rpc("swap_objective", _get_objective_json())
		
		send_reward()
		
		set_process(false)

func _get_objective_json() -> String:
	var state_text := "Reached!" if is_completed else "Reach target location"
	var data := {
		"title": title,
		"description": desc,
		"flavor": state_text
	}
	return JSON.stringify(data)

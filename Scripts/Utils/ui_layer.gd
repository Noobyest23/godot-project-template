@icon("res://addons/at-icons/control/layers.svg")
class_name UILayer
extends CanvasLayer

@export var active_layer := false:
	set(value):
		active_layer = value
		if not is_node_ready():
			await ready # Wait until ready so show/hide and group calls work safely
		
		if active_layer:
			# Defer setting others to inactive so setters finish cleanly, 
			# and pass 'self' so this node doesn't turn itself off.
			get_tree().call_group_flags(SceneTree.GROUP_CALL_DEFERRED, "UI Layer", "_set_no_active", self)
			show()
			if capture_mouse:
				Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
			else:
				Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		else:
			hide()

@export var capture_mouse := false

func _enter_tree() -> void:
	add_to_group("UI Layer")

func _ready() -> void:
	# Force the setter logic to evaluate cleanly on ready
	var initial_state = active_layer
	active_layer = initial_state

## Pass the layer that triggered the activation so we don't deactivate it
func _set_no_active(activated_by: UILayer = null) -> void:
	if activated_by != self:
		# Use set_deferred or raw assignment to prevent infinite setter loops
		active_layer = false 

func get_active_layer() -> UILayer:
	var layers = get_tree().get_nodes_in_group("UI Layer")
	for _layer in layers:
		if _layer is UILayer and _layer.active_layer:
			return _layer
	printerr("No active layer was found")
	return null

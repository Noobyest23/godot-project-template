@icon("res://addons/at-icons/node3d/sun_cloud.svg")
class_name SubEnvironment
extends WorldEnvironment

func _ready() -> void:
	if TreeRefs.parent_environment:
		TreeRefs.parent_environment._update(environment)
	else:
		await get_tree().process_frame
		TreeRefs.parent_environment._update(environment)
	
	queue_free()

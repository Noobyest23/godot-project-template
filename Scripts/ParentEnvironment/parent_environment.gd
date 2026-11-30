@icon("res://addons/at-icons/node3d/globe.svg")
class_name ParentEnvironment
extends WorldEnvironment

func _ready() -> void:
	TreeRefs.parent_environment = self

func _update(env: Environment) -> void:
	# Overwrite our current environment
	environment = env
	# applies the users settings but keeps the levels configuration
	TreeRefs.global_save._trigger_load()

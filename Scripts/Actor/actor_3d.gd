@icon("res://addons/at-icons/node3d/person.svg")
class_name Actor3D
extends CharacterBody3D

@export_category("Nodes")
@export var controller: Controller
@export var damageable: Damageable

var direction: Vector3
var gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")

func _physics_process(delta: float) -> void:
	if controller:
		# Add gravity if the movement mode is grounded and we aren't on the floor
		if motion_mode == MotionMode.MOTION_MODE_GROUNDED:
			if not is_on_floor():
				velocity.y -= gravity * delta
		
		# Handle horizontal movement
		var target_velocity = direction.normalized() * controller.movement_speed
		velocity.x = lerp(velocity.x, target_velocity.x, delta * 30)
		velocity.z = lerp(velocity.z, target_velocity.z, delta * 30)
		
		move_and_slide()

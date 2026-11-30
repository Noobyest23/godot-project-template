@icon("res://addons/at-icons/node2d/arrow_projectile.svg")
class_name Projectile2D
extends Area2D

@export var speed: float = 300
@export var damage: float = 10
@export var punch_through: int = 0

func _ready() -> void:
	body_entered.connect(_on_body_entered)

func _process(delta: float) -> void:
	move(delta)

func move(delta: float) -> void:
	position += transform.x * speed * delta

func _on_body_entered(body: Node2D) -> void:
	var node : Damageable = body.get_node("Damageable")
	if node:
		hit(node)
	
	if punch_through == 0:
		queue_free()
	else:
		punch_through -= 1

func hit(node: Damageable) -> void:
	node.damage(damage)

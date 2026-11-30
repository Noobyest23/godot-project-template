@icon("res://addons/at-icons/node2d/person.svg")
class_name Actor2D
extends CharacterBody2D

@export_category("Stats")
@export var movement_speed := 1.0
@export var jump_height := 1.0
@export var attack_power := 1.0
@export var defense := 1.0
@export var max_health := 20
@export var race_name := ""

@export_category("Behavior")
@export var death_effect: PackedScene

var damageable : Damageable

var direction: Vector2

func _ready() -> void:
	damageable = Damageable.new()
	damageable.max_health = max_health
	damageable.died.connect(_on_damageable_death)
	add_child(damageable)

func damage(amount: int) -> void:
	damageable.damage(amount / max(defense, 0.0001))

func _physics_process(_delta: float) -> void:
	velocity = direction.normalized() * movement_speed
	move_and_slide()

func _on_damageable_death() -> void:
	if death_effect:
		var inst = death_effect.instantiate()
		add_sibling(inst)
		if "global_position" in inst:
			inst.global_position = global_position
	queue_free()
